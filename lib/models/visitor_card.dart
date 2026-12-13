import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/qr_payload.dart';

enum VisitorCardStatus {
  tersedia,
  dipinjam,
  nonaktif;

  String get value => name;

  String get label => switch (this) {
        VisitorCardStatus.tersedia => 'Tersedia',
        VisitorCardStatus.dipinjam => 'Dipinjam',
        VisitorCardStatus.nonaktif => 'Nonaktif',
      };

  static VisitorCardStatus fromString(String? raw) {
    return switch (raw) {
      'dipinjam' => VisitorCardStatus.dipinjam,
      'nonaktif' => VisitorCardStatus.nonaktif,
      _ => VisitorCardStatus.tersedia,
    };
  }
}

class VisitorCard {
  const VisitorCard({
    required this.id,
    required this.cardNumber,
    required this.qrCode,
    required this.status,
    required this.updatedAt,
    this.activeVisitId,
  });

  final String id;
  final String cardNumber;
  final String qrCode;
  final VisitorCardStatus status;
  final String? activeVisitId;
  final DateTime updatedAt;

  bool get isAvailable => status == VisitorCardStatus.tersedia;
  bool get isBorrowed => status == VisitorCardStatus.dipinjam;

  factory VisitorCard.create(String rawNumber) {
    final normalized = QrPayload.normalizeCardNumber(rawNumber);
    return VisitorCard(
      id: normalized,
      cardNumber: normalized,
      qrCode: QrPayload.encode(normalized),
      status: VisitorCardStatus.tersedia,
      activeVisitId: null,
      updatedAt: DateTime.now(),
    );
  }

  factory VisitorCard.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final number = (data['cardNumber'] as String?) ?? doc.id;
    return VisitorCard(
      id: doc.id,
      cardNumber: number,
      qrCode: (data['qrCode'] as String?) ?? QrPayload.encode(number),
      status: VisitorCardStatus.fromString(data['status'] as String?),
      activeVisitId: data['activeVisitId'] as String?,
      updatedAt: _parseDate(data['updatedAt']),
    );
  }

  factory VisitorCard.fromSupabase(Map<String, dynamic> row) {
    final number = (row['card_number'] as String?) ?? (row['id'] as String);
    return VisitorCard(
      id: row['id'] as String,
      cardNumber: number,
      qrCode: (row['qr_code'] as String?) ?? QrPayload.encode(number),
      status: VisitorCardStatus.fromString(row['status'] as String?),
      activeVisitId: row['active_visit_id']?.toString(),
      updatedAt: _parseDate(row['updated_at']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'cardNumber': cardNumber,
      'qrCode': qrCode,
      'status': status.value,
      'activeVisitId': activeVisitId,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Map<String, dynamic> toSupabase() {
    return {
      'id': id,
      'card_number': cardNumber,
      'qr_code': qrCode,
      'status': status.value,
      'active_visit_id': activeVisitId,
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }
}
