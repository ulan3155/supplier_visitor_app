import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/core/di/app_services.dart';
import 'package:supplier_visitor_app/core/theme/app_theme.dart';
import 'package:supplier_visitor_app/core/theme/theme_controller.dart';
import 'package:supplier_visitor_app/features/cards/visitor_cards_screen.dart';
import 'package:supplier_visitor_app/models/app_user.dart';
import 'package:supplier_visitor_app/models/pos_settings.dart';
import 'package:supplier_visitor_app/models/visitor_card.dart';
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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCardRepo implements VisitorCardRepository {
  _FakeCardRepo(List<VisitorCard> initial) : cards = List.from(initial);

  final List<VisitorCard> cards;
  final List<({String template, int count})> generateCalls = [];

  @override
  Future<List<VisitorCard>> generateCardsFromTemplate({
    String template = VisitorCardTemplate.defaultTemplate,
    int count = 1,
  }) async {
    generateCalls.add((template: template, count: count));
    final parsed = VisitorCardTemplate.parse(template);
    final nextCodes = parsed.nextCardNumbers(existingCards: cards, count: count);
    final created = nextCodes.map(VisitorCard.create).toList();
    cards.addAll(created);
    return created;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('VisitorCardTemplate (VIS-00)', () {
    test('continues sequentially from existing VIS-01..VIS-20 cards', () {
      final existing = List.generate(
        20,
        (i) => VisitorCard.create('VIS-${(i + 1).toString().padLeft(2, '0')}'),
      );
      final tpl = VisitorCardTemplate.parse('VIS-00');
      expect(tpl.prefix, 'VIS-');
      expect(tpl.padWidth, 2);
      expect(
        tpl.nextCardNumbers(existingCards: existing, count: 1),
        ['VIS-21'],
      );
      expect(
        tpl.nextCardNumbers(existingCards: existing, count: 5),
        ['VIS-21', 'VIS-22', 'VIS-23', 'VIS-24', 'VIS-25'],
      );
    });

    test('supports custom prefix templates and starts at 01 when none exist', () {
      final existing = [VisitorCard.create('VIS-01')];
      final tamuTpl = VisitorCardTemplate.parse('TAMU-00');
      expect(
        tamuTpl.nextCardNumbers(existingCards: existing, count: 2),
        ['TAMU-01', 'TAMU-02'],
      );

      final blankTpl = VisitorCardTemplate.parse('');
      expect(blankTpl.normalizedTemplate, 'VIS-00');
      expect(
        blankTpl.nextCardNumbers(existingCards: existing, count: 1),
        ['VIS-02'],
      );
    });

    test('sorts card numbers naturally (VIS-02 < VIS-10 < VIS-100)', () {
      final codes = ['VIS-100', 'VIS-02', 'VIS-20', 'VIS-10', 'VIS-01'];
      codes.sort(VisitorCard.compareCardNumbers);
      expect(codes, ['VIS-01', 'VIS-02', 'VIS-10', 'VIS-20', 'VIS-100']);
    });
  });

  testWidgets(
      'VisitorCardsScreen offers 1-click Generate VIS-21 and VIS-00 batch dialog for Admin',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;

    final existing = List.generate(
      20,
      (i) => VisitorCard.create('VIS-${(i + 1).toString().padLeft(2, '0')}'),
    );
    final repo = _FakeCardRepo(existing);
    final services = AppServices(
      themeController: ThemeController(),
      authRepository: _StubAuthRepo(),
      visitorCardRepository: repo,
      visitRepository: _StubVisitRepo(),
      visitorRepository: _StubVisitorRepo(),
      suspiciousReportRepository: _StubSuspiciousRepo(),
      imageStorageRepository: _StubImageRepo(),
    );
    final admin = AppUser(
      uid: 'admin-1',
      name: 'Admin Pos',
      email: 'admin@posgate.id',
      role: UserRole.admin,
      isActive: true,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(),
        home: Scaffold(
          body: VisitorCardsScreen(
            services: services,
            currentUser: admin,
            cards: existing,
            settings: PosSettings.defaults,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Generate VIS-21'), findsOneWidget);
    expect(find.text('Tambah Kartu (VIS-00)'), findsOneWidget);

    // 1-click quick generate
    await tester.tap(find.text('Generate VIS-21'));
    await tester.pumpAndSettle();
    expect(repo.generateCalls.length, 1);
    expect(repo.generateCalls.first.template, 'VIS-00');
    expect(repo.generateCalls.first.count, 1);

    // Open template dialog and batch generate +5 cards
    await tester.tap(find.text('Tambah Kartu (VIS-00)'));
    await tester.pumpAndSettle();
    expect(find.text('Generate Otomatis (VIS-00)'), findsOneWidget);
    await tester.tap(find.text('+5 Kartu'));
    await tester.pumpAndSettle();
    expect(find.text('Generate 5 Kartu'), findsOneWidget);
    await tester.tap(find.text('Generate 5 Kartu'));
    await tester.pumpAndSettle();

    expect(repo.generateCalls.length, 2);
    expect(repo.generateCalls[1].template, 'VIS-00');
    expect(repo.generateCalls[1].count, 5);
    expect(tester.takeException(), isNull);
  });
}
