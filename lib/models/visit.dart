import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/date_formatters.dart';
import 'identity_type.dart';

enum VisitStatus {
  dipinjam,
  selesai;

  String get value => name;

  String get label => switch (this) {
        VisitStatus.dipinjam => 'Dipinjam',
        VisitStatus.selesai => 'Selesai',
      };

  static VisitStatus fromString(String? raw) {
    return raw == 'selesai' ? VisitStatus.selesai : VisitStatus.dipinjam;
  }
}

enum VisitCategory {
  reguler('Reguler / Perorangan', 'Tamu umum, vendor, kurir'),
  instansi('Instansi / Rombongan', 'Dinas, rombongan, instansi resmi'),
  darurat('Darurat (Fast-Track)', 'Medis, Damkar, Polisi, Kritis, VIP');

  const VisitCategory(this.label, this.subtitle);

  final String label;
  final String subtitle;

  String get value => name;

  static VisitCategory fromString(String? raw) {
    return switch (raw) {
      'instansi' => VisitCategory.instansi,
      'darurat' => VisitCategory.darurat,
      _ => VisitCategory.reguler,
    };
  }
}

/// Supported emergency categories for Mode 3 (Fast-Track / Emergency).
class EmergencyCategories {
  const EmergencyCategories._();

  static const List<String> all = [
    'Medis',
    'Damkar',
    'Aparat Keamanan',
    'Gangguan Teknis',
    'VIP Mendadak',
  ];
}

class Visit {
  const Visit({
    required this.id,
    required this.visitorName,
    required this.companyName,
    required this.phoneNumber,
    required this.visitPurpose,
    required this.hostTarget,
    required this.visitorCardId,
    required this.visitorCardNumber,
    required this.checkInAt,
    required this.status,
    required this.checkInOfficerId,
    required this.checkInOfficerName,
    required this.cardReturned,
    required this.updatedAt,
    this.visitCategory = VisitCategory.reguler,
    this.emergencyCategory = '',
    this.positionTitle = '',
    this.personCount = 1,
    this.vehicleType = '',
    this.vehiclePlate = '',
    this.escortName = '',
    this.participantList = '',
    this.guaranteedIdType = IdentityType.ktp,
    this.guaranteedIdTypeOther = '',
    this.idVerifiedVisually = true,
    this.privacyConsent = true,
    this.isCollectiveCard = false,
    this.bypassCard = false,
    this.visitorCardIds = const <String>[],
    this.visitorCardNumbers = const <String>[],
    this.facePhotoPath,
    this.assignmentLetterPhotoPath,
    this.checkOutAt,
    this.checkOutOfficerId,
    this.checkOutOfficerName,
    this.checkOutNotes = '',
    this.notes = '',
  });

  final String id;
  final VisitCategory visitCategory;
  final String emergencyCategory;
  final String visitorName;
  final String companyName;
  final String positionTitle;
  final String phoneNumber;
  final int personCount;
  final String vehicleType;
  final String vehiclePlate;
  final String hostTarget;
  final String visitPurpose;
  final String escortName;
  final String participantList;
  final IdentityType guaranteedIdType;
  final String guaranteedIdTypeOther;
  final bool idVerifiedVisually;
  final bool privacyConsent;
  final bool isCollectiveCard;
  final bool bypassCard;
  final String visitorCardId;
  final String visitorCardNumber;
  final List<String> visitorCardIds;
  final List<String> visitorCardNumbers;
  final String? facePhotoPath;
  final String? assignmentLetterPhotoPath;
  final DateTime checkInAt;
  final DateTime? checkOutAt;
  final VisitStatus status;
  final String checkInOfficerId;
  final String checkInOfficerName;
  final String? checkOutOfficerId;
  final String? checkOutOfficerName;
  final bool cardReturned;
  final String checkOutNotes;
  final String notes;
  final DateTime updatedAt;

  String get guaranteedIdLabel =>
      guaranteedIdType.displayLabel(guaranteedIdTypeOther);

