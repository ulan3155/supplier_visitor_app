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

  /// Natural comparator so `VIS-02` < `VIS-10` < `VIS-20` < `VIS-100`.
  static int compareCardNumbers(String a, String b) {
    final re = RegExp(r'^(.*?)(\d+)$');
    final ma = re.firstMatch(a.trim().toUpperCase());
    final mb = re.firstMatch(b.trim().toUpperCase());
    if (ma != null && mb != null) {
      final pa = ma.group(1)!;
      final pb = mb.group(1)!;
      final prefixCmp = pa.compareTo(pb);
      if (prefixCmp != 0) return prefixCmp;
      final na = int.tryParse(ma.group(2)!) ?? 0;
      final nb = int.tryParse(mb.group(2)!) ?? 0;
      if (na != nb) return na.compareTo(nb);
    }
    return a.compareTo(b);
  }
}

/// Parses a card template such as `VIS-00` and generates sequential card
/// numbers right after the highest existing card matching that prefix.
class VisitorCardTemplate {
  const VisitorCardTemplate({
    required this.prefix,
    required this.padWidth,
  });

  static const String defaultTemplate = 'VIS-00';

  final String prefix;
  final int padWidth;

  String get normalizedTemplate => '$prefix${'0' * padWidth}';

  String format(int number) =>
      '$prefix${number.toString().padLeft(padWidth, '0')}';

  factory VisitorCardTemplate.parse(String rawTemplate) {
    var cleaned = rawTemplate.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '-');
    if (cleaned.isEmpty) cleaned = defaultTemplate;

    final match = RegExp(r'^(.*?)(\d+)$').firstMatch(cleaned);
    if (match != null) {
      final prefix = match.group(1) ?? '';
      final digits = match.group(2) ?? '00';
      if (prefix.isNotEmpty) {
        return VisitorCardTemplate(
          prefix: prefix,
          padWidth: digits.length.clamp(2, 5),
        );
      }
    }

    final safePrefix = RegExp(r'[A-Z0-9_-]+$').hasMatch(cleaned)
        ? (cleaned.endsWith('-') || cleaned.endsWith('_')
            ? cleaned
            : '$cleaned-')
        : 'VIS-';
    return VisitorCardTemplate(prefix: safePrefix, padWidth: 2);
  }

  /// Generates [count] next card numbers after existing cards.
  List<String> nextCardNumbers({
    required Iterable<VisitorCard> existingCards,
    int count = 1,
  }) {
    final safeCount = count.clamp(1, 100);
    final existingIds = existingCards
        .map((c) => c.cardNumber.trim().toUpperCase())
        .toSet();

    var maxNumber = 0;
    final matcher = RegExp('^${RegExp.escape(prefix)}(\\d+)\$');
    for (final c in existingCards) {
      final code = c.cardNumber.trim().toUpperCase();
      final m = matcher.firstMatch(code);
      if (m != null) {
        final numVal = int.tryParse(m.group(1)!) ?? 0;
        if (numVal > maxNumber) maxNumber = numVal;
      }
    }

    final generated = <String>[];
    var candidateNum = maxNumber + 1;
    while (generated.length < safeCount) {
      final code = format(candidateNum);
      if (!existingIds.contains(code) && !generated.contains(code)) {
        generated.add(code);
      }
      candidateNum++;
    }
    return generated;
  }
}
