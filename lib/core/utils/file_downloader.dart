import 'dart:typed_data';

import 'file_downloader_stub.dart'
    if (dart.library.js_interop) 'file_downloader_web.dart' as impl;

/// Downloads (Web) or opens the native save/share sheet (Android/iOS)
/// for an evidence image or PDF document using in-memory bytes or a signed URL.
class FileDownloader {
  const FileDownloader._();

  static Future<void> downloadImage({
    required String fileName,
    Uint8List? bytes,
    String? url,
  }) {
    final safeName = sanitizeFileName(fileName);
    final isPdf = safeName.endsWith('.pdf');
    return impl.downloadFileImpl(
      fileName: safeName,
      mimeType: isPdf ? 'application/pdf' : 'image/jpeg',
      bytes: bytes,
      url: url,
    );
  }

  static Future<void> openPdfDocument({
    required String fileName,
    Uint8List? bytes,
    String? url,
  }) {
    final safeName = sanitizeFileName(fileName, defaultExtension: '.pdf');
    return impl.openPdfImpl(
      fileName: safeName,
      bytes: bytes,
      url: url,
    );
  }

  static Future<Uint8List?> fetchBytes(String url) {
    return impl.fetchBytesImpl(url);
  }

  static Future<bool> openExternalUrl(String url) {
    return impl.openExternalUrlImpl(url);
  }

  static String sanitizeFileName(
    String raw, {
    String defaultExtension = '.jpg',
  }) {
    final cleaned = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) return 'lampiran_visitor_app$defaultExtension';
    if (cleaned.endsWith('.jpg') ||
        cleaned.endsWith('.jpeg') ||
        cleaned.endsWith('.png') ||
        cleaned.endsWith('.webp') ||
        cleaned.endsWith('.pdf')) {
      return cleaned;
    }
    return '$cleaned$defaultExtension';
  }
}
