import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:web/web.dart' as web;

import '../../core/theme/app_theme.dart';
import 'camera_device_info.dart';

/// Web implementation of LiveCameraDialog using HTML5 MediaDevices API:
/// - Opens the REAL live webcam stream (never falls back to file explorer!)
/// - Enumerates all connected cameras (built-in webcam, USB cam, DroidCam/Iriun/OBS)
/// - Supports "Connect Kamera" device selection & live snapshot capture to JPEG bytes.
class LiveCameraDialog {
  const LiveCameraDialog._();

  static Future<Uint8List?> capturePhoto(
    BuildContext context, {
    String title = 'Ambil Foto Kamera',
    String subtitle = 'Arahkan kamera ke wajah pengunjung lalu tekan Ambil Foto.',
    bool preferFrontCamera = true,
  }) async {
    await CameraConnectionStore.instance.ensureLoaded();
    if (!context.mounted) return null;
    return showDialog<Uint8List?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _WebLiveCameraModal(
        title: title,
        subtitle: subtitle,
        connectOnly: false,
        preferFrontCamera: preferFrontCamera,
      ),
    );
  }

  static Future<bool> connectCamera(BuildContext context) async {
    await CameraConnectionStore.instance.ensureLoaded();
    if (!context.mounted) return false;
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _WebLiveCameraModal(
        title: 'Connect Kamera',
        subtitle:
            'Pilih webcam laptop, kamera USB, atau kamera HP (DroidCam / Iriun) untuk pengambilan foto langsung.',
        connectOnly: true,
        preferFrontCamera: true,
      ),
    );
    return res == true;
  }
}

class _WebLiveCameraModal extends StatefulWidget {
  const _WebLiveCameraModal({
    required this.title,
    required this.subtitle,
    required this.connectOnly,
    required this.preferFrontCamera,
  });

  final String title;
  final String subtitle;
  final bool connectOnly;
  final bool preferFrontCamera;

  @override
  State<_WebLiveCameraModal> createState() => _WebLiveCameraModalState();
}

class _WebLiveCameraModalState extends State<_WebLiveCameraModal> {
  static int _viewCounter = 0;

  late final String _viewType;
  late final web.HTMLVideoElement _videoElement;
  web.MediaStream? _stream;