  List<String> get allCardIds {
    if (visitorCardIds.isNotEmpty) return visitorCardIds;
    if (visitorCardId.trim().isNotEmpty) return [visitorCardId.trim()];
    return const <String>[];
  }

  List<String> get allCardNumbers {
    if (visitorCardNumbers.isNotEmpty) return visitorCardNumbers;
    if (visitorCardNumber.trim().isNotEmpty) return [visitorCardNumber.trim()];
    return const <String>[];
  }

  bool get hasVisitorCard => allCardIds.isNotEmpty;

  String get displayCardTag {
    final numbers = allCardNumbers;
    if (numbers.isEmpty) {
      return switch (visitCategory) {
        VisitCategory.darurat => 'DARURAT',
        VisitCategory.instansi => isCollectiveCard ? 'KOLEKTIF' : 'INSTANSI',
        VisitCategory.reguler => 'TANPA KARTU',
      };
    }
    if (numbers.length == 1) return numbers.first;
    return '${numbers.first} +${numbers.length - 1}';
  }

  String get allCardsSummary {
    final numbers = allCardNumbers;
    if (numbers.isEmpty) {
      if (visitCategory == VisitCategory.darurat) return 'Bypass Tanpa Kartu';
      if (isCollectiveCard) return 'Kartu Kolektif / Tanpa Kartu Satuan';
      return 'Tanpa kartu';
    }
    return numbers.join(', ');
  }

  String get activeStatusLabel {
    if (!isActive) return 'Selesai';
    if (!hasVisitorCard) {
      return visitCategory == VisitCategory.darurat
          ? 'Darurat · Di Area'
          : 'Kolektif · Di Area';
    }
    return allCardNumbers.length > 1
        ? '${allCardNumbers.length} Kartu Aktif'
        : 'Aktif';
  }

  String get displayPrimaryTitle {
    if (visitCategory == VisitCategory.instansi &&
        companyName.trim().isNotEmpty) {
      return companyName;
    }
    if (visitCategory == VisitCategory.darurat &&
        companyName.trim().isNotEmpty) {
      return '${emergencyCategory.isNotEmpty ? '$emergencyCategory · ' : ''}$companyName';
    }
    return visitorName;
  }

  String get displaySecondarySubtitle {
    return switch (visitCategory) {
      VisitCategory.instansi => [
          'PJ: $visitorName${positionTitle.isNotEmpty ? ' ($positionTitle)' : ''}',
          if (personCount > 1) '$personCount orang',
          if (phoneNumber.isNotEmpty) phoneNumber,
        ].join(' · '),
      VisitCategory.darurat => [
          if (visitorName.isNotEmpty) visitorName,
          '$personCount personel',
          if (escortName.isNotEmpty) 'Pengawal: $escortName',
        ].join(' · '),
      VisitCategory.reguler => [
          if (companyName.isNotEmpty) companyName,
          if (personCount > 1) '$personCount orang',
          if (phoneNumber.isNotEmpty) phoneNumber,
        ].join(' · '),
    };
  }

  bool get isActive => status == VisitStatus.dipinjam;

  Duration elapsedDuration([DateTime? now]) {
    final end = checkOutAt ?? (now ?? DateTime.now());
    return end.difference(checkInAt);
  }

  bool isOverstay(int overstayHours, [DateTime? now]) {
    return DateFormatters.isOverstay(
      checkInAt: checkInAt,
      isActive: isActive,
      overstayHours: overstayHours,
      now: now,
    );
  }

  factory Visit.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final primaryId = (data['visitorCardId'] as String?) ?? '';
    final primaryNum = (data['visitorCardNumber'] as String?) ?? '';
    final rawIds = data['visitorCardIds'];
    final rawNums = data['visitorCardNumbers'];

    final cardIds = rawIds is List
        ? rawIds.whereType<String>().where((e) => e.isNotEmpty).toList()
        : (primaryId.isNotEmpty ? [primaryId] : const <String>[]);
    final cardNums = rawNums is List
        ? rawNums.whereType<String>().where((e) => e.isNotEmpty).toList()
        : (primaryNum.isNotEmpty ? [primaryNum] : const <String>[]);

