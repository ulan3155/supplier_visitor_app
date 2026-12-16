import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/utils/date_formatters.dart';
import 'package:supplier_visitor_app/models/identity_type.dart';
import 'package:supplier_visitor_app/models/suspicious_report.dart';
import 'package:supplier_visitor_app/models/visit.dart';

void main() {
  group('VisitValidator (3-Mode Dynamic Visitor Check-In)', () {
    test('Mode 1 Reguler: enforces Nama, No. HP, Nopol, Tujuan, Keperluan, Identitas, Foto Wajah, and Kartu Visitor', () {
      const incomplete = VisitDraft(
        visitCategory: VisitCategory.reguler,
        visitorName: '',
        companyName: '',
        phoneNumber: '081',
        vehiclePlate: '',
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
        'vehiclePlate',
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
        vehiclePlate: 'B 1234 XYZ',
        hostTarget: 'HRD & GA',
        visitPurpose: 'Meeting',
        personCount: 3,
        guaranteedIdType: IdentityType.sim,
        idVerifiedVisually: true,
        privacyConsent: true,
        hasFacePhoto: true,
        visitorCardIds: ['VIS-01', 'VIS-02', 'VIS-03'],
        visitorCardNumbers: ['VIS-01', 'VIS-02', 'VIS-03'],
      );
      expect(VisitValidator.validateDraft(valid).isValid, isTrue);

      const exceedsRegulerMax = VisitDraft(
        visitCategory: VisitCategory.reguler,
        visitorName: 'Budi Santoso',
        companyName: 'PT Sinar',
        phoneNumber: '081234567890',
        vehiclePlate: 'B 1234 XYZ',
        hostTarget: 'HRD & GA',
        visitPurpose: 'Meeting',
        personCount: 4,
        guaranteedIdType: IdentityType.sim,
        idVerifiedVisually: true,
        privacyConsent: true,
        hasFacePhoto: true,
        visitorCardIds: ['VIS-01', 'VIS-02', 'VIS-03', 'VIS-04'],
        visitorCardNumbers: ['VIS-01', 'VIS-02', 'VIS-03', 'VIS-04'],
      );
      final maxRes = VisitValidator.validateDraft(exceedsRegulerMax);
      expect(maxRes.isValid, isFalse);
      expect(maxRes.fieldErrors.containsKey('personCount'), isTrue);
    });

    test('Mode 2 Instansi: requires Instansi, Surat Tugas (no/foto), Nopol, LO, Identitas, and Kartu Khusus (foto wajah optional)', () {
      const missingInstansiFields = VisitDraft(
        visitCategory: VisitCategory.instansi,
        visitorName: '',
        companyName: '',
        phoneNumber: '081',
        vehiclePlate: '',
        hostTarget: '',
        visitPurpose: '',
        escortName: '',
        personCount: 5,
        idVerifiedVisually: false,
        hasFacePhoto: false,
        isCollectiveCard: true,
      );
      final invalid = VisitValidator.validateDraft(missingInstansiFields);
      expect(invalid.isValid, isFalse);
      expect(invalid.fieldErrors.keys, containsAll([
        'companyName',
        'visitorName',
        'phoneNumber',
        'vehiclePlate',
        'hostTarget',
        'visitPurpose',
        'escortName',
        'assignmentLetter',
        'idVerifiedVisually',
        'visitorCard',
      ]));
      expect(invalid.fieldErrors.containsKey('facePhoto'), isFalse);

      const collectiveWithNumberValid = VisitDraft(
        visitCategory: VisitCategory.instansi,
        visitorName: 'Ibu Sari',
        companyName: 'Dinas Tenaga Kerja',
        positionTitle: 'Kepala Seksi',
        phoneNumber: '081234567890',
        vehiclePlate: 'B 1029 PQA',
        personCount: 12,
        hostTarget: 'Manajemen',
        visitPurpose: 'Kunjungan Kerja',
        escortName: 'Bpk. Hendra (LO)',
        assignmentLetterNumber: 'ST/042/DISNAKER/2026',
        guaranteedIdType: IdentityType.ktp,
        idVerifiedVisually: true,
        hasFacePhoto: false, // recommended, not blocking
        isCollectiveCard: true,
        visitorCardIds: ['VIS-01'],
        visitorCardNumbers: ['VIS-01'],
      );
      expect(
        VisitValidator.validateDraft(collectiveWithNumberValid).isValid,
        isTrue,
      );

      const nonCollectiveMismatch = VisitDraft(
        visitCategory: VisitCategory.instansi,
        visitorName: 'Ibu Sari',
        companyName: 'Dinas Tenaga Kerja',
        phoneNumber: '081234567890',
        vehiclePlate: 'B 1029 PQA',
        personCount: 3,
        hostTarget: 'Manajemen',
        visitPurpose: 'Audit',
        escortName: 'Bpk. Hendra',
        hasAssignmentLetterPhoto: true,
        guaranteedIdType: IdentityType.idCard,
        idVerifiedVisually: true,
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

    test('Mode 3 Darurat: fast-track requires only Nama Petugas/Unit, Asal Unit, and Alasan/Lokasi with automatic DARURAT bypass', () {
      const fastEmergency = VisitDraft(
        visitCategory: VisitCategory.darurat,
        visitorName: 'Regu Damkar 02',
        companyName: 'Damkar Sektor 2',
        phoneNumber: '',
        personCount: 6,
        hostTarget: 'Kebakaran panel — Gedung B Lt. 3',
        visitPurpose: 'Kebakaran panel — Gedung B Lt. 3',
        escortName: '',
        bypassCard: true,
        visitorCardNumber: 'DARURAT',
      );
      expect(VisitValidator.validateDraft(fastEmergency).isValid, isTrue);

      const missingRequired = VisitDraft(
        visitCategory: VisitCategory.darurat,
        visitorName: '',
        companyName: '',
        phoneNumber: '',
        hostTarget: '',
        visitPurpose: '',
        bypassCard: true,
      );
      final invalidRes = VisitValidator.validateDraft(missingRequired);
      expect(invalidRes.isValid, isFalse);
      expect(invalidRes.fieldErrors.keys, containsAll([
        'visitorName',
        'companyName',
        'hostTarget',
      ]));
      expect(invalidRes.fieldErrors.containsKey('escortName'), isFalse);
      expect(invalidRes.fieldErrors.containsKey('visitorCard'), isFalse);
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
      expect(
        summary,
        contains('[LAPORAN CURIGA / TINJAU TAMU - VISITOR MANAGEMENT APP]'),
      );
      expect(summary, contains('Budi Santoso'));
      expect(summary, contains('Motor · B 1234 XYZ'));
      expect(summary, contains('Foto tidak cocok dengan KTP'));
      expect(summary, contains('Petugas Andi'));
    });
  });
}
