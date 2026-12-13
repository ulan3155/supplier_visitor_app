import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supplier_visitor_app/core/theme/app_theme.dart';
import 'package:supplier_visitor_app/core/theme/theme_controller.dart';
import 'package:supplier_visitor_app/main.dart';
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
}
