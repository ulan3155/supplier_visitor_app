import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import '../models/identity_type.dart';
import '../models/suspicious_report.dart';

class SuspiciousReportRepository {
  SuspiciousReportRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _reportsRef =>
      _firestore.collection('laporan_curiga');

  String newReportId() => _reportsRef.doc().id;

  Stream<List<SuspiciousReport>> watchReports({int limit = 25}) {
    return _reportsRef
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(SuspiciousReport.fromFirestore).toList());
  }

  Future<SuspiciousReport> createReport({
    String? forcedId,
    required String visitCategory,
    required String visitorName,
    required String companyName,
    required String phoneNumber,
    required int personCount,
    required String vehicleType,
    required String vehiclePlate,
    required String hostTarget,
    required String visitPurpose,
    required IdentityType idType,
    required String idTypeOther,
    required String suspicionReason,
    required String copiedSummary,
    required String? facePhotoPath,
    required String idCardPhotoPath,
    required AppUser officer,
  }) async {
    final cleanReason = suspicionReason.trim();
    if (cleanReason.isEmpty) {
      throw Exception('Alasan tinjau tamu / kecurigaan wajib diisi');
    }
    if (idCardPhotoPath.trim().isEmpty) {
      throw Exception('Foto identitas / KTP wajib diambil untuk Laporan Curiga');
    }

    final docRef = forcedId != null ? _reportsRef.doc(forcedId) : _reportsRef.doc();
    final now = DateTime.now();

    final report = SuspiciousReport(
      id: docRef.id,
      visitCategory: visitCategory,
      visitorName:
          visitorName.trim().isEmpty ? 'Tidak teridentifikasi' : visitorName.trim(),
      companyName: companyName.trim(),
      phoneNumber: phoneNumber.trim(),
      personCount: personCount.clamp(1, 500),
      vehicleType: vehicleType.trim(),
      vehiclePlate: vehiclePlate.trim().toUpperCase(),
      hostTarget: hostTarget.trim(),
      visitPurpose: visitPurpose.trim(),
      idType: idType,
      idTypeOther: idType == IdentityType.lainnya ? idTypeOther.trim() : '',
      suspicionReason: cleanReason,
      copiedSummary: copiedSummary.trim(),
      facePhotoPath: facePhotoPath,
      idCardPhotoPath: idCardPhotoPath.trim(),
      status: SuspiciousReportStatus.terbuka,
      reportedByUid: officer.uid,
      reportedByName: officer.name,
      reviewedByUid: null,
      reviewedByName: null,
      reviewNotes: '',
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(report.toFirestore());
    return report;
  }

  Future<void> updateStatusByAdmin({
    required SuspiciousReport report,
    required SuspiciousReportStatus status,
    required AppUser admin,
    required String reviewNotes,
  }) async {
    await _reportsRef.doc(report.id).update({
      'status': status.value,
      'reviewedByUid': admin.uid,
      'reviewedByName': admin.name,
      'reviewNotes': reviewNotes.trim(),
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<void> deleteReportByAdmin(SuspiciousReport report) async {
    await _reportsRef.doc(report.id).delete();
  }
}
