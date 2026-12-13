import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Semantic tokens for PosGate's Light Industrial and Dark Shift themes.
/// Crafted on a 4px spacing scale with a single neutral ramp and one accent.
@immutable
class PosPalette extends ThemeExtension<PosPalette> {
  const PosPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.surfaceActive,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentOn,
    required this.accentTint,
    required this.accentInk,
    required this.success,
    required this.successTint,
    required this.danger,
    required this.dangerTint,
    required this.warning,
    required this.warningTint,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color surfaceActive;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentOn;
  final Color accentTint;
  final Color accentInk;
  final Color success;
  final Color successTint;
  final Color danger;
  final Color dangerTint;
  final Color warning;
  final Color warningTint;

  static const PosPalette lightIndustrial = PosPalette(
    canvas: Color(0xFFF5F6F7),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFECEEF1),
    surfaceActive: Color(0xFFE5E8EC),
    border: Color(0x14111315),
    borderStrong: Color(0x26111315),
    textPrimary: Color(0xFF111315),
    textSecondary: Color(0xFF4B525A),
    textMuted: Color(0xFF717982),
    accent: Color(0xFFB45309),
    accentOn: Color(0xFFFFFFFF),
    accentTint: Color(0xFFFEF3C7),
    accentInk: Color(0xFF92400E),
    success: Color(0xFF15803D),
    successTint: Color(0xFFDCFCE7),
    danger: Color(0xFFB91C1C),
    dangerTint: Color(0xFFFEE2E2),
    warning: Color(0xFFB45309),
    warningTint: Color(0xFFFEF3C7),
  );

  static const PosPalette darkShift = PosPalette(
    canvas: Color(0xFF0E1012),
    surface: Color(0xFF15181C),
    surfaceSubtle: Color(0xFF1C2026),
    surfaceActive: Color(0xFF232830),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x26FFFFFF),
    textPrimary: Color(0xFFF1F3F5),
    textSecondary: Color(0xFFA3ABB5),
    textMuted: Color(0xFF8B949E),
    accent: Color(0xFFF59E0B),
    accentOn: Color(0xFF0E1012),
    accentTint: Color(0x24F59E0B),
    accentInk: Color(0xFFFBBF24),
    success: Color(0xFF4ADE80),
    successTint: Color(0x1F4ADE80),
    danger: Color(0xFFF87171),
    dangerTint: Color(0x1FF87171),
    warning: Color(0xFFFBBF24),
    warningTint: Color(0x24F59E0B),
  );

  @override
  PosPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSubtle,
    Color? surfaceActive,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentOn,
    Color? accentTint,
    Color? accentInk,
    Color? success,
    Color? successTint,
    Color? danger,
    Color? dangerTint,
    Color? warning,
    Color? warningTint,
  }) {
    return PosPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceActive: surfaceActive ?? this.surfaceActive,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentOn: accentOn ?? this.accentOn,
      accentTint: accentTint ?? this.accentTint,
      accentInk: accentInk ?? this.accentInk,
      success: success ?? this.success,
      successTint: successTint ?? this.successTint,
      danger: danger ?? this.danger,
      dangerTint: dangerTint ?? this.dangerTint,
      warning: warning ?? this.warning,
      warningTint: warningTint ?? this.warningTint,
    );
  }

  @override
  PosPalette lerp(covariant ThemeExtension<PosPalette>? other, double t) {
    if (other is! PosPalette) return this;
    return PosPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      surfaceActive: Color.lerp(surfaceActive, other.surfaceActive, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentOn: Color.lerp(accentOn, other.accentOn, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      accentInk: Color.lerp(accentInk, other.accentInk, t)!,
      success: Color.lerp(success, other.success, t)!,
      successTint: Color.lerp(successTint, other.successTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
    );
  }
}

extension PosThemeContext on BuildContext {
  PosPalette get palette =>
      Theme.of(this).extension<PosPalette>() ?? PosPalette.lightIndustrial;

  bool get isDarkShift => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  const AppTheme._();

  static const double radiusControl = 8;
  static const double radiusCard = 12;
  static const double radiusPanel = 16;

  static String? _cachedUiFont;
  static String? _cachedMonoFont;

  static String? _resolveUiFont() {
    if (_cachedUiFont != null) return _cachedUiFont;
    try {
      _cachedUiFont = GoogleFonts.plusJakartaSans().fontFamily;
    } catch (_) {
      _cachedUiFont = null;
    }
    return _cachedUiFont;
  }

  static String? _resolveMonoFont() {
    if (_cachedMonoFont != null) return _cachedMonoFont;
    try {
      _cachedMonoFont = GoogleFonts.jetBrainsMono().fontFamily;
    } catch (_) {
      _cachedMonoFont = 'monospace';
    }
    return _cachedMonoFont;
  }

  static TextStyle mono({
    required Color color,
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: _resolveMonoFont(),
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData buildLight() =>
      _buildTheme(Brightness.light, PosPalette.lightIndustrial);

  static ThemeData buildDark() =>
      _buildTheme(Brightness.dark, PosPalette.darkShift);

  static ThemeData _buildTheme(Brightness brightness, PosPalette p) {
    final isDark = brightness == Brightness.dark;
    final uiFontFamily = _resolveUiFont();
    final baseTextTheme =
        (isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme)
            .apply(
              fontFamily: uiFontFamily,
              bodyColor: p.textPrimary,
              displayColor: p.textPrimary,
            );

    final textTheme = baseTextTheme.copyWith(
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: -0.3,
        color: p.textPrimary,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: -0.2,
        color: p.textPrimary,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: p.textPrimary,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: p.textPrimary,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: p.textSecondary,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.textPrimary,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.textPrimary,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: p.textSecondary,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: p.textPrimary,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: p.textSecondary,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: p.textMuted,
      ),
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.accentOn,
      secondary: p.textPrimary,
      onSecondary: p.canvas,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.textPrimary,
      surfaceContainerHighest: p.surfaceSubtle,
      outline: p.border,
      outlineVariant: p.borderStrong,
    );

    final buttonTextStyle = TextStyle(
      fontFamily: uiFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.2,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      canvasColor: p.surface,
      scaffoldBackgroundColor: p.canvas,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: p.textSecondary, size: 18),
      extensions: [p],
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accentTint,
        selectionHandleColor: p.accent,
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        textColor: p.textPrimary,
        iconColor: p.textSecondary,
        titleTextStyle: textTheme.bodyMedium?.copyWith(color: p.textPrimary),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: p.textSecondary,
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(p.surfaceSubtle),
        headingTextStyle: textTheme.labelMedium?.copyWith(
          color: p.textSecondary,
          fontWeight: FontWeight.w600,
        ),
        dataTextStyle: textTheme.bodyMedium?.copyWith(color: p.textPrimary),
        dividerThickness: 1,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyMedium?.copyWith(color: p.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          side: BorderSide(color: p.borderStrong),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: textTheme.bodyMedium?.copyWith(color: p.textPrimary),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(p.accentOn),
        side: BorderSide(color: p.borderStrong, width: 1.5),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accentOn;
          return p.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return p.surfaceActive;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return p.borderStrong;
        }),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        headerForegroundColor: p.textPrimary,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accentOn;
          if (states.contains(WidgetState.disabled)) return p.textMuted;
          return p.textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return null;
        }),
        todayForegroundColor: WidgetStatePropertyAll(p.accentInk),
        todayBorder: BorderSide(color: p.accent),
        rangeSelectionBackgroundColor: p.accentTint,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
        shape: Border(bottom: BorderSide(color: p.border)),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: p.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusPanel),
          side: BorderSide(color: p.borderStrong),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(radiusPanel),
          ),
          side: BorderSide(color: p.borderStrong),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceSubtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: p.textMuted),
        labelStyle: textTheme.bodyMedium?.copyWith(color: p.textSecondary),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(color: p.accentInk),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        errorStyle: textTheme.bodySmall?.copyWith(color: p.danger),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: p.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: p.danger, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.accentOn,
          disabledBackgroundColor: p.surfaceActive,
          disabledForegroundColor: p.textMuted,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          disabledForegroundColor: p.textMuted,
          side: BorderSide(color: p.borderStrong),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.textSecondary,
          disabledForegroundColor: p.textMuted,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        backgroundColor: p.surfaceSubtle,
        selectedColor: p.accentTint,
        surfaceTintColor: Colors.transparent,
        labelStyle: textTheme.labelMedium!.copyWith(
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return p.textMuted;
            if (states.contains(WidgetState.selected)) return p.accentInk;
            return p.textPrimary;
          }),
        ),
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(
          fontWeight: FontWeight.w600,
          color: p.accentInk,
        ),
        side: WidgetStateBorderSide.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return BorderSide(
            color: selected ? p.accent : p.borderStrong,
            width: selected ? 1.2 : 1,
          );
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusControl),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accentTint,
        elevation: 0,
        height: 64,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: selected ? p.accentInk : p.textMuted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 18,
            color: selected ? p.accentInk : p.textMuted,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? p.surfaceActive : p.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? p.textPrimary : p.canvas,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusControl),
        ),
      ),
    );
  }
}
