/// Standard deterministic QR payload format for physical VISITOR cards.
/// Example payload: `VISITOR_CARD:VIS-04`
class QrPayload {
  const QrPayload._();

  static const String prefix = 'VISITOR_CARD:';
  static final RegExp _cardCodePattern = RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,29}$');

  /// Normalizes a card number such as `vis-4` or `VIS-04` -> `VIS-04`.
  static String normalizeCardNumber(String raw) {
    final trimmed = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '-');
    final visMatch = RegExp(r'^VIS-?(\d+)$').firstMatch(trimmed);
    if (visMatch != null) {
      final numPart = int.tryParse(visMatch.group(1)!);
      if (numPart != null && numPart > 0) {
        return 'VIS-${numPart.toString().padLeft(2, '0')}';
      }
    }
    return trimmed;
  }

  /// Generates the QR payload encoded on the physical VISITOR card.
  static String encode(String cardNumber) {
    final normalized = normalizeCardNumber(cardNumber);
    return '$prefix$normalized';
  }

  /// Parses raw QR scanner input or manual card code input.
  /// Returns normalized card number (e.g. `VIS-04`) or `null` if invalid.
  static String? parseCardNumber(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    var candidate = cleaned;
    if (candidate.toUpperCase().startsWith(prefix)) {
      candidate = candidate.substring(prefix.length);
    }

    final normalized = normalizeCardNumber(candidate);
    if (!_cardCodePattern.hasMatch(normalized)) {
      return null;
    }
    return normalized;
  }
}
