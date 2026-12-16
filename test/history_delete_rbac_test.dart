import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/di/app_services.dart';
import 'package:supplier_visitor_app/core/theme/app_theme.dart';
import 'package:supplier_visitor_app/core/theme/theme_controller.dart';
import 'package:supplier_visitor_app/features/history/history_screen.dart';
import 'package:supplier_visitor_app/models/app_user.dart';
import 'package:supplier_visitor_app/models/paged_result.dart';
import 'package:supplier_visitor_app/models/pos_settings.dart';
import 'package:supplier_visitor_app/models/visit.dart';
import 'package:supplier_visitor_app/repositories/auth_repository.dart';
import 'package:supplier_visitor_app/repositories/image_storage_repository.dart';
import 'package:supplier_visitor_app/repositories/suspicious_report_repository.dart';
import 'package:supplier_visitor_app/repositories/visit_repository.dart';
import 'package:supplier_visitor_app/repositories/visitor_card_repository.dart';
import 'package:supplier_visitor_app/repositories/visitor_repository.dart';

class _StubAuthRepo implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubCardRepo implements VisitorCardRepository {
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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeVisitRepo implements VisitRepository {
  _FakeVisitRepo(List<Visit> initial) : visits = List<Visit>.from(initial);

  final List<Visit> visits;
  final List<String> deletedIds = [];

  @override
  Future<PagedResult<Visit>> fetchVisitsPage({
    int limit = 20,
    Object? cursor,
  }) async {
    return PagedResult<Visit>(
      items: List<Visit>.from(visits),
      cursor: null,
      hasMore: false,
    );
  }

  @override
  Future<void> deleteVisitByAdmin(Visit visit) async {
    deletedIds.add(visit.id);
    visits.removeWhere((v) => v.id == visit.id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Visit _sampleVisit(String id, String name) => Visit(
      id: id,
      visitorName: name,
      companyName: 'PT Nusantara',
      phoneNumber: '081234567890',
      visitPurpose: 'Meeting',
      hostTarget: 'HRD & GA',
      visitorCardId: 'VIS-01',
      visitorCardNumber: 'VIS-01',
      visitorCardIds: const ['VIS-01'],
      visitorCardNumbers: const ['VIS-01'],
      checkInAt: DateTime(2026, 12, 16, 9, 0),
      checkOutAt: DateTime(2026, 12, 16, 10, 30),
      status: VisitStatus.selesai,
      checkInOfficerId: 'satpam-1',
      checkInOfficerName: 'Satpam Pos',
      checkOutOfficerId: 'satpam-1',
      checkOutOfficerName: 'Satpam Pos',
      cardReturned: true,
      updatedAt: DateTime(2026, 12, 16, 10, 30),
    );

AppServices _buildServices(_FakeVisitRepo visitRepo) => AppServices(
      themeController: ThemeController(),
      authRepository: _StubAuthRepo(),
      visitorCardRepository: _StubCardRepo(),
      visitRepository: visitRepo,
      visitorRepository: _StubVisitorRepo(),
      suspiciousReportRepository: _StubSuspiciousRepo(),
      imageStorageRepository: _StubImageRepo(),
    );

void main() {
  final adminUser = AppUser(
    uid: 'admin-1',
    name: 'Admin Pos',
    email: 'admin@posgate.id',
    role: UserRole.admin,
    isActive: true,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 1),
  );

  final satpamUser = AppUser(
    uid: 'satpam-1',
    name: 'Satpam Pos',
    email: 'satpam@posgate.local',
    role: UserRole.security,
    isActive: true,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 1),
  );

  const settings = PosSettings.defaults;

  testWidgets('Admin can see and execute history deletion on Desktop & Mobile',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;

    final repo = _FakeVisitRepo([
      _sampleVisit('v-1', 'Budi Santoso'),
      _sampleVisit('v-2', 'Siti Aminah'),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(),
        home: Scaffold(
          body: HistoryScreen(
            services: _buildServices(repo),
            currentUser: adminUser,
            settings: settings,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pilih & Hapus'), findsOneWidget);
    expect(find.text('Aksi'), findsOneWidget);
    expect(find.byTooltip('Hapus riwayat (Admin)'), findsNWidgets(2));

    // Delete first row via confirmation dialog
    final firstDeleteBtn = find.byTooltip('Hapus riwayat (Admin)').first;
    await tester.ensureVisible(firstDeleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(firstDeleteBtn);
    await tester.pumpAndSettle();
    expect(find.text('Hapus riwayat kunjungan'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, ['v-1']);
    expect(find.text('Budi Santoso'), findsNothing);
    expect(find.text('Siti Aminah'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Satpam cannot see any history delete controls on Desktop or Phone',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in const [Size(1280, 800), Size(360, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      final repo = _FakeVisitRepo([_sampleVisit('v-1', 'Budi Santoso')]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDark(),
          home: Scaffold(
            body: HistoryScreen(
              services: _buildServices(repo),
              currentUser: satpamUser,
              settings: settings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Pilih & Hapus'), findsNothing);
      expect(find.text('Aksi'), findsNothing);
      expect(find.byTooltip('Hapus riwayat (Admin)'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
