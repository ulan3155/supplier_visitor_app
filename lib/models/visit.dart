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
  reguler('Reguler', 'Tamu / Vendor / Kurir'),
  instansi('Instansi / Setempat', 'RT/RW, Kelurahan, Babinsa, Dinas'),
  darurat('Aparat / Darurat', 'Operasi Polisi, Damkar, Ambulans');

  const VisitCategory(this.label, this.subtitle);

  final String label;
  final String subtitle;

  String get value => name;

  bool get requiresCardAndId => this == VisitCategory.reguler;

  static VisitCategory fromString(String? raw) {
    return switch (raw) {
      'instansi' => VisitCategory.instansi,
      'darurat' => VisitCategory.darurat,
      _ => VisitCategory.reguler,
    };
  }
}

class Visit {
  const Visit({
    required this.id,
    required this.visitorName,
    required this.companyName,
    required this.phoneNumber,
    required this.visitPurpose,
    required this.ktpGuaranteed,
    required this.visitorCardId,
    required this.visitorCardNumber,
    required this.checkInAt,
    required this.status,
    required this.checkInOfficerId,
    required this.checkInOfficerName,
    required this.ktpReturned,
    required this.cardReturned,
    required this.updatedAt,
    this.visitorCardIds = const <String>[],
    this.visitorCardNumbers = const <String>[],
    this.visitCategory = VisitCategory.reguler,
    this.personCount = 1,
    this.officialLetterNumber = '',
    this.guaranteedIdType = IdentityType.ktp,
    this.guaranteedIdTypeOther = '',
    this.hostTarget = '',
    this.checkOutAt,
    this.checkOutOfficerId,
    this.checkOutOfficerName,
    this.vehiclePlate = '',
    this.notes = '',
    this.ktpPhotoPath,
    this.vehiclePhotoPath,
  });

  final String id;
  final VisitCategory visitCategory;
  final int personCount;
  final String officialLetterNumber;
  final String visitorName;
  final String companyName;
  final String phoneNumber;
  final String visitPurpose;
  final String hostTarget;
  final IdentityType guaranteedIdType;
  final String guaranteedIdTypeOther;
  final bool ktpGuaranteed;
  final String visitorCardId;
  final String visitorCardNumber;
  final List<String> visitorCardIds;
  final List<String> visitorCardNumbers;
  final DateTime checkInAt;
  final DateTime? checkOutAt;
  final VisitStatus status;
  final String checkInOfficerId;
  final String checkInOfficerName;
  final String? checkOutOfficerId;
  final String? checkOutOfficerName;
  final String vehiclePlate;
  final String notes;
  final String? ktpPhotoPath;
  final String? vehiclePhotoPath;
  final bool ktpReturned;
  final bool cardReturned;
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

  /// Compact tag shown in the signature monospace badge across cards & tables.
  String get displayCardTag {
    final numbers = allCardNumbers;
    if (numbers.isEmpty) {
      return switch (visitCategory) {
        VisitCategory.darurat => 'DARURAT',
        VisitCategory.instansi => 'INSTANSI',
        VisitCategory.reguler => 'TANPA KARTU',
      };
    }
    if (numbers.length == 1) return numbers.first;
    return '${numbers.first} +${numbers.length - 1}';
  }

  String get allCardsSummary {
    final numbers = allCardNumbers;
    if (numbers.isEmpty) return 'Tanpa kartu';
    return numbers.join(', ');
  }

