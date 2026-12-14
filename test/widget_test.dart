import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supplier_visitor_app/core/theme/app_theme.dart';
import 'package:supplier_visitor_app/core/theme/theme_controller.dart';
import 'package:supplier_visitor_app/main.dart';
import 'package:supplier_visitor_app/models/visit.dart';
import 'package:supplier_visitor_app/widgets/active_visit_card.dart';
import 'package:supplier_visitor_app/widgets/card_number_checkout_dialog.dart';
import 'package:supplier_visitor_app/widgets/checkout_confirm_dialog.dart';
import 'package:supplier_visitor_app/widgets/pos_page_layout.dart';

void main() {
  testWidgets('PosGateApp renders setup screen and toggles Light/Dark Shift theme',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final themeController = ThemeController();
    await themeController.load();

    await tester.pumpWidget(
      PosGateApp(
        themeController: themeController,
        firebaseReady: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hubungkan Firebase Project'), findsOneWidget);
    expect(themeController.mode, ThemeMode.light);

    await tester.tap(find.byTooltip('Ubah tema'));
    await tester.pumpAndSettle();

    expect(themeController.mode, ThemeMode.dark);
  });

  testWidgets('PosPageLayout stays top-aligned on tall viewports with short content',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(),
        home: const Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 248),
              Expanded(
                child: PosPageLayout(
                  title: 'Dashboard',
                  subtitle: 'Pos Security',
                  children: [
                    Text('Short content'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final titleTop = tester.getTopLeft(find.text('Dashboard')).dy;
    expect(titleTop, lessThan(40));
  });

  testWidgets('Dark Shift chips render light text when unselected and accent text when selected',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(),
        home: Scaffold(
          body: Wrap(
            children: [
              ActionChip(
                label: const Text('HRD & GA'),
                onPressed: () {},
              ),
              ChoiceChip(
                label: const Text('SIM'),
                selected: false,
                onSelected: (_) {},
              ),
              ChoiceChip(
                label: const Text('KTP'),
                selected: true,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    Color? resolvedColorOf(String text) {
      final element = tester.element(find.text(text));
      return DefaultTextStyle.of(element).style.color;
    }

    expect(resolvedColorOf('HRD & GA'), PosPalette.darkShift.textPrimary);
    expect(resolvedColorOf('SIM'), PosPalette.darkShift.textPrimary);
    expect(resolvedColorOf('KTP'), PosPalette.darkShift.accentInk);
  });

  testWidgets('PosPageLayout and Check-Out dialogs fit cleanly on 360px phone screen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final visit = Visit(
      id: 'v1',
      visitorName: 'Ahmad Fauzi',
      companyName: 'PT Jaya Abadi',
      phoneNumber: '081234567890',
      visitPurpose: 'Pengantaran dokumen',
      hostTarget: 'Bpk. Andi (HRD)',
      visitorCardId: 'VIS-01',
      visitorCardNumber: 'VIS-01',
      visitorCardIds: const ['VIS-01'],
      visitorCardNumbers: const ['VIS-01'],
      checkInAt: DateTime.now().subtract(const Duration(minutes: 45)),
      status: VisitStatus.dipinjam,
      checkInOfficerId: 'u1',
      checkInOfficerName: 'Budi',
      cardReturned: false,
      updatedAt: DateTime.now(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(),
        home: Scaffold(
          body: PosPageLayout(
            title: 'Master Kartu VISITOR',
            subtitle: '19 tersedia · 1 dipinjam',
            actions: [
              OutlinedButton(
                onPressed: () {},
                child: const Text('Cetak PDF Kartu'),
              ),
              FilledButton(
                onPressed: () {},
                child: const Text('Tambah Kartu'),
              ),
            ],
            children: [
              CardNumberCheckoutDialog(
                activeVisits: [visit],
                title: 'Check-Out Nomor Kartu',
                subtitle: 'Pilih nomor kartu yang dikembalikan.',
              ),
              CheckOutConfirmDialog(
                visit: visit,
                overstayHours: 4,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Master Kartu VISITOR'), findsOneWidget);
  });

  testWidgets(
      'PosPageLayout & ActiveVisitCard render overflow-free across Phone, Tablet, and Desktop 1080p',
      (tester) async {
    final sampleVisit = Visit(
      id: 'v2',
      visitCategory: VisitCategory.instansi,
      visitorName: 'Siti Rahmawati',
      companyName: 'PT Mitra Solusi Nusantara',
      positionTitle: 'Kepala Divisi',
      phoneNumber: '081377419001',
      personCount: 3,
      vehicleType: 'Mobil',
      vehiclePlate: 'B 1029 PQA',
      visitPurpose: 'Audit Sistem Keamanan & Infrastruktur',
      hostTarget: 'Direksi / Manajemen',
      escortName: 'Bpk. Hendra (LO)',
      visitorCardId: 'VIS-03',
      visitorCardNumber: 'VIS-03',
      visitorCardIds: const ['VIS-03', 'VIS-04', 'VIS-05'],
      visitorCardNumbers: const ['VIS-03', 'VIS-04', 'VIS-05'],
      checkInAt: DateTime.now().subtract(const Duration(hours: 1)),
      status: VisitStatus.dipinjam,
      checkInOfficerId: 'u1',
      checkInOfficerName: 'Budi',
      cardReturned: false,
      updatedAt: DateTime.now(),
    );

    const viewports = <Size>[
      Size(360, 800), // Handphone compact
      Size(768, 1024), // Tablet portrait
      Size(1024, 768), // Tablet landscape
      Size(1920, 1080), // Desktop 1080p
    ];

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final viewport in viewports) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDark(),
          home: Scaffold(
            body: PosPageLayout(
              title: 'Dashboard',
              subtitle: 'Pos Security Gerbang Utama',
              actions: [
                OutlinedButton(
                  onPressed: () {},
                  child: const Text('Check-Out Nomor Kartu'),
                ),
                FilledButton(
                  onPressed: () {},
                  child: const Text('Tambah Kunjungan'),
                ),
              ],
              children: [
                ActiveVisitCard(
                  key: const Key('sample-active-card'),
                  visit: sampleVisit,
                  overstayHours: 4,
                  onCheckOut: () {},
                  onTapDetail: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason: 'Unexpected layout overflow at viewport $viewport',
      );
      final cardSize = tester.getSize(find.byKey(const Key('sample-active-card')));
      expect(cardSize.width, lessThanOrEqualTo(1400));
    }
  });
}
