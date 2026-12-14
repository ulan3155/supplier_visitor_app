import 'dart:typed_data';

import 'file_downloader_stub.dart'
    if (dart.library.js_interop) 'file_downloader_web.dart' as impl;

/// Downloads (Web) or opens the native save/share sheet (Android/iOS)
/// for an evidence image using either in-memory bytes or a signed URL.
class FileDownloader {
  const FileDownloader._();

  static Future<void> downloadImage({
    required String fileName,
    Uint8List? bytes,
    String? url,
  }) {
    final safeName = sanitizeFileName(fileName);
    return impl.downloadImageImpl(
      fileName: safeName,
      bytes: bytes,
      url: url,
    );
  }

  static String sanitizeFileName(String raw) {
    final cleaned = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) return 'lampiran_posgate.jpg';
    return cleaned.endsWith('.jpg') ||
            cleaned.endsWith('.jpeg') ||
            cleaned.endsWith('.png')
        ? cleaned
        : '$cleaned.jpg';
  }
}
