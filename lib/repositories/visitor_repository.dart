import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import '../models/identity_type.dart';
import '../models/paged_result.dart';
import '../models/visitor_profile.dart';

class VisitorRepository {
  VisitorRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _visitorsRef =>
      _firestore.collection('visitors');

  String newVisitorId() => _visitorsRef.doc().id;

  Stream<List<VisitorProfile>> watchVisitors({int limit = 20}) {
    return _visitorsRef
        .orderBy('fullName')
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(VisitorProfile.fromFirestore).toList());
  }

  /// Cursor-based lazy pagination for the Master Visitor directory.
  Future<PagedResult<VisitorProfile>> fetchVisitorsPage({
    int limit = 20,
    Object? cursor,
  }) async {
    Query<Map<String, dynamic>> query = _visitorsRef
        .orderBy('fullName')
        .limit(limit);
    if (cursor is DocumentSnapshot<Map<String, dynamic>>) {
      query = query.startAfterDocument(cursor);
    }
    final snap = await query.get();
    final items = snap.docs.map(VisitorProfile.fromFirestore).toList();
    return PagedResult<VisitorProfile>(
      items: items,
      cursor: snap.docs.isNotEmpty ? snap.docs.last : cursor,
      hasMore: snap.docs.length == limit,
    );
  }

  /// Lightweight fetch for the Check-in quick picker (avoids streaming full directory).
  Future<List<VisitorProfile>> fetchQuickVisitors({int limit = 12}) async {
    final snap = await _visitorsRef.orderBy('fullName').limit(limit).get();
    return snap.docs.map(VisitorProfile.fromFirestore).toList();
  }

  Future<VisitorProfile> createVisitor({
    String? forcedId,
    required String fullName,
    required IdentityType idType,
    String idTypeOther = '',
    required String nik,
    required String companyName,
    required String activePhone,
    required String address,
    required String vehicleType,
    required String vehicleBrandModel,
    required String vehiclePlate,
    required String notes,
    required AppUser actor,
    VisitorStatus status = VisitorStatus.aktif,
    bool isVerified = false,
    String? ktpLongTermPhotoPath,
    String? faceLongTermPhotoPath,
    String? plateShortTermPhotoPath,
    String? vehicleShortTermPhotoPath,
  }) async {
    final cleanIdNumber = nik.trim();
    final cleanIdOther = idType == IdentityType.lainnya ? idTypeOther.trim() : '';
    final idLabel = idType.displayLabel(cleanIdOther);

    if (fullName.trim().isEmpty) {
      throw Exception('Nama lengkap visitor wajib diisi');
    }
    if (idType == IdentityType.lainnya && cleanIdOther.isEmpty) {
      throw Exception('Sebutkan jenis tanda pengenal lainnya');
    }
    if (cleanIdNumber.length < 6) {
      throw Exception('Nomor $idLabel minimal 6 karakter');
    }
    if (companyName.trim().isEmpty) {
      throw Exception('Instansi / perusahaan wajib diisi');
    }
    if (activePhone.replaceAll(RegExp(r'[^0-9+]'), '').length < 8) {
      throw Exception('Nomor HP aktif minimal 8 digit');
    }

    final existingId = await _visitorsRef
        .where('nik', isEqualTo: cleanIdNumber)
        .limit(1)
        .get();
    if (existingId.docs.isNotEmpty) {
      throw Exception('Visitor dengan nomor $idLabel $cleanIdNumber sudah terdaftar');
    }

    final docRef = forcedId != null ? _visitorsRef.doc(forcedId) : _visitorsRef.doc();
    final now = DateTime.now();
    final normalizedPlate = vehiclePlate.trim().toUpperCase();
    final hasShortTermPhoto = (plateShortTermPhotoPath?.isNotEmpty ?? false) ||
        (vehicleShortTermPhotoPath?.isNotEmpty ?? false);

    final profile = VisitorProfile(
      id: docRef.id,
      fullName: fullName.trim(),
      idType: idType,
      idTypeOther: cleanIdOther,
      nik: cleanIdNumber,
      companyName: companyName.trim(),
      activePhone: activePhone.trim(),
      address: address.trim(),
      // Security officers can only create active, unverified profiles.
      status: actor.isAdmin ? status : VisitorStatus.aktif,
      isVerified: actor.isAdmin ? isVerified : false,
      vehicleType: vehicleType.trim(),
      vehicleBrandModel: vehicleBrandModel.trim(),
      vehiclePlate: normalizedPlate,
      knownPlates: normalizedPlate.isEmpty ? const [] : [normalizedPlate],
      ktpLongTermPhotoPath: ktpLongTermPhotoPath,
      faceLongTermPhotoPath: faceLongTermPhotoPath,
      plateShortTermPhotoPath: plateShortTermPhotoPath,
      vehicleShortTermPhotoPath: vehicleShortTermPhotoPath,
      shortTermUpdatedAt: hasShortTermPhoto ? now : null,
      visitCount: 0,
      lastVisitAt: null,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
      createdByUid: actor.uid,
      updatedByUid: actor.uid,
    );

    await docRef.set(profile.toFirestore());
    return profile;
  }

  /// Updates operational & short-term fields (allowed for both Security & Admin).
  Future<void> updateOperationalData({
    required VisitorProfile existing,
    required AppUser actor,
    required String activePhone,
    required String vehicleType,
    required String vehicleBrandModel,
    required String vehiclePlate,
    required String notes,
    String? plateShortTermPhotoPath,
    String? vehicleShortTermPhotoPath,
  }) async {
    final normalizedPlate = vehiclePlate.trim().toUpperCase();
    final plates = <String>[...existing.knownPlates];
    if (normalizedPlate.isNotEmpty && !plates.contains(normalizedPlate)) {
      plates.insert(0, normalizedPlate);
    }
    final cappedPlates = plates.take(20).toList();
    final now = DateTime.now();

    final shortTermChanged =
        (plateShortTermPhotoPath != null &&
            plateShortTermPhotoPath != existing.plateShortTermPhotoPath) ||
        (vehicleShortTermPhotoPath != null &&
            vehicleShortTermPhotoPath != existing.vehicleShortTermPhotoPath);

    await _visitorsRef.doc(existing.id).update({
      'activePhone': activePhone.trim(),
      'vehicleType': vehicleType.trim(),
      'vehicleBrandModel': vehicleBrandModel.trim(),
      'vehiclePlate': normalizedPlate,
      'knownPlates': cappedPlates,
      'plateShortTermPhotoPath':
          plateShortTermPhotoPath ?? existing.plateShortTermPhotoPath,
      'vehicleShortTermPhotoPath':
          vehicleShortTermPhotoPath ?? existing.vehicleShortTermPhotoPath,
      'shortTermUpdatedAt': shortTermChanged
          ? Timestamp.fromDate(now)
          : (existing.shortTermUpdatedAt != null
              ? Timestamp.fromDate(existing.shortTermUpdatedAt!)
              : null),
      'notes': notes.trim(),
      'updatedAt': Timestamp.fromDate(now),
      'updatedByUid': actor.uid,
    });
  }

  /// Full update including Admin/Supervisor-only identity, status, verification,
  /// and long-term photos (ID document & Face).
  Future<void> updateByAdmin({
    required VisitorProfile existing,
    required AppUser actor,
    required String fullName,
    required IdentityType idType,
    String idTypeOther = '',
    required String nik,
    required String companyName,
    required String activePhone,
    required String address,
    required VisitorStatus status,
    required bool isVerified,
    required String vehicleType,
    required String vehicleBrandModel,
    required String vehiclePlate,
    required String notes,
    String? ktpLongTermPhotoPath,
    String? faceLongTermPhotoPath,
    String? plateShortTermPhotoPath,
    String? vehicleShortTermPhotoPath,
  }) async {
    if (!actor.isAdmin) {
      throw Exception('Hanya Admin / Supervisor yang dapat mengubah data ini');
    }
    final cleanIdOther = idType == IdentityType.lainnya ? idTypeOther.trim() : '';
    if (idType == IdentityType.lainnya && cleanIdOther.isEmpty) {
      throw Exception('Sebutkan jenis tanda pengenal lainnya');
    }

    final normalizedPlate = vehiclePlate.trim().toUpperCase();
    final plates = <String>[...existing.knownPlates];
    if (normalizedPlate.isNotEmpty && !plates.contains(normalizedPlate)) {
      plates.insert(0, normalizedPlate);
    }
    final cappedPlates = plates.take(20).toList();
    final now = DateTime.now();

    final shortTermChanged =
        (plateShortTermPhotoPath != null &&
            plateShortTermPhotoPath != existing.plateShortTermPhotoPath) ||
        (vehicleShortTermPhotoPath != null &&
            vehicleShortTermPhotoPath != existing.vehicleShortTermPhotoPath);

    await _visitorsRef.doc(existing.id).update({
      'fullName': fullName.trim(),
      'idType': idType.value,
      'idTypeOther': cleanIdOther,
      'nik': nik.trim(),
      'companyName': companyName.trim(),
      'activePhone': activePhone.trim(),
      'address': address.trim(),
      'status': status.value,
      'isVerified': isVerified,
      'vehicleType': vehicleType.trim(),
      'vehicleBrandModel': vehicleBrandModel.trim(),
      'vehiclePlate': normalizedPlate,
      'knownPlates': cappedPlates,
      'ktpLongTermPhotoPath':
          ktpLongTermPhotoPath ?? existing.ktpLongTermPhotoPath,
      'faceLongTermPhotoPath':
          faceLongTermPhotoPath ?? existing.faceLongTermPhotoPath,
      'plateShortTermPhotoPath':
          plateShortTermPhotoPath ?? existing.plateShortTermPhotoPath,
      'vehicleShortTermPhotoPath':
          vehicleShortTermPhotoPath ?? existing.vehicleShortTermPhotoPath,
      'shortTermUpdatedAt': shortTermChanged
          ? Timestamp.fromDate(now)
          : (existing.shortTermUpdatedAt != null
              ? Timestamp.fromDate(existing.shortTermUpdatedAt!)
              : null),
      'notes': notes.trim(),
      'updatedAt': Timestamp.fromDate(now),
      'updatedByUid': actor.uid,
    });
  }

  /// Called automatically after Check-in so vehicle & visit stats stay fresh.
  Future<void> recordVisitCheckIn({
    required VisitorProfile visitor,
    required AppUser actor,
    required String activePhone,
    required String vehiclePlate,
    String? vehiclePhotoPath,
  }) async {
    final normalizedPlate = vehiclePlate.trim().toUpperCase();
    final plates = <String>[...visitor.knownPlates];
    if (normalizedPlate.isNotEmpty && !plates.contains(normalizedPlate)) {
      plates.insert(0, normalizedPlate);
    }
    final now = DateTime.now();

    await _visitorsRef.doc(visitor.id).update({
      'activePhone': activePhone.trim(),
      'vehiclePlate': normalizedPlate.isEmpty
          ? visitor.vehiclePlate
          : normalizedPlate,
      'knownPlates': plates.take(20).toList(),
      'vehicleShortTermPhotoPath':
          vehiclePhotoPath ?? visitor.vehicleShortTermPhotoPath,
      'shortTermUpdatedAt': vehiclePhotoPath != null
          ? Timestamp.fromDate(now)
          : (visitor.shortTermUpdatedAt != null
              ? Timestamp.fromDate(visitor.shortTermUpdatedAt!)
              : null),
      'visitCount': visitor.visitCount + 1,
      'lastVisitAt': Timestamp.fromDate(now),
      'updatedAt': Timestamp.fromDate(now),
      'updatedByUid': actor.uid,
    });
  }

  Future<void> deleteVisitor(VisitorProfile visitor) async {
    await _visitorsRef.doc(visitor.id).delete();
  }
}

