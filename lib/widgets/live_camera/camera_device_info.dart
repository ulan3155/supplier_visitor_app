import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CameraDeviceInfo {
  const CameraDeviceInfo({
    required this.deviceId,
    required this.label,
  });

  final String deviceId;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is CameraDeviceInfo && other.deviceId == deviceId;

  @override
  int get hashCode => deviceId.hashCode;
}

/// Persists the connected camera preference across sessions.
class CameraConnectionStore extends ChangeNotifier {
  CameraConnectionStore._();

  static final CameraConnectionStore instance = CameraConnectionStore._();

  static const _keyDeviceId = 'posgate_camera_device_id';
  static const _keyDeviceLabel = 'posgate_camera_device_label';

  bool _loaded = false;
  String? _deviceId;
  String? _deviceLabel;

  String? get deviceId => _deviceId;
  String? get deviceLabel => _deviceLabel;
  bool get isConnected => _deviceId != null && _deviceId!.isNotEmpty;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _deviceId = prefs.getString(_keyDeviceId);
      _deviceLabel = prefs.getString(_keyDeviceLabel);
      notifyListeners();
    } catch (_) {
      // Safe fallback when storage is unavailable.
    }
  }

  Future<void> setConnected({
    required String deviceId,
    required String label,
  }) async {
    _deviceId = deviceId;
    _deviceLabel = label;
    _loaded = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyDeviceId, deviceId);
      await prefs.setString(_keyDeviceLabel, label);
    } catch (_) {
      // Ignore storage persistence errors.
    }
  }

  Future<void> disconnect() async {
    _deviceId = null;
    _deviceLabel = null;
    _loaded = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyDeviceId);
      await prefs.remove(_keyDeviceLabel);
    } catch (_) {
      // Ignore storage persistence errors.
    }
  }
}
