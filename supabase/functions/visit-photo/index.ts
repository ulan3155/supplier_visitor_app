import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { createRemoteJWKSet, jwtVerify } from "npm:jose@5";

const FIREBASE_PROJECT_ID = "visitor-management-app-2b848";
const BUCKET_NAME = "visit-evidence";
const MAX_FILE_BYTES = 10 * 1024 * 1024;
const ALLOWED_PATH_RE =
  /^(kunjungan|visitors|curiga)\/[a-zA-Z0-9_-]{1,100}\/[a-zA-Z0-9_.-]{1,120}\.(jpg|jpeg|png|webp|pdf)$/i;

const FIREBASE_JWKS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function decodeBase64(raw: string): Uint8Array {
  const clean = raw.includes(",") ? raw.split(",")[1] : raw;
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function resolveContentType(objectPath: string, requested?: string): string {
  const lower = objectPath.toLowerCase();
  if (lower.endsWith(".pdf")) return "application/pdf";
  if (lower.endsWith(".png")) return "image/png";
  if (lower.endsWith(".webp")) return "image/webp";
  if (
    requested === "image/jpeg" ||
    requested === "image/png" ||
    requested === "image/webp"
  ) {
    return requested;
  }
  return "image/jpeg";
}

async function verifyFirebaseUser(req: Request): Promise<string> {
  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    throw new Error("Missing Bearer Firebase ID token");
  }
  const token = authHeader.slice(7).trim();
  if (!token) {
    throw new Error("Empty Firebase ID token");
  }

  const { payload } = await jwtVerify(token, FIREBASE_JWKS, {
    issuer: `https://securetoken.google.com/${FIREBASE_PROJECT_ID}`,
    audience: FIREBASE_PROJECT_ID,
  });

  if (typeof payload.sub !== "string" || payload.sub.trim().length === 0) {
    throw new Error("Invalid Firebase subject");
  }
  return payload.sub;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    await verifyFirebaseUser(req);
  } catch (err) {
    const message = err instanceof Error ? err.message : "Unauthorized";
    return jsonResponse({ error: `Unauthorized: ${message}` }, 401);
  }

  try {
    const body = await req.json();
    const action = typeof body?.action === "string" ? body.action : "";
    const objectPath = typeof body?.path === "string" ? body.path.trim() : "";

    if (!ALLOWED_PATH_RE.test(objectPath) || objectPath.includes("..")) {
      return jsonResponse({ error: "Invalid file path" }, 400);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ error: "Storage server not configured" }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    if (action === "upload") {
      const fileBase64 =
        typeof body?.fileBase64 === "string" && body.fileBase64.length > 0
          ? body.fileBase64
          : typeof body?.imageBase64 === "string"
            ? body.imageBase64
            : "";
      if (!fileBase64) {
        return jsonResponse({ error: "Missing fileBase64 / imageBase64" }, 400);
      }

      const bytes = decodeBase64(fileBase64);
      if (bytes.length === 0 || bytes.length > MAX_FILE_BYTES) {
        return jsonResponse(
          { error: "File size must be between 1 byte and 10 MB" },
          400,
        );
      }

      const requestedType =
        typeof body?.contentType === "string" ? body.contentType : undefined;
      const contentType = resolveContentType(objectPath, requestedType);

      const { error } = await admin.storage
        .from(BUCKET_NAME)
        .upload(objectPath, bytes, {
          contentType,
          upsert: true,
        });

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }
      return jsonResponse({ ok: true, path: objectPath }, 200);
    }

    if (action === "signed-url") {
      const { data, error } = await admin.storage
        .from(BUCKET_NAME)
        .createSignedUrl(objectPath, 900);

      if (error || !data?.signedUrl) {
        return jsonResponse(
          { error: error?.message ?? "Failed to sign file URL" },
          400,
        );
      }
      return jsonResponse({ signedUrl: data.signedUrl }, 200);
    }

    return jsonResponse({ error: "Unsupported action" }, 400);
  } catch (err) {
    const message = err instanceof Error ? err.message : "Bad request";
    return jsonResponse({ error: message }, 400);
  }
});
