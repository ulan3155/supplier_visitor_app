import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/utils/date_formatters.dart';
import 'package:supplier_visitor_app/models/identity_type.dart';
import 'package:supplier_visitor_app/models/suspicious_report.dart';
import 'package:supplier_visitor_app/models/visit.dart';

void main() {
  group('VisitValidator (3-Mode Digital Visitor Check-In)', () {
    test('Mode 1 Reguler: enforces mandatory fields, Live Selfie, privacy consent, and exact card count', () {
      const incomplete = VisitDraft(
        visitCategory: VisitCategory.reguler,
        visitorName: '',
        companyName: '',
        phoneNumber: '081',
        hostTarget: '',
        visitPurpose: '',
        personCount: 2,
        idVerifiedVisually: false,
        privacyConsent: false,
        hasFacePhoto: false,
        visitorCardIds: ['VIS-01'], // mismatch with personCount == 2
        visitorCardNumbers: ['VIS-01'],
      );

      final result = VisitValidator.validateDraft(incomplete);
      expect(result.isValid, isFalse);
      expect(result.fieldErrors.keys, containsAll([
        'visitorName',
        'phoneNumber',
        'hostTarget',
        'visitPurpose',
        'idVerifiedVisually',
        'facePhoto',
        'visitorCard',
        'privacyConsent',
      ]));

      const valid = VisitDraft(
        visitCategory: VisitCategory.reguler,
        visitorName: 'Budi Santoso',
        companyName: 'PT Sinar',
        phoneNumber: '081234567890',
        hostTarget: 'HRD & GA',
        visitPurpose: 'Meeting',
        personCount: 2,
        guaranteedIdType: IdentityType.sim,
        idVerifiedVisually: true,
        privacyConsent: true,
        hasFacePhoto: true,
        visitorCardIds: ['VIS-01', 'VIS-02'],
        visitorCardNumbers: ['VIS-01', 'VIS-02'],
      );
      expect(VisitValidator.validateDraft(valid).isValid, isTrue);
    });

    test('Mode 2 Rombongan: supports optional companyName, exact cards, or Kartu Kolektif', () {
      const collectiveValid = VisitDraft(
        visitCategory: VisitCategory.instansi,
        visitorName: 'Ibu Sari',
        companyName: '', // optional for non-agency groups
        positionTitle: 'Kepala Seksi',
        phoneNumber: '081234567890',
        personCount: 12,
        hostTarget: 'Manajemen',
        visitPurpose: 'Kunjungan Kerja',
        guaranteedIdType: IdentityType.idCard,
        idVerifiedVisually: true,
        hasFacePhoto: true,
        isCollectiveCard: true,
      );
      expect(VisitValidator.validateDraft(collectiveValid).isValid, isTrue);

      const nonCollectiveMismatch = VisitDraft(
        visitCategory: VisitCategory.instansi,
        visitorName: 'Ibu Sari',
        companyName: 'Dinas Tenaga Kerja',
        phoneNumber: '081234567890',
        personCount: 3,
        hostTarget: 'Manajemen',
        visitPurpose: 'Audit',
        guaranteedIdType: IdentityType.idCard,
        idVerifiedVisually: true,
        hasFacePhoto: true,
        isCollectiveCard: false,
        visitorCardIds: ['VIS-01'],
        visitorCardNumbers: ['VIS-01'],
      );
      expect(
        VisitValidator.validateDraft(nonCollectiveMismatch)
            .fieldErrors
            .containsKey('visitorCard'),
        isTrue,
      );
    });

    test('Mode 3 Darurat: fast-track requires kategori, instansi, area, pengawal and supports Bypass', () {
      const bypassEmergency = VisitDraft(
        visitCategory: VisitCategory.darurat,
        emergencyCategory: 'Damkar',
        companyName: 'Damkar Sektor 2',
        visitorName: '',
        phoneNumber: '',
        personCount: 6,
        hostTarget: 'Gedung B Lt. 3',
        visitPurpose: 'Darurat: Damkar',
        escortName: 'Satpam Agus',
        bypassCard: true,
      );
      expect(VisitValidator.validateDraft(bypassEmergency).isValid, isTrue);

      const missingRequired = VisitDraft(
        visitCategory: VisitCategory.darurat,
        emergencyCategory: '',
        companyName: '',
        visitorName: '',
        phoneNumber: '',
        hostTarget: '',
        visitPurpose: '',
        escortName: '',
        bypassCard: false,
      );
      final invalidRes = VisitValidator.validateDraft(missingRequired);
      expect(invalidRes.isValid, isFalse);
      expect(invalidRes.fieldErrors.keys, containsAll([
        'emergencyCategory',
        'companyName',
        'hostTarget',
        'escortName',
        'visitorCard',
      ]));
    });
  });

  group('Overstay detection', () {
    test('marks active visit as overstay past threshold hours or calendar day', () {
      final now = DateTime(2026, 12, 13, 15, 0);
      expect(
        DateFormatters.isOverstay(
          checkInAt: DateTime(2026, 12, 13, 10, 0),
          isActive: true,
          overstayHours: 4,
          now: now,
        ),
        isTrue,
      );
      expect(
        DateFormatters.isOverstay(
          checkInAt: DateTime(2026, 12, 13, 13, 0),
          isActive: true,
          overstayHours: 4,
          now: now,
        ),
        isFalse,
      );
      expect(
        DateFormatters.isOverstay(
          checkInAt: DateTime(2026, 12, 12, 23, 30),
          isActive: true,
          overstayHours: 4,
          now: DateTime(2026, 12, 13, 0, 15),
        ),
        isTrue,
      );
      expect(
        DateFormatters.isOverstay(
          checkInAt: DateTime(2026, 12, 12, 8, 0),
          isActive: false,
          overstayHours: 4,
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('SuspiciousReport', () {
    test('builds complete auto-copied summary text for Tinjau Tamu', () {
      final summary = SuspiciousReport.buildCopiedSummary(
        categoryLabel: 'Perorangan',
        visitorName: 'Budi Santoso',
        companyName: 'PT X',
        phoneNumber: '08123456789',
        personCount: 1,
        vehicleType: 'Motor',
        vehiclePlate: 'b 1234 xyz',
        hostTarget: 'HRD',
        visitPurpose: 'Interview',
        idLabel: 'KTP',
        suspicionReason: 'Foto tidak cocok dengan KTP',
        officerName: 'Petugas Andi',
      );
      expect(summary, contains('[LAPORAN CURIGA / TINJAU TAMU - POSGATE]'));
      expect(summary, contains('Budi Santoso'));
      expect(summary, contains('Motor · B 1234 XYZ'));
      expect(summary, contains('Foto tidak cocok dengan KTP'));
      expect(summary, contains('Petugas Andi'));
    });
  });
}
