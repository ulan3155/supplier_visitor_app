import 'package:cloud_firestore/cloud_firestore.dart';

import 'identity_type.dart';

enum SuspiciousReportStatus {
  terbuka,
  ditinjau,
  selesai;

  String get value => name;

  String get label => switch (this) {
        SuspiciousReportStatus.terbuka => 'Perlu Tinjauan',
        SuspiciousReportStatus.ditinjau => 'Sedang Ditinjau',
        SuspiciousReportStatus.selesai => 'Selesai',
      };

  static SuspiciousReportStatus fromString(String? raw) {
    return switch (raw) {
      'ditinjau' => SuspiciousReportStatus.ditinjau,
      'selesai' => SuspiciousReportStatus.selesai,
      _ => SuspiciousReportStatus.terbuka,
    };
  }
}

class SuspiciousReport {
  const SuspiciousReport({
    required this.id,
    required this.visitCategory,
    required this.visitorName,
    required this.companyName,
    required this.phoneNumber,
    required this.personCount,
    required this.vehicleType,
    required this.vehiclePlate,
    required this.hostTarget,
    required this.visitPurpose,
    required this.idType,
    required this.idTypeOther,
    required this.suspicionReason,
    required this.copiedSummary,
    required this.facePhotoPath,
    required this.idCardPhotoPath,
    required this.status,
    required this.reportedByUid,
    required this.reportedByName,
    required this.reviewedByUid,
    required this.reviewedByName,
    required this.reviewNotes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String visitCategory;
  final String visitorName;
  final String companyName;
  final String phoneNumber;
  final int personCount;
  final String vehicleType;
  final String vehiclePlate;
  final String hostTarget;
  final String visitPurpose;
  final IdentityType idType;
  final String idTypeOther;
  final String suspicionReason;
  final String copiedSummary;
  final String? facePhotoPath;
  final String idCardPhotoPath;
  final SuspiciousReportStatus status;
  final String reportedByUid;
  final String reportedByName;
  final String? reviewedByUid;
  final String? reviewedByName;
  final String reviewNotes;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get idLabel => idType.displayLabel(idTypeOther);
  bool get isOpen => status != SuspiciousReportStatus.selesai;

  static String buildCopiedSummary({
    required String categoryLabel,
    required String visitorName,
    required String companyName,
    required String phoneNumber,
    required int personCount,
    required String vehicleType,
    required String vehiclePlate,
    required String hostTarget,
    required String visitPurpose,
    required String idLabel,
    required String suspicionReason,
    required String officerName,
  }) {
    final vehicleText = [
      if (vehicleType.isNotEmpty && vehicleType != 'Tanpa Kendaraan')
        vehicleType,
      if (vehiclePlate.isNotEmpty) vehiclePlate.toUpperCase(),
    ].join(' · ');

    final lines = <String>[
      '[LAPORAN CURIGA / TINJAU TAMU - VISITOR MANAGEMENT APP]',
      'Kategori: $categoryLabel ($personCount orang)',
      'Nama: ${visitorName.trim().isEmpty ? '-' : visitorName.trim()}',
      'Instansi: ${companyName.trim().isEmpty ? '-' : companyName.trim()}',
      'No. HP: ${phoneNumber.trim().isEmpty ? '-' : phoneNumber.trim()}',
      'Kendaraan: ${vehicleText.isEmpty ? 'Tanpa Kendaraan' : vehicleText}',
      'Tujuan / PIC: ${hostTarget.trim().isEmpty ? '-' : hostTarget.trim()}',
      'Keperluan: ${visitPurpose.trim().isEmpty ? '-' : visitPurpose.trim()}',
      'Identitas diperlihatkan: $idLabel',
      'Alasan curiga: ${suspicionReason.trim().isEmpty ? '-' : suspicionReason.trim()}',
      'Petugas Pos: $officerName',
    ];
    return lines.join('\n');
  }

  factory SuspiciousReport.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return SuspiciousReport(
      id: doc.id,
      visitCategory: (data['visitCategory'] as String?) ?? 'reguler',
      visitorName: (data['visitorName'] as String?) ?? '-',
      companyName: (data['companyName'] as String?) ?? '',
      phoneNumber: (data['phoneNumber'] as String?) ?? '',
      personCount: (data['personCount'] as num?)?.toInt() ?? 1,
      vehicleType: (data['vehicleType'] as String?) ?? '',
      vehiclePlate: (data['vehiclePlate'] as String?) ?? '',
      hostTarget: (data['hostTarget'] as String?) ?? '',
      visitPurpose: (data['visitPurpose'] as String?) ?? '',
      idType: IdentityType.fromString(data['idType'] as String?),
      idTypeOther: (data['idTypeOther'] as String?) ?? '',
      suspicionReason: (data['suspicionReason'] as String?) ?? '',
      copiedSummary: (data['copiedSummary'] as String?) ?? '',
      facePhotoPath: data['facePhotoPath'] as String?,
      idCardPhotoPath: (data['idCardPhotoPath'] as String?) ?? '',
      status: SuspiciousReportStatus.fromString(data['status'] as String?),
      reportedByUid: (data['reportedByUid'] as String?) ?? '',
      reportedByName: (data['reportedByName'] as String?) ?? '-',
      reviewedByUid: data['reviewedByUid'] as String?,
      reviewedByName: data['reviewedByName'] as String?,
      reviewNotes: (data['reviewNotes'] as String?) ?? '',
      createdAt: _parseTimestamp(data['createdAt']) ?? DateTime.now(),
      updatedAt: _parseTimestamp(data['updatedAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'visitCategory': visitCategory,
      'visitorName': visitorName,
      'companyName': companyName,
      'phoneNumber': phoneNumber,
      'personCount': personCount,
      'vehicleType': vehicleType,
      'vehiclePlate': vehiclePlate,
      'hostTarget': hostTarget,
      'visitPurpose': visitPurpose,
      'idType': idType.value,
      'idTypeOther': idTypeOther,
      'suspicionReason': suspicionReason,
      'copiedSummary': copiedSummary,
      'facePhotoPath': facePhotoPath,
      'idCardPhotoPath': idCardPhotoPath,
      'status': status.value,
      'reportedByUid': reportedByUid,
      'reportedByName': reportedByName,
      'reviewedByUid': reviewedByUid,
      'reviewedByName': reviewedByName,
      'reviewNotes': reviewNotes,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  static DateTime? _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }
}
