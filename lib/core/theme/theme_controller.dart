import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists Light Industrial vs Dark Shift theme mode across sessions.
class ThemeController extends ChangeNotifier {
  static const String _prefKey = 'posgate_theme_mode';

  ThemeMode _mode = ThemeMode.light;
  ThemeMode get mode => _mode;
  bool get isDarkShift => _mode == ThemeMode.dark;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      _mode = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      _mode = ThemeMode.light;
    }
    notifyListeners();
  }

  Future<void> setMode(ThemeMode nextMode) async {
    if (_mode == nextMode) return;
    _mode = nextMode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefKey,
        nextMode == ThemeMode.dark ? 'dark' : 'light',
      );
    } catch (_) {
      // Ignore storage persistence errors in restricted browser contexts.
    }
  }

  Future<void> toggle() =>
      setMode(_mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
}
