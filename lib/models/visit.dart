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
  reguler('Reguler', 'Tamu umum, kurir, vendor, pelamar kerja'),
  instansi('Instansi', 'Pejabat, tamu dinas, audit, rombongan resmi'),
  darurat('Darurat', 'Medis, pemadam kebakaran, polisi, teknisi darurat');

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
    if (visitorCardId.trim().isNotEmpty && visitorCardNumber.trim().isNotEmpty) {
      return [visitorCardNumber.trim()];
    }
    return const <String>[];
  }

  bool get hasVisitorCard => allCardIds.isNotEmpty;

  String get displayCardTag {
    final numbers = allCardNumbers;
    if (numbers.isEmpty) {
      return switch (visitCategory) {
        VisitCategory.darurat =>
          visitorCardNumber.trim().isNotEmpty ? visitorCardNumber.trim() : 'DARURAT',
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
      if (visitCategory == VisitCategory.darurat) {
        final tag = visitorCardNumber.trim().isNotEmpty
            ? visitorCardNumber.trim()
            : 'DARURAT';
        return '$tag (Bypass)';
      }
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
        : (primaryId.isNotEmpty && primaryNum.isNotEmpty
            ? [primaryNum]
            : const <String>[]);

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
        : (primaryId.isNotEmpty && primaryNum.isNotEmpty
            ? [primaryNum]
            : const <String>[]);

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
    final resolvedCardNumber = nums.isNotEmpty
        ? nums.first
        : (visitCategory == VisitCategory.darurat && bypassCard
            ? (visitorCardNumber.trim().isNotEmpty
                ? visitorCardNumber.trim()
                : 'DARURAT')
            : '');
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
      'visitorCardNumber': resolvedCardNumber,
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
    this.assignmentLetterNumber = '',
    this.hasFacePhoto = false,
    this.hasAssignmentLetterPhoto = false,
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

  /// Optional/required letter number for Mode Instansi (persisted cleanly inside `notes`
  /// so existing Firestore schema remains 100% unchanged).
  final String assignmentLetterNumber;

  /// Used during pre-upload validation when live selfie / letter bytes are ready.
  final bool hasFacePhoto;
  final bool hasAssignmentLetterPhoto;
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

/// Validates Check-In drafts dynamically according to the 3 visit categories:
/// 1) `reguler`: Nama Lengkap, No. HP, Nopol, Tujuan, Keperluan, Identitas (visual + consent),
///    Foto Wajah (wajib), Nomor Kartu Visitor (exact match == jumlah_orang).
///    Pendamping & Jumlah Orang (>1) opsional via toggle.
/// 2) `instansi`: Nama Instansi/Lembaga, Nomor/Unggah Surat Tugas/Undangan,
///    Nama Perwakilan/Ketua, No. HP, Nopol, Tujuan, Keperluan, Pendamping/LO (wajib),
///    Identitas perwakilan (wajib), Foto Wajah (disarankan/opsional), Nomor Kartu Visitor Khusus (wajib).
/// 3) `darurat`: Nama Petugas/Unit Darurat, Asal Unit/Instansi Darurat, Alasan/Lokasi Darurat.
///    Nopol, Jumlah Orang, Pendamping opsional; bypass identitas, foto wajah, dan kartu visitor (DARURAT/BYPASS).
class VisitValidator {
  const VisitValidator._();

  static const int maxRegulerPersonCount = 3;

  static VisitValidationResult validateDraft(VisitDraft draft) {
    final errors = <String, String>{};
    final selectedIds = draft.effectiveCardIds;
    final hasFace = draft.hasFacePhoto ||
        (draft.facePhotoPath != null && draft.facePhotoPath!.trim().isNotEmpty);
    final hasAssignmentLetter = draft.hasAssignmentLetterPhoto ||
        (draft.assignmentLetterPhotoPath != null &&
            draft.assignmentLetterPhotoPath!.trim().isNotEmpty) ||
        draft.assignmentLetterNumber.trim().isNotEmpty ||
        draft.notes.trim().isNotEmpty;

    if (draft.visitCategory == VisitCategory.reguler) {
      if (draft.personCount < 1 || draft.personCount > maxRegulerPersonCount) {
        errors['personCount'] =
            'Mode Reguler maksimal $maxRegulerPersonCount orang (gunakan mode Instansi jika lebih dari $maxRegulerPersonCount orang)';
      }
    } else if (draft.personCount < 1 || draft.personCount > 500) {
      errors['personCount'] = 'Jumlah orang minimal 1 dan maksimal 500';
    }

    switch (draft.visitCategory) {
      case VisitCategory.reguler:
        if (draft.visitorName.trim().isEmpty) {
          errors['visitorName'] = 'Nama lengkap wajib diisi';
        }
        final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
        if (digits.length < 8) {
          errors['phoneNumber'] = 'Nomor HP wajib diisi (min. 8 digit)';
        }
        if (draft.vehiclePlate.trim().isEmpty) {
          errors['vehiclePlate'] = 'Nomor Polisi (Nopol) wajib diisi';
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
              'Verifikasi identitas & validasi foto wajib dikonfirmasi';
        }
        if (!hasFace) {
          errors['facePhoto'] = 'Foto wajah wajib diambil';
        }
        if (selectedIds.length != draft.personCount) {
          errors['visitorCard'] = draft.personCount == 1
              ? 'Nomor Kartu Visitor wajib dipilih'
              : 'Jumlah kartu VISITOR (${selectedIds.length}) harus sama dengan jumlah orang (${draft.personCount})';
        }
        if (!draft.privacyConsent) {
          errors['privacyConsent'] =
              'Persetujuan pencatatan keamanan wajib dikonfirmasi';
        }

      case VisitCategory.instansi:
        if (draft.companyName.trim().isEmpty) {
          errors['companyName'] = 'Nama instansi / lembaga asal wajib diisi';
        }
        if (draft.visitorName.trim().isEmpty) {
          errors['visitorName'] =
              'Nama perwakilan / ketua rombongan wajib diisi';
        }
        final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
        if (digits.length < 8) {
          errors['phoneNumber'] = 'Nomor HP perwakilan wajib diisi (min. 8 digit)';
        }
        if (draft.vehiclePlate.trim().isEmpty) {
          errors['vehiclePlate'] = 'Nomor Polisi (Nopol) wajib diisi';
        }
        if (draft.hostTarget.trim().isEmpty) {
          errors['hostTarget'] = 'Tujuan / PIC yang dituju wajib diisi';
        }
        if (draft.visitPurpose.trim().isEmpty) {
          errors['visitPurpose'] = 'Keperluan kunjungan wajib diisi';
        }
        if (draft.escortName.trim().isEmpty) {
          errors['escortName'] =
              'Pendamping / Liaison Officer (LO) wajib diisi';
        }
        if (!hasAssignmentLetter) {
          errors['assignmentLetter'] =
              'Nomor atau unggah foto Surat Tugas / Undangan wajib diisi';
        }
        if (draft.guaranteedIdType == IdentityType.lainnya &&
            draft.guaranteedIdTypeOther.trim().isEmpty) {
          errors['guaranteedIdTypeOther'] = 'Sebutkan jenis identitas lainnya';
        }
        if (!draft.idVerifiedVisually) {
          errors['idVerifiedVisually'] =
              'Verifikasi identitas perwakilan / ketua wajib dikonfirmasi';
        }
        if (draft.isCollectiveCard) {
          if (selectedIds.isEmpty) {
            errors['visitorCard'] =
                'Pilih minimal 1 Nomor Kartu Visitor Khusus perwakilan';
          }
        } else if (selectedIds.length != draft.personCount) {
          errors['visitorCard'] =
              'Pilih ${draft.personCount} Nomor Kartu Visitor Khusus, atau aktifkan Kartu Kolektif (min. 1 kartu)';
        }

      case VisitCategory.darurat:
        if (draft.visitorName.trim().isEmpty) {
          errors['visitorName'] = 'Nama petugas / unit darurat wajib diisi';
        }
        if (draft.companyName.trim().isEmpty) {
          errors['companyName'] = 'Asal unit / instansi darurat wajib diisi';
        }
        if (draft.hostTarget.trim().isEmpty &&
            draft.visitPurpose.trim().isEmpty) {
          errors['hostTarget'] = 'Alasan / lokasi darurat wajib diisi';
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
