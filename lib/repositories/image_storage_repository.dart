import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';

enum EvidenceType {
  ktp('ktp', 'Foto KTP Jaminan'),
  barang('barang', 'Foto Barang'),
  suratJalan('surat_jalan', 'Foto Surat Jalan'),
  kendaraan('kendaraan', 'Foto Plat Kendaraan');

  const EvidenceType(this.fileName, this.label);
  final String fileName;
  final String label;
}

abstract class ImageStorageRepository {
  bool get isCloudStorageConfigured;

  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
  });

  Future<String?> getSignedUrl(String path);
  Uint8List? getLocalPreviewBytes(String path);
}

/// Uploads compressed internal evidence photos to Supabase Storage private
/// bucket (`visit-evidence`) and generates short-lived signed URLs.
class SupabaseImageStorageRepository implements ImageStorageRepository {
  SupabaseImageStorageRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  bool get isCloudStorageConfigured => true;

  @override
  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
  }) async {
    final compressed = await _compressBytes(rawBytes);
    final objectPath = 'kunjungan/$visitId/${type.fileName}.jpg';

    await _client.storage.from(AppConfig.supabaseEvidenceBucket).uploadBinary(
          objectPath,
          compressed,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
    return objectPath;
  }

  @override
  Future<String?> getSignedUrl(String path) async {
    if (path.startsWith('local://')) return null;
    return _client.storage
        .from(AppConfig.supabaseEvidenceBucket)
        .createSignedUrl(path, 900); // 15 minutes
  }

  @override
  Uint8List? getLocalPreviewBytes(String path) => null;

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
  }) async {
    Uint8List bytes = rawBytes;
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
    final localPath = 'local://kunjungan/$visitId/${type.fileName}.jpg';
    _memoryStore[localPath] = bytes;
    return localPath;
  }

  @override
  Future<String?> getSignedUrl(String path) async => null;

  @override
  Uint8List? getLocalPreviewBytes(String path) => _memoryStore[path];
}
