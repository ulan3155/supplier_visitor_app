import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/utils/date_formatters.dart';
import 'package:supplier_visitor_app/models/visit.dart';

void main() {
  group('VisitValidator (ASI Data lengkap? branch)', () {
    test('fails with Data belum lengkap when required ASI fields are missing', () {
      const incomplete = VisitDraft(
        supplierName: '',
        companyName: '',
        phoneNumber: '081',
        itemName: '',
        ktpGuaranteed: false,
        visitorCardId: '',
        visitorCardNumber: '',
      );

      final result = VisitValidator.validateDraft(incomplete);
      expect(result.isValid, isFalse);
      expect(result.summaryMessage, contains('Data belum lengkap'));
      expect(result.fieldErrors.keys, containsAll([
        'supplierName',
        'companyName',
        'phoneNumber',
        'itemName',
        'ktpGuaranteed',
        'visitorCard',
      ]));
    });

    test('passes when all mandatory ASI fields are present', () {
      const valid = VisitDraft(
        supplierName: 'Budi Santoso',
        companyName: 'PT Sinar Logistik',
        phoneNumber: '081234567890',
        itemName: 'Pelat Baja 3mm',
        ktpGuaranteed: true,
        visitorCardId: 'VIS-04',
        visitorCardNumber: 'VIS-04',
        vehiclePlate: 'B 9241 TXU',
        itemQuantity: 20,
        itemUnit: 'Lembar',
      );

      final result = VisitValidator.validateDraft(valid);
      expect(result.isValid, isTrue);
      expect(result.fieldErrors, isEmpty);
    });
  });

  group('Overstay detection', () {
    test('marks active visit as overstay past threshold hours', () {
      final now = DateTime(2026, 12, 13, 15, 0);
      final fiveHoursAgo = DateTime(2026, 12, 13, 10, 0);
      final twoHoursAgo = DateTime(2026, 12, 13, 13, 0);

      expect(
        DateFormatters.isOverstay(
          checkInAt: fiveHoursAgo,
          isActive: true,
          overstayHours: 4,
          now: now,
        ),
        isTrue,
      );
      expect(
        DateFormatters.isOverstay(
          checkInAt: twoHoursAgo,
          isActive: true,
          overstayHours: 4,
          now: now,
        ),
        isFalse,
      );
    });

    test('marks active visit crossing calendar day as overstay', () {
      final yesterdayNight = DateTime(2026, 12, 12, 23, 30);
      final todayMorning = DateTime(2026, 12, 13, 0, 15);

      expect(
        DateFormatters.isOverstay(
          checkInAt: yesterdayNight,
          isActive: true,
          overstayHours: 4,
          now: todayMorning,
        ),
        isTrue,
      );
    });

    test('completed visits are never marked overstay', () {
      final yesterday = DateTime(2026, 12, 12, 8, 0);
      final now = DateTime(2026, 12, 13, 18, 0);
      expect(
        DateFormatters.isOverstay(
          checkInAt: yesterday,
          isActive: false,
          overstayHours: 4,
          now: now,
        ),
        isFalse,
      );
    });
  });
}
