import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<void> downloadImageImpl({
  required String fileName,
  Uint8List? bytes,
  String? url,
}) async {
  if (bytes != null && bytes.isNotEmpty) {
    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'image/jpeg'),
    );
    _triggerBlobDownload(blob, fileName);
    return;
  }

  if (url == null || url.trim().isEmpty) {
    throw Exception('File foto belum tersedia untuk diunduh.');
  }

  try {
    final response = await web.window.fetch(url.toJS).toDart;
    if (!response.ok) {
      throw Exception('HTTP ${response.status}');
    }
    final blob = await response.blob().toDart;
    _triggerBlobDownload(blob, fileName);
  } catch (_) {
    // Fallback if browser blocks cross-origin blob fetch: open signed URL directly
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = fileName;
    anchor.target = '_blank';
    anchor.rel = 'noopener noreferrer';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }
}

void _triggerBlobDownload(web.Blob blob, String fileName) {
  final objectUrl = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = objectUrl;
  anchor.download = fileName;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(const Duration(seconds: 2), () {
    web.URL.revokeObjectURL(objectUrl);
  });
}
