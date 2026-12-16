import 'dart:io';
import 'dart:typed_data';

import 'package:printing/printing.dart';

Future<Uint8List> _resolveBytes({
  Uint8List? bytes,
  String? url,
}) async {
  Uint8List? resolved = bytes;

  if ((resolved == null || resolved.isEmpty) &&
      url != null &&
      url.trim().isNotEmpty) {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode >= 400) {
        throw Exception('Gagal mengunduh file (HTTP ${response.statusCode})');
      }
      final chunks = <int>[];
      await for (final chunk in response) {
        chunks.addAll(chunk);
      }
      resolved = Uint8List.fromList(chunks);
    } finally {
      client.close(force: true);
    }
  }

  if (resolved == null || resolved.isEmpty) {
    throw Exception('File belum tersedia.');
  }
  return resolved;
}

Future<void> downloadFileImpl({
  required String fileName,
  required String mimeType,
  Uint8List? bytes,
  String? url,
}) async {
  final resolved = await _resolveBytes(bytes: bytes, url: url);
  await Printing.sharePdf(bytes: resolved, filename: fileName);
}

Future<void> openPdfImpl({
  required String fileName,
  Uint8List? bytes,
  String? url,
}) async {
  final resolved = await _resolveBytes(bytes: bytes, url: url);
  await Printing.layoutPdf(
    name: fileName,
    onLayout: (_) async => resolved,
  );
}

Future<Uint8List?> fetchBytesImpl(String url) async {
  if (url.trim().isEmpty) return null;
  try {
    return await _resolveBytes(url: url);
  } catch (_) {
    return null;
  }
}

Future<bool> openExternalUrlImpl(String url) async {
  return false;
}
