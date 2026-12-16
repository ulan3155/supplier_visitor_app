import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<void> downloadFileImpl({
  required String fileName,
  required String mimeType,
  Uint8List? bytes,
  String? url,
}) async {
  if (bytes != null && bytes.isNotEmpty) {
    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    _triggerBlobDownload(blob, fileName);
    return;
  }

  if (url == null || url.trim().isEmpty) {
    throw Exception('File belum tersedia untuk diunduh.');
  }

  try {
    final response = await web.window.fetch(url.toJS).toDart;
    if (!response.ok) {
      throw Exception('HTTP ${response.status}');
    }
    final blob = await response.blob().toDart;
    _triggerBlobDownload(blob, fileName);
  } catch (_) {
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

Future<void> openPdfImpl({
  required String fileName,
  Uint8List? bytes,
  String? url,
}) async {
  if (bytes != null && bytes.isNotEmpty) {
    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    );
    final objectUrl = web.URL.createObjectURL(blob);
    web.window.open(objectUrl, '_blank');
    Future<void>.delayed(const Duration(minutes: 2), () {
      web.URL.revokeObjectURL(objectUrl);
    });
    return;
  }

  if (url == null || url.trim().isEmpty) {
    throw Exception('Dokumen PDF belum tersedia.');
  }
  web.window.open(url, '_blank');
}

Future<Uint8List?> fetchBytesImpl(String url) async {
  if (url.trim().isEmpty) return null;
  try {
    final response = await web.window.fetch(url.toJS).toDart;
    if (!response.ok) return null;
    final buffer = await response.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  } catch (_) {
    return null;
  }
}

Future<bool> openExternalUrlImpl(String url) async {
  if (url.trim().isEmpty) return false;
  try {
    if (url.startsWith('mailto:') || url.startsWith('tel:')) {
      final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
      anchor.href = url;
      web.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
      return true;
    }
    web.window.open(url, '_blank', 'noopener,noreferrer');
    return true;
  } catch (_) {
    return false;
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
