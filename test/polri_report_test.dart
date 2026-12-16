import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/di/app_services.dart';
import 'package:supplier_visitor_app/core/theme/app_theme.dart';
import 'package:supplier_visitor_app/core/theme/theme_controller.dart';
import 'package:supplier_visitor_app/models/app_user.dart';
import 'package:supplier_visitor_app/models/identity_type.dart';
import 'package:supplier_visitor_app/models/pos_settings.dart';
import 'package:supplier_visitor_app/models/suspicious_report.dart';
import 'package:supplier_visitor_app/repositories/auth_repository.dart';
import 'package:supplier_visitor_app/repositories/image_storage_repository.dart';
import 'package:supplier_visitor_app/repositories/suspicious_report_repository.dart';
import 'package:supplier_visitor_app/repositories/visit_repository.dart';
import 'package:supplier_visitor_app/repositories/visitor_card_repository.dart';
import 'package:supplier_visitor_app/repositories/visitor_repository.dart';
import 'package:supplier_visitor_app/services/pdf_report_service.dart';
import 'package:supplier_visitor_app/widgets/polri_report_dialog.dart';

class _StubAuthRepo implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubCardRepo implements VisitorCardRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubVisitRepo implements VisitRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubVisitorRepo implements VisitorRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubSuspiciousRepo implements SuspiciousReportRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubImageRepo implements ImageStorageRepository {
  @override
  bool get isCloudStorageConfigured => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final sampleReport = SuspiciousReport(
    id: '1797409988776',
    visitCategory: 'reguler',
    visitorName: 'Rudi Hartono',
    companyName: 'CV Sumber Jaya',
    phoneNumber: '081299887766',
    personCount: 1,
    vehicleType: 'Motor',
    vehiclePlate: 'B 4412 KLM',
    hostTarget: 'Direksi / Manajemen',
    visitPurpose: 'Mengambil barang tanpa surat jalan',
    idType: IdentityType.ktp,
    idTypeOther: '',
    suspicionReason: 'Foto wajah tidak cocok dengan KTP',
    copiedSummary: 'summary',
    facePhotoPath: 'curiga/1797409988776/foto_wajah.jpg',
    idCardPhotoPath: 'curiga/1797409988776/foto_identitas.jpg',
    status: SuspiciousReportStatus.terbuka,
    reportedByUid: 'satpam-1',
    reportedByName: 'Satpam Pos',
    reviewedByUid: null,
    reviewedByName: null,
    reviewNotes: '',
    createdAt: DateTime(2026, 12, 16, 14, 30),
    updatedAt: DateTime(2026, 12, 16, 14, 30),
  );

  const sampleSettings = PosSettings(
    overstayHours: 4,
    companyDisplayName: 'PT Nusantara Manufaktur',
    siteLocation: 'Pos Security Gerbang Utama',
  );

  group('POLRI Suspicious Report Format & PDF', () {
    test('generates official reference number, text report, and WhatsApp/Email URLs', () {
      expect(sampleReport.polriReferenceNumber, 'LP-SEC/20261216/988776');

      final text = sampleReport.buildPolriTextReport(
        settings: sampleSettings,
        targetPolriUnit: 'Polsek Cikarang Utara',
        reporterPhone: '081122334455',
      );
      expect(text, contains('LAPORAN KEJADIAN ORANG MENCURIGAKAN'));
      expect(text, contains('LP-SEC/20261216/988776'));
      expect(text, contains('Polsek Cikarang Utara'));
      expect(text, contains('PT Nusantara Manufaktur'));
      expect(text, contains('Rudi Hartono'));
      expect(text, contains('Motor · B 4412 KLM'));
      expect(text, contains('Foto wajah tidak cocok dengan KTP'));
      expect(text, contains('Call Center 110'));

      final waUrl = sampleReport.buildPolriWhatsAppUrl(
        settings: sampleSettings,
        policeWhatsAppNumber: '0812-3456-7890',
      );
      expect(waUrl, startsWith('https://wa.me/6281234567890?text='));

      final mailUrl = sampleReport.buildPolriEmailUrl(
        settings: sampleSettings,
      );
      expect(mailUrl, startsWith('mailto:?subject='));
    });

    test('generates valid A4 PDF bytes for POLRI incident report', () async {
      final pdfBytes = await PdfReportService.buildPolriSuspiciousReport(
        report: sampleReport,
        settings: sampleSettings,
        generatedBy: 'Admin Pos',
        targetPolriUnit: 'SPKT Polres Metro Bekasi',
      );
      expect(pdfBytes.length, greaterThan(500));
      final header = ascii.decode(pdfBytes.sublist(0, 5));
      expect(header, '%PDF-');
    });
  });

  testWidgets('PolriReportDialog renders overflow-free across Phone, Tablet, and Desktop',
      (tester) async {
    final user = AppUser(
      uid: 'admin-1',
      name: 'Admin Pos',
      email: 'admin@posgate.id',
      role: UserRole.admin,
      isActive: true,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    final services = AppServices(
      themeController: ThemeController(),
      authRepository: _StubAuthRepo(),
      visitorCardRepository: _StubCardRepo(),
      visitRepository: _StubVisitRepo(),
      visitorRepository: _StubVisitorRepo(),
      suspiciousReportRepository: _StubSuspiciousRepo(),
      imageStorageRepository: _StubImageRepo(),
    );

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in const [
      Size(360, 800),
      Size(768, 1024),
      Size(1920, 1080),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDark(),
          home: Scaffold(
            body: PolriReportDialog(
              report: sampleReport,
              currentUser: user,
              services: services,
              settings: sampleSettings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LAPORAN POLRI'), findsOneWidget);
      expect(find.text('Unduh PDF POLRI'), findsOneWidget);
      expect(find.text('Kirim WhatsApp'), findsOneWidget);
      expect(find.text('Kirim Email'), findsOneWidget);
      expect(find.text('Salin Teks'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
