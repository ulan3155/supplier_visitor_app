import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/utils/qr_payload.dart';

void main() {
  group('QrPayload', () {
    test('encodes and normalizes VIS card codes cleanly', () {
      expect(QrPayload.normalizeCardNumber('vis-4'), 'VIS-04');
      expect(QrPayload.normalizeCardNumber('VIS4'), 'VIS-04');
      expect(QrPayload.normalizeCardNumber('VIS-12'), 'VIS-12');
      expect(QrPayload.encode('vis-7'), 'VISITOR_CARD:VIS-07');
    });

    test('parses both full QR payloads and short manual codes', () {
      expect(QrPayload.parseCardNumber('VISITOR_CARD:VIS-04'), 'VIS-04');
      expect(QrPayload.parseCardNumber('visitor_card:vis-9'), 'VIS-09');
      expect(QrPayload.parseCardNumber('VIS-15'), 'VIS-15');
      expect(QrPayload.parseCardNumber('CARD_A1'), 'CARD_A1');
    });

    test('rejects empty or invalid payloads', () {
      expect(QrPayload.parseCardNumber(''), isNull);
      expect(QrPayload.parseCardNumber('   '), isNull);
      expect(QrPayload.parseCardNumber('VISITOR_CARD:'), isNull);
      expect(QrPayload.parseCardNumber('invalid!!code'), isNull);
    });
  });
}
