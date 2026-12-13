import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/utils/date_formatters.dart';
import 'package:supplier_visitor_app/models/identity_type.dart';
import 'package:supplier_visitor_app/models/visit.dart';

void main() {
  group('VisitValidator (Data lengkap? branch)', () {
    test('fails with Data belum lengkap when required visitor fields are missing', () {
      const incomplete = VisitDraft(
        visitorName: '',
        companyName: '',
        phoneNumber: '081',
        visitPurpose: '',
        ktpGuaranteed: false,
        visitorCardId: '',
        visitorCardNumber: '',
      );

      final result = VisitValidator.validateDraft(incomplete);
      expect(result.isValid, isFalse);
      expect(result.summaryMessage, contains('Data belum lengkap'));
      expect(result.fieldErrors.keys, containsAll([
        'visitorName',
        'companyName',
        'phoneNumber',
        'visitPurpose',
        'ktpGuaranteed',
        'visitorCard',
      ]));
    });

    test('passes when all mandatory visitor fields are present', () {
      const valid = VisitDraft(
        visitorName: 'Budi Santoso',
        companyName: 'PT Sinar Mandiri',
        phoneNumber: '081234567890',
        visitPurpose: 'Tamu / Meeting',
        hostTarget: 'Bpk. Andi (HRD)',
        ktpGuaranteed: true,
        visitorCardId: 'VIS-04',
        visitorCardNumber: 'VIS-04',
        vehiclePlate: 'B 9241 TXU',
      );

      final result = VisitValidator.validateDraft(valid);
      expect(result.isValid, isTrue);
      expect(result.fieldErrors, isEmpty);
    });

    test('supports SIM, Paspor, and requires label for Tanda Pengenal Lainnya', () {
      const simVisit = VisitDraft(
        visitorName: 'Rina',
        companyName: 'PT Maju',
        phoneNumber: '081234567890',
        visitPurpose: 'Meeting',
        guaranteedIdType: IdentityType.sim,
        ktpGuaranteed: true,
        visitorCardId: 'VIS-02',
        visitorCardNumber: 'VIS-02',
      );
      expect(VisitValidator.validateDraft(simVisit).isValid, isTrue);

      const otherMissingLabel = VisitDraft(
        visitorName: 'Rina',
        companyName: 'PT Maju',
        phoneNumber: '081234567890',
        visitPurpose: 'Meeting',
        guaranteedIdType: IdentityType.lainnya,
        guaranteedIdTypeOther: '',
        ktpGuaranteed: true,
        visitorCardId: 'VIS-02',
        visitorCardNumber: 'VIS-02',
      );
      final missingRes = VisitValidator.validateDraft(otherMissingLabel);
      expect(missingRes.isValid, isFalse);
      expect(missingRes.fieldErrors.containsKey('guaranteedIdTypeOther'), isTrue);

      expect(IdentityType.paspor.displayLabel(), 'Paspor');
      expect(IdentityType.lainnya.displayLabel('KTA TNI'), 'KTA TNI');
    });

    test('allows instansi and darurat visits without ID collateral or VISITOR card', () {
      const policeEmergency = VisitDraft(
        visitCategory: VisitCategory.darurat,
        personCount: 5,
        officialLetterNumber: 'SPRIN/12/XII/2026',
        visitorName: '',
        companyName: 'Polres Metro',
        phoneNumber: '',
        visitPurpose: 'Operasi / Pemeriksaan Surat Perintah',
        ktpGuaranteed: false,
        visitorCardId: '',
        visitorCardNumber: '',
      );
      expect(VisitValidator.validateDraft(policeEmergency).isValid, isTrue);

      const localOfficial = VisitDraft(
        visitCategory: VisitCategory.instansi,
        personCount: 2,
        visitorName: 'Bpk. RT 04',
        companyName: 'Kelurahan Sukamaju',
        phoneNumber: '',
        visitPurpose: 'Koordinasi keamanan lingkungan',
        ktpGuaranteed: false,
        visitorCardId: '',
        visitorCardNumber: '',
      );
      expect(VisitValidator.validateDraft(localOfficial).isValid, isTrue);

      const missingCompany = VisitDraft(
        visitCategory: VisitCategory.darurat,
        visitorName: '',
        companyName: '',
        phoneNumber: '',
        visitPurpose: '',
        ktpGuaranteed: false,
        visitorCardId: '',
        visitorCardNumber: '',
      );
      final invalidRes = VisitValidator.validateDraft(missingCompany);
      expect(invalidRes.isValid, isFalse);
      expect(invalidRes.fieldErrors.keys, containsAll(['companyName', 'visitPurpose']));
    });

    test('validates Instansi VISITOR card toggle and multi-card assignment', () {
      const toggleOnNoCard = VisitDraft(
        visitCategory: VisitCategory.instansi,
        personCount: 3,
        visitorName: 'Tim Kelurahan',
        companyName: 'Kelurahan Sukamaju',
        phoneNumber: '',
        visitPurpose: 'Koordinasi',
        ktpGuaranteed: false,
        visitorCardId: '',
        visitorCardNumber: '',
        requireVisitorCard: true,
      );
      expect(
        VisitValidator.validateDraft(toggleOnNoCard)
            .fieldErrors
            .containsKey('visitorCard'),
        isTrue,
      );

      const toggleOnMultiCards = VisitDraft(
        visitCategory: VisitCategory.instansi,
        personCount: 3,
        visitorName: 'Tim Kelurahan',
        companyName: 'Kelurahan Sukamaju',
        phoneNumber: '',
        visitPurpose: 'Koordinasi',
        ktpGuaranteed: false,
        visitorCardId: 'VIS-01',
        visitorCardNumber: 'VIS-01',
        visitorCardIds: ['VIS-01', 'VIS-02', 'VIS-03'],
        visitorCardNumbers: ['VIS-01', 'VIS-02', 'VIS-03'],
        requireVisitorCard: true,
      );
      expect(VisitValidator.validateDraft(toggleOnMultiCards).isValid, isTrue);

      final visit = Visit(
        id: 'v1',
        visitCategory: VisitCategory.instansi,
        personCount: 3,
        visitorName: 'Tim Kelurahan',
        companyName: 'Kelurahan Sukamaju',
        phoneNumber: '',
        visitPurpose: 'Koordinasi',
        ktpGuaranteed: false,
        visitorCardId: 'VIS-01',
        visitorCardNumber: 'VIS-01',
        visitorCardIds: const ['VIS-01', 'VIS-02', 'VIS-03'],
        visitorCardNumbers: const ['VIS-01', 'VIS-02', 'VIS-03'],
        checkInAt: DateTime(2026, 12, 13, 9, 0),
        status: VisitStatus.dipinjam,
        checkInOfficerId: 'u1',
        checkInOfficerName: 'Satpam',
        ktpReturned: false,
        cardReturned: false,
        updatedAt: DateTime(2026, 12, 13, 9, 0),
      );
      expect(visit.displayCardTag, 'VIS-01 +2');
      expect(visit.allCardsSummary, 'VIS-01, VIS-02, VIS-03');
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