  String get activeStatusLabel {
    if (!isActive) return 'Selesai';
    if (!hasVisitorCard) {
      return visitCategory == VisitCategory.darurat
          ? 'Di Lokasi (Darurat)'
          : 'Di Lokasi';
    }
    return allCardNumbers.length > 1
        ? '${allCardNumbers.length} Kartu Dipinjam'
        : 'Dipinjam';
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

  int get evidenceCount => [
        ktpPhotoPath,
        vehiclePhotoPath,
      ].where((e) => e != null && e.trim().isNotEmpty).length;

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
      personCount: (data['personCount'] as num?)?.toInt() ?? 1,
      officialLetterNumber: (data['officialLetterNumber'] as String?) ?? '',
      visitorName: (data['visitorName'] as String?) ?? '',
      companyName: (data['companyName'] as String?) ?? '',
      phoneNumber: (data['phoneNumber'] as String?) ?? '',
      visitPurpose: (data['visitPurpose'] as String?) ?? '',
      hostTarget: (data['hostTarget'] as String?) ?? '',
      guaranteedIdType:
          IdentityType.fromString(data['guaranteedIdType'] as String?),
      guaranteedIdTypeOther: (data['guaranteedIdTypeOther'] as String?) ?? '',
      ktpGuaranteed: (data['ktpGuaranteed'] as bool?) ?? false,
      visitorCardId: primaryId,
      visitorCardNumber: primaryNum,
      visitorCardIds: cardIds,
      visitorCardNumbers: cardNums,
      checkInAt: _parseDate(data['checkInAt']) ?? DateTime.now(),
      checkOutAt: _parseDate(data['checkOutAt']),
      status: VisitStatus.fromString(data['status'] as String?),
      checkInOfficerId: (data['checkInOfficerId'] as String?) ?? '',
      checkInOfficerName: (data['checkInOfficerName'] as String?) ?? '',
      checkOutOfficerId: data['checkOutOfficerId'] as String?,
      checkOutOfficerName: data['checkOutOfficerName'] as String?,
      vehiclePlate: (data['vehiclePlate'] as String?) ?? '',
      notes: (data['notes'] as String?) ?? '',
      ktpPhotoPath: data['ktpPhotoPath'] as String?,
      vehiclePhotoPath: data['vehiclePhotoPath'] as String?,
      ktpReturned: (data['ktpReturned'] as bool?) ?? false,
      cardReturned: (data['cardReturned'] as bool?) ?? false,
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
      personCount: (row['person_count'] as num?)?.toInt() ?? 1,
      officialLetterNumber:
          (row['official_letter_number'] as String?) ?? '',
      visitorName: (row['visitor_name'] as String?) ?? '',
      companyName: (row['company_name'] as String?) ?? '',
      phoneNumber: (row['phone_number'] as String?) ?? '',
      visitPurpose: (row['visit_purpose'] as String?) ?? '',
      hostTarget: (row['host_target'] as String?) ?? '',
      guaranteedIdType:
          IdentityType.fromString(row['guaranteed_id_type'] as String?),
      guaranteedIdTypeOther:
          (row['guaranteed_id_type_other'] as String?) ?? '',
      ktpGuaranteed: (row['ktp_guaranteed'] as bool?) ?? false,
      visitorCardId: primaryId,
      visitorCardNumber: primaryNum,
      visitorCardIds: cardIds,
      visitorCardNumbers: cardNums,
      checkInAt: _parseDate(row['check_in_at']) ?? DateTime.now(),
      checkOutAt: _parseDate(row['check_out_at']),
      status: VisitStatus.fromString(row['status'] as String?),
      checkInOfficerId: (row['check_in_officer_id'] as String?) ?? '',
      checkInOfficerName: (row['check_in_officer_name'] as String?) ?? '',
      checkOutOfficerId: row['check_out_officer_id'] as String?,
      checkOutOfficerName: row['check_out_officer_name'] as String?,
      vehiclePlate: (row['vehicle_plate'] as String?) ?? '',
      notes: (row['notes'] as String?) ?? '',
      ktpPhotoPath: row['ktp_photo_path'] as String?,
      vehiclePhotoPath: row['vehicle_photo_path'] as String?,
      ktpReturned: (row['ktp_returned'] as bool?) ?? false,
      cardReturned: (row['card_returned'] as bool?) ?? false,
      updatedAt: _parseDate(row['updated_at']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final ids = allCardIds;
    final nums = allCardNumbers;
    return {
      'visitCategory': visitCategory.value,
      'personCount': personCount,
      'officialLetterNumber': officialLetterNumber,
      'visitorName': visitorName,
      'companyName': companyName,
      'phoneNumber': phoneNumber,
      'visitPurpose': visitPurpose,
      'hostTarget': hostTarget,
      'guaranteedIdType': guaranteedIdType.value,
      'guaranteedIdTypeOther': guaranteedIdTypeOther,
      'ktpGuaranteed': ktpGuaranteed,
      'visitorCardId': ids.isEmpty ? '' : ids.first,
      'visitorCardNumber': nums.isEmpty ? '' : nums.first,
      'visitorCardIds': ids,
      'visitorCardNumbers': nums,
      'checkInAt': Timestamp.fromDate(checkInAt),
      'checkOutAt': checkOutAt != null ? Timestamp.fromDate(checkOutAt!) : null,
      'status': status.value,
      'checkInOfficerId': checkInOfficerId,
      'checkInOfficerName': checkInOfficerName,
      'checkOutOfficerId': checkOutOfficerId,
      'checkOutOfficerName': checkOutOfficerName,
      'vehiclePlate': vehiclePlate,
      'notes': notes,
      'ktpPhotoPath': ktpPhotoPath,
      'vehiclePhotoPath': vehiclePhotoPath,
      'ktpReturned': ktpReturned,
      'cardReturned': cardReturned,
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

/// Input payload for Check-in (Tambah Kunjungan).
class VisitDraft {
  const VisitDraft({
    required this.visitorName,
    required this.companyName,
    required this.phoneNumber,
    required this.visitPurpose,
    required this.ktpGuaranteed,
    required this.visitorCardId,
    required this.visitorCardNumber,
    this.visitorCardIds = const <String>[],
    this.visitorCardNumbers = const <String>[],
    this.requireVisitorCard = false,
    this.visitCategory = VisitCategory.reguler,
    this.personCount = 1,
    this.officialLetterNumber = '',
    this.guaranteedIdType = IdentityType.ktp,
    this.guaranteedIdTypeOther = '',
    this.hostTarget = '',
    this.vehiclePlate = '',
    this.notes = '',
    this.ktpPhotoPath,
    this.vehiclePhotoPath,
  });

  final VisitCategory visitCategory;
  final int personCount;
  final String officialLetterNumber;
  final String visitorName;
  final String companyName;
  final String phoneNumber;
  final String visitPurpose;
  final String hostTarget;
  final IdentityType guaranteedIdType;
  final String guaranteedIdTypeOther;
  final bool ktpGuaranteed;
  final String visitorCardId;
  final String visitorCardNumber;
  final List<String> visitorCardIds;
  final List<String> visitorCardNumbers;

  /// True when the Instansi visitor-card toggle is switched ON.
  final bool requireVisitorCard;
  final String vehiclePlate;
  final String notes;
  final String? ktpPhotoPath;
  final String? vehiclePhotoPath;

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

/// Validates Check-in drafts with category-aware rules:
/// - `reguler`: strict ASI check (nama, instansi, HP, keperluan, jaminan ID, kartu VISITOR).
/// - `instansi`: optional VISITOR card toggle; when ON, allows selecting 1..personCount cards.
/// - `darurat`: rapid security log without card or ID collateral.
class VisitValidator {
  const VisitValidator._();

  static VisitValidationResult validateDraft(VisitDraft draft) {
    final errors = <String, String>{};
    final isRegular = draft.visitCategory == VisitCategory.reguler;
    final selectedIds = draft.effectiveCardIds;

    if (isRegular && draft.visitorName.trim().isEmpty) {
      errors['visitorName'] = 'Nama pengunjung wajib diisi';
    }
    if (draft.companyName.trim().isEmpty) {
      errors['companyName'] = isRegular
          ? 'Instansi / perusahaan wajib diisi'
          : 'Nama instansi / kesatuan wajib diisi';
    }

    final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    if (isRegular && digits.length < 8) {
      errors['phoneNumber'] = 'Nomor HP minimal 8 digit';
    } else if (!isRegular &&
        draft.phoneNumber.trim().isNotEmpty &&
        digits.length < 6) {
      errors['phoneNumber'] = 'Nomor kontak minimal 6 digit jika diisi';
    }

    if (draft.visitPurpose.trim().isEmpty) {
      errors['visitPurpose'] = draft.visitCategory == VisitCategory.darurat
          ? 'Keterangan kejadian / operasi wajib diisi'
          : 'Keperluan kunjungan wajib diisi';
    }

    if (draft.personCount < 1 || draft.personCount > 500) {
      errors['personCount'] = 'Jumlah orang harus antara 1 sampai 500';
    }

    if (draft.ktpGuaranteed &&
        draft.guaranteedIdType == IdentityType.lainnya &&
        draft.guaranteedIdTypeOther.trim().isEmpty) {
      errors['guaranteedIdTypeOther'] = 'Sebutkan jenis tanda pengenal lainnya';
    }

    if (isRegular) {
      if (draft.guaranteedIdType == IdentityType.lainnya &&
          draft.guaranteedIdTypeOther.trim().isEmpty) {
        errors['guaranteedIdTypeOther'] = 'Sebutkan jenis tanda pengenal lainnya';
      }
      if (!draft.ktpGuaranteed) {
        final label = draft.guaranteedIdType
            .displayLabel(draft.guaranteedIdTypeOther);
        errors['ktpGuaranteed'] =
            'Jaminan $label pengunjung harus diterima terlebih dahulu';
      }
      if (selectedIds.isEmpty) {
        errors['visitorCard'] =
            'Pilih atau scan nomor kartu VISITOR yang tersedia';
      }
    } else if (draft.requireVisitorCard && selectedIds.isEmpty) {
      errors['visitorCard'] =
          'Pilih minimal 1 kartu VISITOR atau matikan toggle kartu';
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
