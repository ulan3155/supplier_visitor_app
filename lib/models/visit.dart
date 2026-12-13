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
    return Visit(
      id: doc.id,
      visitorName: (data['visitorName'] as String?) ?? '',
      companyName: (data['companyName'] as String?) ?? '',
      phoneNumber: (data['phoneNumber'] as String?) ?? '',
      visitPurpose: (data['visitPurpose'] as String?) ?? '',
      hostTarget: (data['hostTarget'] as String?) ?? '',
      guaranteedIdType:
          IdentityType.fromString(data['guaranteedIdType'] as String?),
      guaranteedIdTypeOther: (data['guaranteedIdTypeOther'] as String?) ?? '',
      ktpGuaranteed: (data['ktpGuaranteed'] as bool?) ?? true,
      visitorCardId: (data['visitorCardId'] as String?) ?? '',
      visitorCardNumber: (data['visitorCardNumber'] as String?) ?? '',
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
    return Visit(
      id: row['id'].toString(),
      visitorName: (row['visitor_name'] as String?) ?? '',
      companyName: (row['company_name'] as String?) ?? '',
      phoneNumber: (row['phone_number'] as String?) ?? '',
      visitPurpose: (row['visit_purpose'] as String?) ?? '',
      hostTarget: (row['host_target'] as String?) ?? '',
      guaranteedIdType:
          IdentityType.fromString(row['guaranteed_id_type'] as String?),
      guaranteedIdTypeOther:
          (row['guaranteed_id_type_other'] as String?) ?? '',
      ktpGuaranteed: (row['ktp_guaranteed'] as bool?) ?? true,
      visitorCardId: (row['visitor_card_id'] as String?) ?? '',
      visitorCardNumber: (row['visitor_card_number'] as String?) ?? '',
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
    return {
      'visitorName': visitorName,
      'companyName': companyName,
      'phoneNumber': phoneNumber,
      'visitPurpose': visitPurpose,
      'hostTarget': hostTarget,
      'guaranteedIdType': guaranteedIdType.value,
      'guaranteedIdTypeOther': guaranteedIdTypeOther,
      'ktpGuaranteed': ktpGuaranteed,
      'visitorCardId': visitorCardId,
      'visitorCardNumber': visitorCardNumber,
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
    this.guaranteedIdType = IdentityType.ktp,
    this.guaranteedIdTypeOther = '',
    this.hostTarget = '',
    this.vehiclePlate = '',
    this.notes = '',
    this.ktpPhotoPath,
    this.vehiclePhotoPath,
  });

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
  final String vehiclePlate;
  final String notes;
  final String? ktpPhotoPath;
  final String? vehiclePhotoPath;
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

/// Implements the ASI flowchart decision node `Data lengkap?`.
class VisitValidator {
  const VisitValidator._();

  static VisitValidationResult validateDraft(VisitDraft draft) {
    final errors = <String, String>{};

    if (draft.visitorName.trim().isEmpty) {
      errors['visitorName'] = 'Nama pengunjung wajib diisi';
    }
    if (draft.companyName.trim().isEmpty) {
      errors['companyName'] = 'Instansi / perusahaan wajib diisi';
    }
    final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.length < 8) {
      errors['phoneNumber'] = 'Nomor HP minimal 8 digit';
    }
    if (draft.visitPurpose.trim().isEmpty) {
      errors['visitPurpose'] = 'Keperluan kunjungan wajib diisi';
    }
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
    if (draft.visitorCardId.trim().isEmpty ||
        draft.visitorCardNumber.trim().isEmpty) {
      errors['visitorCard'] = 'Pilih atau scan nomor kartu VISITOR yang tersedia';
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
