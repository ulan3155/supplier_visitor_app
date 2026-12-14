import 'dart:io';
import 'dart:typed_data';

import 'package:printing/printing.dart';

Future<void> downloadImageImpl({
  required String fileName,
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
        throw Exception('Gagal mengunduh foto (HTTP ${response.statusCode})');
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
    throw Exception('File foto belum tersedia untuk diunduh.');
  }

  await Printing.sharePdf(bytes: resolved, filename: fileName);
}
