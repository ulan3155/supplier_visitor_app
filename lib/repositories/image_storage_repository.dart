import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum EvidenceType {
  fotoWajah('foto_wajah', 'Foto Wajah (Live Selfie)'),
  fotoSuratTugas('surat_tugas', 'Foto Surat Tugas / SPK'),
  ktp('ktp', 'Foto Tanda Pengenal Jaminan'),
  kendaraan('kendaraan', 'Foto Kendaraan / Tamu'),
  ktpJangkaPanjang('ktp_long_term', 'Foto Tanda Pengenal (Jangka Panjang)'),
  wajahJangkaPanjang('wajah_long_term', 'Foto Wajah (Jangka Panjang)'),
  platJangkaPendek('plat_short_term', 'Foto Plat Nomor (Terbaru)'),
  kendaraanJangkaPendek('kendaraan_short_term', 'Foto Kendaraan (Terbaru)');

  const EvidenceType(this.fileName, this.label);
  final String fileName;
  final String label;
}

abstract class ImageStorageRepository {
  bool get isCloudStorageConfigured;

  static bool isPdfPath(String path) =>
      path.trim().toLowerCase().endsWith('.pdf');

  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
    bool isPdf = false,
  });

  Future<String> uploadVisitorPhoto({
    required String visitorId,
    required EvidenceType type,
    required Uint8List rawBytes,
  });

  Future<String> uploadSuspiciousPhoto({
    required String reportId,
    required String fileName,
    required Uint8List rawBytes,
  });

  Future<String?> getSignedUrl(String path);
  Uint8List? getLocalPreviewBytes(String path);
}

class _CachedSignedUrl {
  const _CachedSignedUrl(this.url, this.expiresAt);
  final String url;
  final DateTime expiresAt;
}

/// Uploads compressed internal evidence photos to Supabase Storage private
/// bucket (`visit-evidence`) and generates cached short-lived signed URLs.
class SupabaseImageStorageRepository implements ImageStorageRepository {
  SupabaseImageStorageRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  final Map<String, _CachedSignedUrl> _urlCache = {};
  final Map<String, Uint8List> _localCache = {};

  @override
  bool get isCloudStorageConfigured => true;

