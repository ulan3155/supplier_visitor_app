import 'package:cloud_firestore/cloud_firestore.dart';

import 'identity_type.dart';

enum VisitorStatus {
  aktif,
  blacklist,
  nonaktif;

  String get value => name;

  String get label => switch (this) {
        VisitorStatus.aktif => 'Aktif',
        VisitorStatus.blacklist => 'Blacklist',
        VisitorStatus.nonaktif => 'Nonaktif',
      };

  static VisitorStatus fromString(String? raw) {
    return switch (raw) {
      'blacklist' => VisitorStatus.blacklist,
      'nonaktif' => VisitorStatus.nonaktif,
      _ => VisitorStatus.aktif,
    };
  }
}

/// Master Visitor Profile storing:
/// 1) Identity (KTP / SIM / Paspor / KITAS / ID Card / lainnya) & verification (Admin/Supervisor-controlled)
/// 2) Long-term photos (ID document, Face — Admin/Supervisor-controlled)
/// 3) Active vehicle & Short-term photos (Plat nomor, Kendaraan — updated on visits)
class VisitorProfile {
  const VisitorProfile({
    required this.id,
    required this.fullName,
    required this.idType,
    required this.nik,
    required this.companyName,
    required this.activePhone,
    required this.status,
    required this.isVerified,
    required this.visitCount,
    required this.createdAt,
    required this.updatedAt,
    required this.createdByUid,
    required this.updatedByUid,
    this.idTypeOther = '',
    this.address = '',
    this.vehicleType = '',
    this.vehicleBrandModel = '',
    this.vehiclePlate = '',
    this.knownPlates = const <String>[],
    this.ktpLongTermPhotoPath,
    this.faceLongTermPhotoPath,
    this.plateShortTermPhotoPath,
    this.vehicleShortTermPhotoPath,
    this.shortTermUpdatedAt,
    this.lastVisitAt,
    this.notes = '',
  });

  final String id;
  final String fullName;
  final IdentityType idType;
  final String idTypeOther;

  /// Identity document number (NIK KTP, No. SIM, No. Paspor, etc.).
  final String nik;
  final String companyName;
  final String activePhone;
  final String address;
  final VisitorStatus status;
  final bool isVerified;

  final String vehicleType;
  final String vehicleBrandModel;
  final String vehiclePlate;
  final List<String> knownPlates;

  /// Long-term photos (permanent identity records — Admin/Supervisor managed).
  final String? ktpLongTermPhotoPath;
  final String? faceLongTermPhotoPath;

  /// Short-term photos (updated frequently per visit — Security & Admin).
  final String? plateShortTermPhotoPath;
  final String? vehicleShortTermPhotoPath;
  final DateTime? shortTermUpdatedAt;

  final int visitCount;
  final DateTime? lastVisitAt;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdByUid;
  final String updatedByUid;

  String get idLabel => idType.displayLabel(idTypeOther);
  bool get isBlacklisted => status == VisitorStatus.blacklist;
  bool get isInactive => status == VisitorStatus.nonaktif;

  int get longTermPhotoCount => [
        ktpLongTermPhotoPath,
        faceLongTermPhotoPath,
      ].where((e) => e != null && e.trim().isNotEmpty).length;

  int get shortTermPhotoCount => [
        plateShortTermPhotoPath,
        vehicleShortTermPhotoPath,
      ].where((e) => e != null && e.trim().isNotEmpty).length;

  String get vehicleSummary {
    final parts = [
      if (vehicleType.trim().isNotEmpty) vehicleType.trim(),
      if (vehicleBrandModel.trim().isNotEmpty) vehicleBrandModel.trim(),
      if (vehiclePlate.trim().isNotEmpty) vehiclePlate.trim(),
    ];
    return parts.isEmpty ? 'Belum ada data kendaraan' : parts.join(' · ');
  }

  factory VisitorProfile.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawPlates = data['knownPlates'];
    final plates = rawPlates is List
        ? rawPlates.whereType<String>().toList()
        : const <String>[];

    return VisitorProfile(
      id: doc.id,
      fullName: (data['fullName'] as String?) ?? '',
      idType: IdentityType.fromString(data['idType'] as String?),
      idTypeOther: (data['idTypeOther'] as String?) ?? '',
      nik: (data['nik'] as String?) ?? '',
      companyName: (data['companyName'] as String?) ?? '',
      activePhone: (data['activePhone'] as String?) ?? '',
      address: (data['address'] as String?) ?? '',
      status: VisitorStatus.fromString(data['status'] as String?),
      isVerified: (data['isVerified'] as bool?) ?? false,
      vehicleType: (data['vehicleType'] as String?) ?? '',
      vehicleBrandModel: (data['vehicleBrandModel'] as String?) ?? '',
      vehiclePlate: (data['vehiclePlate'] as String?) ?? '',
      knownPlates: plates,
      ktpLongTermPhotoPath: data['ktpLongTermPhotoPath'] as String?,
      faceLongTermPhotoPath: data['faceLongTermPhotoPath'] as String?,
      plateShortTermPhotoPath: data['plateShortTermPhotoPath'] as String?,
      vehicleShortTermPhotoPath: data['vehicleShortTermPhotoPath'] as String?,
      shortTermUpdatedAt: _parseDate(data['shortTermUpdatedAt']),
      visitCount: (data['visitCount'] as num?)?.toInt() ?? 0,
      lastVisitAt: _parseDate(data['lastVisitAt']),
      notes: (data['notes'] as String?) ?? '',
      createdAt: _parseDate(data['createdAt']) ?? DateTime.now(),
      updatedAt: _parseDate(data['updatedAt']) ?? DateTime.now(),
      createdByUid: (data['createdByUid'] as String?) ?? '',
      updatedByUid: (data['updatedByUid'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'fullName': fullName,
      'idType': idType.value,
      'idTypeOther': idTypeOther,
      'nik': nik,
      'companyName': companyName,
      'activePhone': activePhone,
      'address': address,
      'status': status.value,
      'isVerified': isVerified,
      'vehicleType': vehicleType,
      'vehicleBrandModel': vehicleBrandModel,
      'vehiclePlate': vehiclePlate,
      'knownPlates': knownPlates,
      'ktpLongTermPhotoPath': ktpLongTermPhotoPath,
      'faceLongTermPhotoPath': faceLongTermPhotoPath,
      'plateShortTermPhotoPath': plateShortTermPhotoPath,
      'vehicleShortTermPhotoPath': vehicleShortTermPhotoPath,
      'shortTermUpdatedAt': shortTermUpdatedAt != null
          ? Timestamp.fromDate(shortTermUpdatedAt!)
          : null,
      'visitCount': visitCount,
      'lastVisitAt':
          lastVisitAt != null ? Timestamp.fromDate(lastVisitAt!) : null,
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdByUid': createdByUid,
      'updatedByUid': updatedByUid,
    };
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