    return Visit(
      id: doc.id,
      visitCategory:
          VisitCategory.fromString(data['visitCategory'] as String?),
      emergencyCategory: (data['emergencyCategory'] as String?) ?? '',
      visitorName: (data['visitorName'] as String?) ?? '',
      companyName: (data['companyName'] as String?) ?? '',
      positionTitle: (data['positionTitle'] as String?) ?? '',
      phoneNumber: (data['phoneNumber'] as String?) ?? '',
      personCount: (data['personCount'] as num?)?.toInt() ?? 1,
      vehicleType: (data['vehicleType'] as String?) ?? '',
      vehiclePlate: (data['vehiclePlate'] as String?) ?? '',
      hostTarget: (data['hostTarget'] as String?) ?? '',
      visitPurpose: (data['visitPurpose'] as String?) ?? '',
      escortName: (data['escortName'] as String?) ?? '',
      participantList: (data['participantList'] as String?) ?? '',
      guaranteedIdType:
          IdentityType.fromString(data['guaranteedIdType'] as String?),
      guaranteedIdTypeOther: (data['guaranteedIdTypeOther'] as String?) ?? '',
      idVerifiedVisually: (data['idVerifiedVisually'] as bool?) ??
          (data['ktpGuaranteed'] as bool?) ??
          false,
      privacyConsent: (data['privacyConsent'] as bool?) ?? true,
      isCollectiveCard: (data['isCollectiveCard'] as bool?) ?? false,
      bypassCard: (data['bypassCard'] as bool?) ?? false,
      visitorCardId: primaryId,
      visitorCardNumber: primaryNum,
      visitorCardIds: cardIds,
      visitorCardNumbers: cardNums,
      facePhotoPath: data['facePhotoPath'] as String?,
      assignmentLetterPhotoPath: data['assignmentLetterPhotoPath'] as String?,
      checkInAt: _parseDate(data['checkInAt']) ?? DateTime.now(),
      checkOutAt: _parseDate(data['checkOutAt']),
      status: VisitStatus.fromString(data['status'] as String?),
      checkInOfficerId: (data['checkInOfficerId'] as String?) ?? '',
      checkInOfficerName: (data['checkInOfficerName'] as String?) ?? '',
      checkOutOfficerId: data['checkOutOfficerId'] as String?,
      checkOutOfficerName: data['checkOutOfficerName'] as String?,
      cardReturned: (data['cardReturned'] as bool?) ?? false,
      checkOutNotes: (data['checkOutNotes'] as String?) ?? '',
      notes: (data['notes'] as String?) ?? '',
      updatedAt: _parseDate(data['updatedAt']) ?? DateTime.now(),
    );
  }

  factory Visit.fromSupabase(Map<String, dynamic> row) {
    final primaryId = (row['visitor_card_id'] as String?) ?? '';
    final primaryNum = (row['visitor_card_number'] as String?) ?? '';
    final rawIds = row['visitor_card_ids'];
    final rawNums = row['visitor_card_numbers'];

    final cardIds = rawIds is List
        ? rawIds.whereType<String>().where((e) => e.isNotEmpty).toList()
        : (primaryId.isNotEmpty ? [primaryId] : const <String>[]);
    final cardNums = rawNums is List
        ? rawNums.whereType<String>().where((e) => e.isNotEmpty).toList()
        : (primaryNum.isNotEmpty ? [primaryNum] : const <String>[]);

    return Visit(
      id: row['id'].toString(),
      visitCategory:
          VisitCategory.fromString(row['visit_category'] as String?),
      emergencyCategory: (row['emergency_category'] as String?) ?? '',
      visitorName: (row['visitor_name'] as String?) ?? '',
      companyName: (row['company_name'] as String?) ?? '',
      positionTitle: (row['position_title'] as String?) ?? '',
      phoneNumber: (row['phone_number'] as String?) ?? '',
      personCount: (row['person_count'] as num?)?.toInt() ?? 1,
      vehicleType: (row['vehicle_type'] as String?) ?? '',
      vehiclePlate: (row['vehicle_plate'] as String?) ?? '',
      hostTarget: (row['host_target'] as String?) ?? '',
      visitPurpose: (row['visit_purpose'] as String?) ?? '',
      escortName: (row['escort_name'] as String?) ?? '',
      participantList: (row['participant_list'] as String?) ?? '',
      guaranteedIdType:
          IdentityType.fromString(row['guaranteed_id_type'] as String?),
      guaranteedIdTypeOther:
          (row['guaranteed_id_type_other'] as String?) ?? '',
      idVerifiedVisually: (row['id_verified_visually'] as bool?) ?? false,
      privacyConsent: (row['privacy_consent'] as bool?) ?? true,
      isCollectiveCard: (row['is_collective_card'] as bool?) ?? false,
      bypassCard: (row['bypass_card'] as bool?) ?? false,
      visitorCardId: primaryId,
      visitorCardNumber: primaryNum,
      visitorCardIds: cardIds,
      visitorCardNumbers: cardNums,
      facePhotoPath: row['face_photo_path'] as String?,
      assignmentLetterPhotoPath: row['assignment_letter_photo_path'] as String?,
      checkInAt: _parseDate(row['check_in_at']) ?? DateTime.now(),
      checkOutAt: _parseDate(row['check_out_at']),
      status: VisitStatus.fromString(row['status'] as String?),
      checkInOfficerId: (row['check_in_officer_id'] as String?) ?? '',
      checkInOfficerName: (row['check_in_officer_name'] as String?) ?? '',
      checkOutOfficerId: row['check_out_officer_id'] as String?,
      checkOutOfficerName: row['check_out_officer_name'] as String?,
      cardReturned: (row['card_returned'] as bool?) ?? false,
      checkOutNotes: (row['check_out_notes'] as String?) ?? '',
      notes: (row['notes'] as String?) ?? '',
      updatedAt: _parseDate(row['updated_at']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final ids = allCardIds;
    final nums = allCardNumbers;
    return {
      'visitCategory': visitCategory.value,
      'emergencyCategory': emergencyCategory,
      'visitorName': visitorName,
      'companyName': companyName,
      'positionTitle': positionTitle,
      'phoneNumber': phoneNumber,
      'personCount': personCount,
      'vehicleType': vehicleType,
      'vehiclePlate': vehiclePlate,
      'hostTarget': hostTarget,
      'visitPurpose': visitPurpose,
      'escortName': escortName,
      'participantList': participantList,
      'guaranteedIdType': guaranteedIdType.value,
      'guaranteedIdTypeOther': guaranteedIdTypeOther,
      'idVerifiedVisually': idVerifiedVisually,
      'privacyConsent': privacyConsent,
      'isCollectiveCard': isCollectiveCard,
      'bypassCard': bypassCard,
      'visitorCardId': ids.isEmpty ? '' : ids.first,
      'visitorCardNumber': nums.isEmpty ? '' : nums.first,
      'visitorCardIds': ids,
      'visitorCardNumbers': nums,
      'facePhotoPath': facePhotoPath,
      'assignmentLetterPhotoPath': assignmentLetterPhotoPath,
      'checkInAt': Timestamp.fromDate(checkInAt),
      'checkOutAt': checkOutAt != null ? Timestamp.fromDate(checkOutAt!) : null,
      'status': status.value,
      'checkInOfficerId': checkInOfficerId,
      'checkInOfficerName': checkInOfficerName,
      'checkOutOfficerId': checkOutOfficerId,
      'checkOutOfficerName': checkOutOfficerName,
      'cardReturned': cardReturned,
      'checkOutNotes': checkOutNotes,
      'notes': notes,
      'updatedAt': Timestamp.fromDate(updatedAt),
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

/// Input payload for all 3 Check-In modes.
class VisitDraft {
  const VisitDraft({
    required this.visitCategory,
    required this.visitorName,
    required this.companyName,
    required this.phoneNumber,
    required this.hostTarget,
    required this.visitPurpose,
    this.emergencyCategory = '',
    this.positionTitle = '',
    this.personCount = 1,
    this.vehicleType = '',
    this.vehiclePlate = '',
    this.escortName = '',
    this.participantList = '',
    this.guaranteedIdType = IdentityType.ktp,
    this.guaranteedIdTypeOther = '',
    this.idVerifiedVisually = false,
    this.privacyConsent = false,
    this.isCollectiveCard = false,
    this.bypassCard = false,
    this.visitorCardId = '',
    this.visitorCardNumber = '',
    this.visitorCardIds = const <String>[],
    this.visitorCardNumbers = const <String>[],
    this.facePhotoPath,
    this.assignmentLetterPhotoPath,
    this.hasFacePhoto = false,
    this.notes = '',
  });

  final VisitCategory visitCategory;
  final String emergencyCategory;
  final String visitorName;
  final String companyName;
  final String positionTitle;
  final String phoneNumber;
  final int personCount;
  final String vehicleType;
  final String vehiclePlate;
  final String hostTarget;
  final String visitPurpose;
  final String escortName;
  final String participantList;
  final IdentityType guaranteedIdType;
  final String guaranteedIdTypeOther;
  final bool idVerifiedVisually;
  final bool privacyConsent;
  final bool isCollectiveCard;
  final bool bypassCard;
  final String visitorCardId;
  final String visitorCardNumber;
  final List<String> visitorCardIds;
  final List<String> visitorCardNumbers;
  final String? facePhotoPath;
  final String? assignmentLetterPhotoPath;

  /// Used during pre-upload validation when live selfie bytes are ready.
  final bool hasFacePhoto;
  final String notes;

  List<String> get effectiveCardIds {
    if (visitorCardIds.isNotEmpty) return visitorCardIds;
    if (visitorCardId.trim().isNotEmpty) return [visitorCardId.trim()];
    return const <String>[];
  }

  List<String> get effectiveCardNumbers {
    if (visitorCardNumbers.isNotEmpty) return visitorCardNumbers;
    if (visitorCardNumber.trim().isNotEmpty) return [visitorCardNumber.trim()];
    return const <String>[];
  }
}

class VisitValidationResult {
  const VisitValidationResult({
    required this.isValid,
    required this.fieldErrors,
    this.summaryMessage,
  });

  final bool isValid;
  final Map<String, String> fieldErrors;
  final String? summaryMessage;
}

/// Validates Check-In drafts according to the 3 Visitor Management System modes:
/// - Mode 1 (`reguler`): nama, jumlah_orang, no_hp, tujuan_pic, keperluan, jenis_identitas (visual),
///   foto_wajah (live selfie), kartu_visitor (exact match == jumlah_orang), persetujuan_privasi.
/// - Mode 2 (`instansi`): nama_instansi, nama_penanggung_jawab, no_hp, jumlah_orang, tujuan_pic,
///   keperluan, jenis_identitas (visual), foto_wajah (ketua), kartu_visitor (== jumlah_orang OR collective).
/// - Mode 3 (`darurat`): kategori_darurat, instansi_darurat, jumlah_personel, area_tujuan,
///   pic_pengawal, kartu_visitor (optional if bypassCard == true).
class VisitValidator {
  const VisitValidator._();

  static VisitValidationResult validateDraft(VisitDraft draft) {
    final errors = <String, String>{};
    final selectedIds = draft.effectiveCardIds;
    final hasFace = draft.hasFacePhoto ||
        (draft.facePhotoPath != null && draft.facePhotoPath!.trim().isNotEmpty);

    if (draft.personCount < 1 || draft.personCount > 500) {
      errors['personCount'] = 'Jumlah orang minimal 1 dan maksimal 500';
    }

    switch (draft.visitCategory) {
      case VisitCategory.reguler:
        if (draft.visitorName.trim().isEmpty) {
          errors['visitorName'] = 'Nama pengunjung wajib diisi';
        }
        final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
        if (digits.length < 8) {
          errors['phoneNumber'] = 'Nomor HP wajib diisi (min. 8 digit)';
        }
        if (draft.hostTarget.trim().isEmpty) {
          errors['hostTarget'] = 'Tujuan / PIC yang dituju wajib diisi';
        }
        if (draft.visitPurpose.trim().isEmpty) {
          errors['visitPurpose'] = 'Keperluan kunjungan wajib diisi';
        }
        if (draft.guaranteedIdType == IdentityType.lainnya &&
            draft.guaranteedIdTypeOther.trim().isEmpty) {
          errors['guaranteedIdTypeOther'] = 'Sebutkan jenis identitas lainnya';
        }
        if (!draft.idVerifiedVisually) {
          errors['idVerifiedVisually'] =
              'Verifikasi visual identitas wajib dikonfirmasi (tanpa upload KTP sesuai UU PDP)';
        }
        if (!hasFace) {
          errors['facePhoto'] = 'Foto wajah (Live Selfie) wajib diambil';
        }
        if (selectedIds.length != draft.personCount) {
          errors['visitorCard'] =
              'Jumlah kartu VISITOR (${selectedIds.length}) harus sama persis dengan jumlah orang (${draft.personCount})';
        }
        if (!draft.privacyConsent) {
          errors['privacyConsent'] =
              'Persetujuan privasi penggunaan data keamanan wajib dicentang';
        }

      case VisitCategory.instansi:
        if (draft.companyName.trim().isEmpty) {
          errors['companyName'] = 'Nama instansi / dinas wajib diisi';
        }
        if (draft.visitorName.trim().isEmpty) {
          errors['visitorName'] = 'Nama penanggung jawab wajib diisi';
        }
        final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
        if (digits.length < 8) {
          errors['phoneNumber'] = 'Nomor HP penanggung jawab wajib diisi';
        }
        if (draft.hostTarget.trim().isEmpty) {
          errors['hostTarget'] = 'Tujuan / PIC yang dituju wajib diisi';
        }
        if (draft.visitPurpose.trim().isEmpty) {
          errors['visitPurpose'] = 'Keperluan kunjungan wajib diisi';
        }
        if (draft.guaranteedIdType == IdentityType.lainnya &&
            draft.guaranteedIdTypeOther.trim().isEmpty) {
          errors['guaranteedIdTypeOther'] = 'Sebutkan jenis identitas lainnya';
        }
        if (!draft.idVerifiedVisually) {
          errors['idVerifiedVisually'] =
              'Verifikasi visual identitas ketua rombongan wajib dikonfirmasi';
        }
        if (!hasFace) {
          errors['facePhoto'] = 'Foto wajah ketua rombongan wajib diambil';
        }
        if (!draft.isCollectiveCard && selectedIds.length != draft.personCount) {
          errors['visitorCard'] =
              'Pilih ${draft.personCount} kartu sesuai jumlah orang, atau aktifkan Kartu Kolektif / Tanpa Kartu Satuan';
        }

      case VisitCategory.darurat:
        if (draft.emergencyCategory.trim().isEmpty) {
          errors['emergencyCategory'] = 'Pilih kategori darurat';
        }
        if (draft.companyName.trim().isEmpty) {
          errors['companyName'] = 'Nama instansi / kesatuan darurat wajib diisi';
        }
        if (draft.hostTarget.trim().isEmpty) {
          errors['hostTarget'] = 'Area tujuan wajib diisi';
        }
        if (draft.escortName.trim().isEmpty) {
          errors['escortName'] = 'Nama satpam / staf pengawal wajib diisi';
        }
        if (!draft.bypassCard && selectedIds.isEmpty) {
          errors['visitorCard'] =
              'Pilih kartu darurat atau aktifkan Bypass Tanpa Kartu';
        }
    }

    if (selectedIds.length > 50) {
      errors['visitorCard'] = 'Maksimal 50 kartu VISITOR dalam satu kunjungan';
    }

    if (errors.isNotEmpty) {
      return VisitValidationResult(
        isValid: false,
        fieldErrors: errors,
        summaryMessage: 'Data belum lengkap. Periksa isian yang ditandai.',
      );
    }

    return const VisitValidationResult(isValid: true, fieldErrors: {});
  }
}
