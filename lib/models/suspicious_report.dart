import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/date_formatters.dart';
import 'identity_type.dart';
import 'pos_settings.dart';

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

  String get vehicleSummary {
    final parts = <String>[
      if (vehicleType.trim().isNotEmpty &&
          vehicleType.trim() != 'Tanpa Kendaraan')
        vehicleType.trim(),
      if (vehiclePlate.trim().isNotEmpty) vehiclePlate.trim().toUpperCase(),
    ];
    return parts.isEmpty ? 'Tanpa Kendaraan' : parts.join(' · ');
  }

  /// Formal reference code for Police / SPKT reporting, e.g. `LP-SEC/20261216/482910`.
  String get polriReferenceNumber {
    final dt = createdAt.toLocal();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final cleanedId = id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    final suffix = cleanedId.length >= 6
        ? cleanedId.substring(cleanedId.length - 6)
        : cleanedId.padLeft(6, '0');
    return 'LP-SEC/$y$m$d/$suffix';
  }

  String get defaultPolriChronology {
    final parts = <String>[
      'Pada ${DateFormatters.dateTime(createdAt)} WIB, seseorang yang mengaku bernama ${visitorName.trim().isEmpty ? '-' : visitorName.trim()}${companyName.trim().isNotEmpty ? ' dari ${companyName.trim()}' : ''} mendatangi pos keamanan dengan tujuan ${hostTarget.trim().isEmpty ? '-' : hostTarget.trim()} untuk keperluan ${visitPurpose.trim().isEmpty ? '-' : visitPurpose.trim()}.',
      'Saat verifikasi identitas ($idLabel) oleh petugas pos ($reportedByName), ditemukan indikasi mencurigakan: ${suspicionReason.trim().isEmpty ? '-' : suspicionReason.trim()}.',
      if (reviewNotes.trim().isNotEmpty)
        'Catatan tinjauan internal: ${reviewNotes.trim()}.',
    ];
    return parts.join(' ');
  }

  static const String defaultPolriInitialAction =
      'Akses masuk ditahan di pos keamanan, petugas mengamankan dokumentasi foto identitas serta foto wajah terlapor, dan segera meneruskan laporan ini ke pihak Kepolisian (POLRI) untuk penanganan lebih lanjut.';

  static String normalizeIndoWhatsAppNumber(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('0')) return '62${digits.substring(1)}';
    if (digits.startsWith('8')) return '62$digits';
    return digits;
  }

  /// Generates a ready-to-send formal Indonesian police report text
  /// for SPKT Polsek/Polres, Bhabinkamtibmas WhatsApp, Email, or Dumas Presisi.
  String buildPolriTextReport({
    PosSettings settings = PosSettings.defaults,
    String targetPolriUnit = '',
    String chronology = '',
    String initialAction = '',
    String reporterPhone = '',
  }) {
    final unit = targetPolriUnit.trim().isEmpty
        ? 'Kepolisian Sektor / Resor Setempat (Cq. SPKT POLRI)'
        : targetPolriUnit.trim();
    final resolvedChronology =
        chronology.trim().isEmpty ? defaultPolriChronology : chronology.trim();
    final resolvedAction = initialAction.trim().isEmpty
        ? defaultPolriInitialAction
        : initialAction.trim();
    final hasFace = facePhotoPath != null && facePhotoPath!.trim().isNotEmpty;
    final hasIdPhoto = idCardPhotoPath.trim().isNotEmpty;

    final lines = <String>[
      '========================================',
      'LAPORAN KEJADIAN ORANG MENCURIGAKAN',
      'SIAP TINDAK LANJUT KEPOLISIAN (POLRI)',
      '========================================',
      'No. Referensi : $polriReferenceNumber',
      'Kepada Yth.   : $unit',
      'Tanggal/Jam   : ${DateFormatters.dateTime(createdAt)} WIB',
      '',
      'I. IDENTITAS PELAPOR & TKP',
      '- Instansi Pelapor : ${settings.companyDisplayName}',
      '- Lokasi / TKP     : ${settings.siteLocation.trim().isEmpty ? '-' : settings.siteLocation.trim()}',
      '- Petugas Pelapor  : $reportedByName',
      if (reporterPhone.trim().isNotEmpty)
        '- Kontak Pelapor   : ${reporterPhone.trim()}',
      if (reviewedByName != null && reviewedByName!.trim().isNotEmpty)
        '- Supervisor/Admin : ${reviewedByName!.trim()}',
      '',
      'II. DATA TERLAPOR / ORANG MENCURIGAKAN',
      '- Nama (Pengakuan) : ${visitorName.trim().isEmpty ? '-' : visitorName.trim()}',
      '- Asal / Instansi  : ${companyName.trim().isEmpty ? 'Perorangan / Tidak disebutkan' : companyName.trim()}',
      '- No. HP           : ${phoneNumber.trim().isEmpty ? '-' : phoneNumber.trim()}',
      '- Kategori / Jml   : ${visitCategory.toUpperCase()} ($personCount orang)',
      '- Identitas        : $idLabel',
      '- Kendaraan        : $vehicleSummary',
      '- Tujuan / PIC     : ${hostTarget.trim().isEmpty ? '-' : hostTarget.trim()}',
      '- Keperluan Klaim  : ${visitPurpose.trim().isEmpty ? '-' : visitPurpose.trim()}',
      '',
      'III. ALASAN KECURIGAAN & KRONOLOGI',
      '- Alasan Utama     : ${suspicionReason.trim().isEmpty ? '-' : suspicionReason.trim()}',
      '- Kronologi        : $resolvedChronology',
      '- Tindakan Awal    : $resolvedAction',
      '',
      'IV. BUKTI PENDUKUNG (TERLAMPIR DI PDF)',
      '- Foto $idLabel : ${hasIdPhoto ? 'Tersedia (terlampir pada PDF Laporan POLRI)' : 'Belum tersedia'}',
      '- Foto Wajah      : ${hasFace ? 'Tersedia (terlampir pada PDF Laporan POLRI)' : 'Belum tersedia'}',
      '',
      'Demikian laporan kejadian ini kami sampaikan dengan sebenarnya untuk dapat ditindaklanjuti sesuai prosedur hukum yang berlaku. Terima kasih.',
      '',
      'Hormat kami,',
      '$reportedByName — Pos Keamanan ${settings.companyDisplayName}',
      '(Darurat POLRI 24 Jam: Call Center 110)',
    ];
    return lines.join('\n');
  }

  String buildPolriWhatsAppUrl({
    PosSettings settings = PosSettings.defaults,
    String targetPolriUnit = '',
    String chronology = '',
    String initialAction = '',
    String reporterPhone = '',
    String policeWhatsAppNumber = '',
  }) {
    final text = buildPolriTextReport(
      settings: settings,
      targetPolriUnit: targetPolriUnit,
      chronology: chronology,
      initialAction: initialAction,
      reporterPhone: reporterPhone,
    );
    final normalizedPhone = normalizeIndoWhatsAppNumber(policeWhatsAppNumber);
    final encodedText = Uri.encodeComponent(text);
    if (normalizedPhone.isEmpty) {
      return 'https://wa.me/?text=$encodedText';
    }
    return 'https://wa.me/$normalizedPhone?text=$encodedText';
  }

  String buildPolriEmailUrl({
    PosSettings settings = PosSettings.defaults,
    String targetPolriUnit = '',
    String chronology = '',
    String initialAction = '',
    String reporterPhone = '',
    String policeEmail = '',
  }) {
    final subject = Uri.encodeComponent(
      '[$polriReferenceNumber] Laporan Orang Mencurigakan — ${settings.companyDisplayName}',
    );
    final body = Uri.encodeComponent(
      buildPolriTextReport(
        settings: settings,
        targetPolriUnit: targetPolriUnit,
        chronology: chronology,
        initialAction: initialAction,
        reporterPhone: reporterPhone,
      ),
    );
    return 'mailto:${policeEmail.trim()}?subject=$subject&body=$body';
  }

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
