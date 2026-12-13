import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/date_formatters.dart';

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
    required this.supplierName,
    required this.companyName,
    required this.phoneNumber,
    required this.itemName,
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
    this.checkOutAt,
    this.checkOutOfficerId,
    this.checkOutOfficerName,
    this.vehiclePlate = '',
    this.deliveryOrderNumber = '',
    this.itemQuantity,
    this.itemUnit = '',
    this.notes = '',
    this.ktpPhotoPath,
    this.itemPhotoPath,
    this.deliveryOrderPhotoPath,
    this.vehiclePhotoPath,
  });

  final String id;
  final String supplierName;
  final String companyName;
  final String phoneNumber;
  final String itemName;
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
  final String deliveryOrderNumber;
  final double? itemQuantity;
  final String itemUnit;
  final String notes;
  final String? ktpPhotoPath;
  final String? itemPhotoPath;
  final String? deliveryOrderPhotoPath;
  final String? vehiclePhotoPath;
  final bool ktpReturned;
  final bool cardReturned;
  final DateTime updatedAt;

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

  String get quantitySummary {
    if (itemQuantity == null) return '-';
    final q = itemQuantity! % 1 == 0
        ? itemQuantity!.toInt().toString()
        : itemQuantity!.toStringAsFixed(1);
    return itemUnit.trim().isEmpty ? q : '$q ${itemUnit.trim()}';
  }

  int get evidenceCount => [
        ktpPhotoPath,
        itemPhotoPath,
        deliveryOrderPhotoPath,
        vehiclePhotoPath,
      ].where((e) => e != null && e.trim().isNotEmpty).length;

  factory Visit.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Visit(
      id: doc.id,
      supplierName: (data['supplierName'] as String?) ?? '',
      companyName: (data['companyName'] as String?) ?? '',
      phoneNumber: (data['phoneNumber'] as String?) ?? '',
      itemName: (data['itemName'] as String?) ?? '',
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
      deliveryOrderNumber: (data['deliveryOrderNumber'] as String?) ?? '',
      itemQuantity: (data['itemQuantity'] as num?)?.toDouble(),
      itemUnit: (data['itemUnit'] as String?) ?? '',
      notes: (data['notes'] as String?) ?? '',
      ktpPhotoPath: data['ktpPhotoPath'] as String?,
      itemPhotoPath: data['itemPhotoPath'] as String?,
      deliveryOrderPhotoPath: data['deliveryOrderPhotoPath'] as String?,
      vehiclePhotoPath: data['vehiclePhotoPath'] as String?,
      ktpReturned: (data['ktpReturned'] as bool?) ?? false,
      cardReturned: (data['cardReturned'] as bool?) ?? false,
      updatedAt: _parseDate(data['updatedAt']) ?? DateTime.now(),
    );
  }

  factory Visit.fromSupabase(Map<String, dynamic> row) {
    return Visit(
      id: row['id'].toString(),
      supplierName: (row['supplier_name'] as String?) ?? '',
      companyName: (row['company_name'] as String?) ?? '',
      phoneNumber: (row['phone_number'] as String?) ?? '',
      itemName: (row['item_name'] as String?) ?? '',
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
      deliveryOrderNumber: (row['delivery_order_number'] as String?) ?? '',
      itemQuantity: (row['item_quantity'] as num?)?.toDouble(),
      itemUnit: (row['item_unit'] as String?) ?? '',
      notes: (row['notes'] as String?) ?? '',
      ktpPhotoPath: row['ktp_photo_path'] as String?,
      itemPhotoPath: row['item_photo_path'] as String?,
      deliveryOrderPhotoPath: row['delivery_order_photo_path'] as String?,
      vehiclePhotoPath: row['vehicle_photo_path'] as String?,
      ktpReturned: (row['ktp_returned'] as bool?) ?? false,
      cardReturned: (row['card_returned'] as bool?) ?? false,
      updatedAt: _parseDate(row['updated_at']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'supplierName': supplierName,
      'companyName': companyName,
      'phoneNumber': phoneNumber,
      'itemName': itemName,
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
      'deliveryOrderNumber': deliveryOrderNumber,
      'itemQuantity': itemQuantity,
      'itemUnit': itemUnit,
      'notes': notes,
      'ktpPhotoPath': ktpPhotoPath,
      'itemPhotoPath': itemPhotoPath,
      'deliveryOrderPhotoPath': deliveryOrderPhotoPath,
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
    required this.supplierName,
    required this.companyName,
    required this.phoneNumber,
    required this.itemName,
    required this.ktpGuaranteed,
    required this.visitorCardId,
    required this.visitorCardNumber,
    this.vehiclePlate = '',
    this.deliveryOrderNumber = '',
    this.itemQuantity,
    this.itemUnit = '',
    this.notes = '',
    this.ktpPhotoPath,
    this.itemPhotoPath,
    this.deliveryOrderPhotoPath,
    this.vehiclePhotoPath,
  });

  final String supplierName;
  final String companyName;
  final String phoneNumber;
  final String itemName;
  final bool ktpGuaranteed;
  final String visitorCardId;
  final String visitorCardNumber;
  final String vehiclePlate;
  final String deliveryOrderNumber;
  final double? itemQuantity;
  final String itemUnit;
  final String notes;
  final String? ktpPhotoPath;
  final String? itemPhotoPath;
  final String? deliveryOrderPhotoPath;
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

    if (draft.supplierName.trim().isEmpty) {
      errors['supplierName'] = 'Nama supplier wajib diisi';
    }
    if (draft.companyName.trim().isEmpty) {
      errors['companyName'] = 'Nama PT / perusahaan wajib diisi';
    }
    final digits = draft.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.length < 8) {
      errors['phoneNumber'] = 'Nomor HP minimal 8 digit';
    }
    if (draft.itemName.trim().isEmpty) {
      errors['itemName'] = 'Nama atau jenis barang wajib diisi';
    }
    if (!draft.ktpGuaranteed) {
      errors['ktpGuaranteed'] = 'Jaminan KTP supplier harus diterima terlebih dahulu';
    }
    if (draft.visitorCardId.trim().isEmpty ||
        draft.visitorCardNumber.trim().isEmpty) {
      errors['visitorCard'] = 'Pilih atau scan nomor kartu VISITOR yang tersedia';
    }
    if (draft.itemQuantity != null && draft.itemQuantity! < 0) {
      errors['itemQuantity'] = 'Jumlah barang tidak boleh negatif';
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
