import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supplier_visitor_app/core/theme/theme_controller.dart';
import 'package:supplier_visitor_app/main.dart';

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
}