  Future<String> _requireFirebaseIdToken() async {
    final user = fb.FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Sesi login Firebase tidak ditemukan. Silakan login ulang.');
    }
    final token = await user.getIdToken();
    if (token == null || token.trim().isEmpty) {
      throw Exception('Gagal mengambil token Firebase Auth untuk upload foto.');
    }
    return token;
  }

  @override
  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
    bool isPdf = false,
  }) async {
    final ext = isPdf ? 'pdf' : 'jpg';
    return _uploadToBucket(
      objectPath: 'kunjungan/$visitId/${type.fileName}.$ext',
      rawBytes: rawBytes,
      isPdf: isPdf,
    );
  }

  @override
  Future<String> uploadVisitorPhoto({
    required String visitorId,
    required EvidenceType type,
    required Uint8List rawBytes,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    return _uploadToBucket(
      objectPath: 'visitors/$visitorId/${type.fileName}_$ts.jpg',
      rawBytes: rawBytes,
    );
  }

  @override
  Future<String> uploadSuspiciousPhoto({
    required String reportId,
    required String fileName,
    required Uint8List rawBytes,
  }) async {
    return _uploadToBucket(
      objectPath: 'curiga/$reportId/$fileName.jpg',
      rawBytes: rawBytes,
    );
  }

  Future<String> _uploadToBucket({
    required String objectPath,
    required Uint8List rawBytes,
    bool isPdf = false,
  }) async {
    final payloadBytes = isPdf ? rawBytes : await _compressBytes(rawBytes);
    if (payloadBytes.length > 10 * 1024 * 1024) {
      throw Exception('Ukuran file melebihi batas maksimal 10 MB.');
    }
    final token = await _requireFirebaseIdToken();
    final contentType = isPdf ? 'application/pdf' : 'image/jpeg';

    try {
      final res = await _client.functions.invoke(
        'visit-photo',
        headers: {'Authorization': 'Bearer $token'},
        body: {
          'action': 'upload',
          'path': objectPath,
          'fileBase64': base64Encode(payloadBytes),
          'contentType': contentType,
        },
      );
      if (res.status >= 400) {
        final msg = (res.data is Map && res.data['error'] != null)
            ? res.data['error'].toString()
            : 'HTTP ${res.status}';
        throw Exception('Gagal mengunggah file ke Supabase: $msg');
      }
    } on FunctionException catch (e) {
      final details = e.details is Map && (e.details as Map)['error'] != null
          ? (e.details as Map)['error'].toString()
          : (e.reasonPhrase ?? e.toString());
      throw Exception('Upload file ke Supabase ditolak: $details');
    }

    _urlCache.remove(objectPath);
    _localCache[objectPath] = payloadBytes;
    return objectPath;
  }

  @override
  Future<String?> getSignedUrl(String path) async {
    if (path.startsWith('local://') || path.trim().isEmpty) return null;
    final now = DateTime.now();
    final cached = _urlCache[path];
    if (cached != null && now.isBefore(cached.expiresAt)) {
      return cached.url;
    }
    try {
      final token = await _requireFirebaseIdToken();
      final res = await _client.functions.invoke(
        'visit-photo',
        headers: {'Authorization': 'Bearer $token'},
        body: {
          'action': 'signed-url',
          'path': path,
        },
      );
      final data = res.data;
      final url = data is Map ? data['signedUrl'] as String? : null;
      if (url != null && url.isNotEmpty) {
        _urlCache[path] = _CachedSignedUrl(
          url,
          now.add(const Duration(minutes: 12)),
        );
        return url;
      }
      return null;
    } catch (e) {
      debugPrint('Failed to create Supabase signed URL: $e');
      return null;
    }
  }

  @override
  Uint8List? getLocalPreviewBytes(String path) => _localCache[path];

  Future<Uint8List> _compressBytes(Uint8List rawBytes) async {
    try {
      final result = await FlutterImageCompress.compressWithList(
        rawBytes,
        minWidth: 1280,
        minHeight: 1280,
        quality: 72,
        format: CompressFormat.jpeg,
      );
      if (result.isNotEmpty) return Uint8List.fromList(result);
    } catch (e) {
      debugPrint('Image compression fallback: $e');
    }
    return rawBytes;
  }
}

/// Firebase-first adapter before Supabase Storage credentials are connected.
/// Keeps compressed thumbnails in-memory so the UI flow works cleanly without
/// pushing large binary blobs into Cloud Firestore.
class LocalPreviewStorageRepository implements ImageStorageRepository {
  final Map<String, Uint8List> _memoryStore = <String, Uint8List>{};

  @override
  bool get isCloudStorageConfigured => false;

  @override
  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
    bool isPdf = false,
  }) async {
    final ext = isPdf ? 'pdf' : 'jpg';
    return _saveLocal(
      'local://kunjungan/$visitId/${type.fileName}.$ext',
      rawBytes,
      isPdf: isPdf,
    );
  }

  @override
  Future<String> uploadVisitorPhoto({
    required String visitorId,
    required EvidenceType type,
    required Uint8List rawBytes,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    return _saveLocal(
      'local://visitors/$visitorId/${type.fileName}_$ts.jpg',
      rawBytes,
    );
  }

  @override
  Future<String> uploadSuspiciousPhoto({
    required String reportId,
    required String fileName,
    required Uint8List rawBytes,
  }) async {
    return _saveLocal(
      'local://curiga/$reportId/$fileName.jpg',
      rawBytes,
    );
  }

  Future<String> _saveLocal(
    String localPath,
    Uint8List rawBytes, {
    bool isPdf = false,
  }) async {
    var bytes = rawBytes;
    if (!isPdf) {
      try {
        final compressed = await FlutterImageCompress.compressWithList(
          rawBytes,
          minWidth: 1024,
          minHeight: 1024,
          quality: 70,
          format: CompressFormat.jpeg,
        );
        if (compressed.isNotEmpty) {
          bytes = Uint8List.fromList(compressed);
        }
      } catch (_) {
        // Fallback to raw bytes if platform codec is unavailable (e.g. unit tests).
      }
    }
    _memoryStore[localPath] = bytes;
    return localPath;
  }

  @override
  Future<String?> getSignedUrl(String path) async => null;

  @override
  Uint8List? getLocalPreviewBytes(String path) => _memoryStore[path];
}
