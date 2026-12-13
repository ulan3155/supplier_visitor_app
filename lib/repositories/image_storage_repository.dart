import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';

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

  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
  });

  Future<String> uploadVisitorPhoto({
    required String visitorId,
    required EvidenceType type,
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

  @override
  bool get isCloudStorageConfigured => true;

  @override
  Future<String> uploadEvidence({
    required String visitId,
    required EvidenceType type,
    required Uint8List rawBytes,
  }) async {
    return _uploadToBucket(
      objectPath: 'kunjungan/$visitId/${type.fileName}.jpg',
      rawBytes: rawBytes,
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

  Future<String> _uploadToBucket({
    required String objectPath,
    required Uint8List rawBytes,
  }) async {
    final compressed = await _compressBytes(rawBytes);
    try {
      await _client.storage.from(AppConfig.supabaseEvidenceBucket).uploadBinary(
            objectPath,
            compressed,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
    } on StorageException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('jwt') ||
          msg.contains('row-level security') ||
          e.statusCode == '401' ||
          e.statusCode == '403') {
        throw Exception(
          'Upload foto ke Supabase ditolak (${e.message}). Pastikan Firebase Third-Party Auth (supplier-visitor-app) sudah diaktifkan di dashboard Supabase.',
        );
      }
      throw Exception('Gagal mengunggah foto ke Supabase: ${e.message}');
    }
    _urlCache.remove(objectPath);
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
      final url = await _client.storage
          .from(AppConfig.supabaseEvidenceBucket)
          .createSignedUrl(path, 900); // 15 minutes
      _urlCache[path] = _CachedSignedUrl(
        url,
        now.add(const Duration(minutes: 12)),
      );
      return url;
    } catch (e) {
      debugPrint('Failed to create Supabase signed URL: $e');
      return null;
    }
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
    return _saveLocal(
      'local://kunjungan/$visitId/${type.fileName}.jpg',
      rawBytes,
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

  Future<String> _saveLocal(String localPath, Uint8List rawBytes) async {
    var bytes = rawBytes;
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
    _memoryStore[localPath] = bytes;
    return localPath;
  }

  @override
  Future<String?> getSignedUrl(String path) async => null;

  @override
  Uint8List? getLocalPreviewBytes(String path) => _memoryStore[path];
}