  List<CameraDeviceInfo> _devices = const [];
  String? _selectedDeviceId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _viewCounter++;
    _viewType = 'posgate-live-camera-$_viewCounter';
    _videoElement = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true');
    _videoElement.style.width = '100%';
    _videoElement.style.height = '100%';
    _videoElement.style.objectFit = 'cover';
    _videoElement.style.backgroundColor = '#0E1012';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _videoElement,
    );

    _selectedDeviceId = CameraConnectionStore.instance.deviceId;
    _initCamera();
  }

  @override
  void dispose() {
    _stopStream();
    super.dispose();
  }

  void _stopStream() {
    final s = _stream;
    if (s != null) {
      final tracks = s.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
      _stream = null;
    }
    _videoElement.srcObject = null;
  }

  Future<void> _initCamera({String? overrideDeviceId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    _stopStream();

    try {
      final mediaDevices = web.window.navigator.mediaDevices;
      final targetId = overrideDeviceId ?? _selectedDeviceId;

      final JSAny videoConstraints;
      if (targetId != null && targetId.isNotEmpty) {
        videoConstraints = {
          'deviceId': {'ideal': targetId},
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
        }.jsify()!;
      } else {
        videoConstraints = {
          'facingMode': widget.preferFrontCamera ? 'user' : 'environment',
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
        }.jsify()!;
      }

      final stream = await mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              video: videoConstraints,
              audio: false.toJS,
            ),
          )
          .toDart;

      if (!mounted) {
        for (final t in stream.getTracks().toDart) {
          t.stop();
        }
        return;
      }

      _stream = stream;
      _videoElement.srcObject = stream;
      try {
        await _videoElement.play().toDart;
      } catch (_) {
        // Autoplay attribute already starts playback.
      }

      // Now that permission is granted, enumerate all cameras with real labels.
      final rawDevices = await mediaDevices.enumerateDevices().toDart;
      final cameras = <CameraDeviceInfo>[];
      final seenIds = <String>{};
      var camIdx = 1;
      for (final d in rawDevices.toDart) {
        if (d.kind == 'videoinput') {
          final id = d.deviceId.trim();
          if (id.isEmpty || !seenIds.add(id)) continue;
          final label = d.label.trim().isNotEmpty
              ? d.label.trim()
              : 'Kamera $camIdx';
          cameras.add(CameraDeviceInfo(deviceId: id, label: label));
          camIdx++;
        }
      }

      // Detect active track deviceId if available.
      String? activeId = targetId;
      final videoTracks = stream.getVideoTracks().toDart;
      if (videoTracks.isNotEmpty) {
        try {
          final settings = videoTracks.first.getSettings();
          final trackDeviceId = settings.deviceId.trim();
          if (trackDeviceId.isNotEmpty) {
            activeId = trackDeviceId;
          }
        } catch (_) {
          // Some browsers omit deviceId on MediaTrackSettings.
        }
      }
      if (activeId == null ||
          !cameras.any((c) => c.deviceId == activeId)) {
        activeId = cameras.isNotEmpty ? cameras.first.deviceId : null;
      }

      if (mounted) {
        setState(() {
          _devices = cameras;
          _selectedDeviceId = activeId;
          _loading = false;
        });

        // Persist connected device automatically when stream succeeds.
        if (activeId != null) {
          final matched = cameras.firstWhere(
            (c) => c.deviceId == activeId,
            orElse: () => CameraDeviceInfo(
              deviceId: activeId!,
              label: 'Kamera Terhubung',
            ),
          );
          await CameraConnectionStore.instance.setConnected(
            deviceId: matched.deviceId,
            label: matched.label,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _friendlyCameraError(e.toString());
        });
      }
    }
  }

  String _friendlyCameraError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('notallowed') || lower.contains('permission')) {
      return 'Izin kamera ditolak browser. Klik ikon gembok/kamera di address bar browser lalu izinkan akses kamera, kemudian tekan Coba Lagi.';
    }
    if (lower.contains('notfound') || lower.contains('devicesnotfound')) {
      return 'Tidak ada kamera yang terdeteksi. Pastikan webcam / kamera USB / DroidCam sudah terpasang dan aktif.';
    }
    if (lower.contains('notreadable') || lower.contains('trackstart')) {
      return 'Kamera sedang digunakan oleh aplikasi lain. Tutup aplikasi lain yang memakai kamera lalu tekan Coba Lagi.';
    }
    return 'Gagal membuka kamera: $raw';
  }

  void _captureFrame() {
    final width = _videoElement.videoWidth;
    final height = _videoElement.videoHeight;
    if (width <= 0 || height <= 0) {
      setState(() {
        _error = 'Feed kamera belum siap. Tunggu sebentar lalu coba lagi.';
      });
      return;
    }

    final canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) {
      setState(() => _error = 'Gagal memproses frame kamera.');
      return;
    }
    ctx.drawImage(_videoElement, 0, 0, width, height);
    final dataUrl = canvas.toDataURL('image/jpeg', 0.88.toJS);
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx < 0) {
      setState(() => _error = 'Gagal membaca hasil jepretan kamera.');
      return;
    }
    final bytes = base64Decode(dataUrl.substring(commaIdx + 1));
    _stopStream();
    Navigator.of(context).pop(bytes);
  }

  Future<void> _saveConnection() async {
    if (_selectedDeviceId != null && _selectedDeviceId!.isNotEmpty) {
      final matched = _devices.firstWhere(
        (c) => c.deviceId == _selectedDeviceId,
        orElse: () => CameraDeviceInfo(
          deviceId: _selectedDeviceId!,
          label: 'Kamera Terhubung',
        ),
      );
      await CameraConnectionStore.instance.setConnected(
        deviceId: matched.deviceId,
        label: matched.label,
      );
    }
    _stopStream();
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _disconnect() async {
    await CameraConnectionStore.instance.disconnect();
    _stopStream();
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < 520;

    final deviceSelector = DropdownButtonFormField<String>(
      key: ValueKey('cam-${_devices.length}-$_selectedDeviceId'),
      isExpanded: true,
      initialValue: _devices.any((d) => d.deviceId == _selectedDeviceId)
          ? _selectedDeviceId
          : null,
      decoration: const InputDecoration(
        labelText: 'Perangkat kamera terdeteksi',
        prefixIcon: Icon(LucideIcons.video, size: 16),
      ),
      hint: Text(
        _loading ? 'Mendeteksi kamera...' : 'Belum ada kamera terdeteksi',
      ),
      items: _devices
          .map(
            (cam) => DropdownMenuItem<String>(
              value: cam.deviceId,
              child: Text(cam.label, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: _loading
          ? null
          : (val) {
              if (val != null) {
                setState(() => _selectedDeviceId = val);
                _initCamera(overrideDeviceId: val);
              }
            },
    );

    final detectButton = OutlinedButton.icon(
      onPressed:
          _loading ? null : () => _initCamera(overrideDeviceId: _selectedDeviceId),
      icon: const Icon(LucideIcons.refreshCw, size: 15),
      label: const Text('Deteksi'),
    );

    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 12 : 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.camera, size: 18, color: p.accentInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.title, style: textTheme.titleLarge),
                  ),
                  IconButton(
                    onPressed: () {
                      _stopStream();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(LucideIcons.x, size: 18),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(widget.subtitle, style: textTheme.bodySmall),
              const SizedBox(height: 14),

              // Device selector + refresh
              if (compact) ...[
                deviceSelector,
                const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: detectButton),
              ] else
                Row(
                  children: [
                    Expanded(child: deviceSelector),
                    const SizedBox(width: 8),
                    detectButton,
                  ],
                ),
              const SizedBox(height: 14),

              // Live preview container
              AspectRatio(
                aspectRatio: compact ? 4 / 3 : 16 / 10,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(
                      color: _error != null ? p.danger : p.borderStrong,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_error == null)
                        HtmlElementView(viewType: _viewType),
                      if (_loading)
                        Container(
                          color: p.surfaceSubtle,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Menghubungkan ke kamera...',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.videoOff,
                                size: 28,
                                color: p.danger,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall?.copyWith(
                                  color: p.danger,
                                ),
                              ),
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                onPressed: () => _initCamera(
                                  overrideDeviceId: _selectedDeviceId,
                                ),
                                icon:
                                    const Icon(LucideIcons.refreshCw, size: 15),
                                label: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Action bar
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.connectOnly &&
                        CameraConnectionStore.instance.isConnected)
                      TextButton(
                        onPressed: _disconnect,
                        child: const Text('Putuskan'),
                      )
                    else
                      const SizedBox.shrink(),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            _stopStream();
                            Navigator.of(context).pop();
                          },
                          child: const Text('Batal'),
                        ),
                        if (widget.connectOnly)
                          FilledButton.icon(
                            onPressed: (_loading || _error != null)
                                ? null
                                : _saveConnection,
                            icon: const Icon(LucideIcons.plugZap, size: 15),
                            label: const Text('Simpan & Hubungkan'),
                          )
                        else
                          FilledButton.icon(
                            onPressed: (_loading || _error != null)
                                ? null
                                : _captureFrame,
                            icon: const Icon(LucideIcons.camera, size: 16),
                            label: const Text('Ambil Foto'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
