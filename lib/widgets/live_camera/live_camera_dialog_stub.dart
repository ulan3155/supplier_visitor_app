import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import 'camera_device_info.dart';

/// Native (Android / non-Web) implementation of LiveCameraDialog.
/// Uses native OS camera via ImagePicker and persists front/rear preference.
class LiveCameraDialog {
  const LiveCameraDialog._();

  static Future<Uint8List?> capturePhoto(
    BuildContext context, {
    String title = 'Ambil Foto Kamera',
    String subtitle = 'Arahkan kamera ke wajah pengunjung lalu ambil foto.',
    bool preferFrontCamera = true,
  }) async {
    await CameraConnectionStore.instance.ensureLoaded();
    final prefId = CameraConnectionStore.instance.deviceId;
    final device = prefId == 'rear'
        ? CameraDevice.rear
        : prefId == 'front'
            ? CameraDevice.front
            : (preferFrontCamera ? CameraDevice.front : CameraDevice.rear);

    final picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: device,
      imageQuality: 84,
      maxWidth: 1280,
    );
    if (picked == null) return null;
    return picked.readAsBytes();
  }

  static Future<bool> connectCamera(BuildContext context) async {
    await CameraConnectionStore.instance.ensureLoaded();
    if (!context.mounted) return false;
    var selected = CameraConnectionStore.instance.deviceId ?? 'front';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final compact = MediaQuery.sizeOf(ctx).width < 480;
          final textTheme = Theme.of(ctx).textTheme;
          return Dialog(
            insetPadding: EdgeInsets.all(compact ? 12 : 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: EdgeInsets.all(compact ? 16 : 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.video,
                          size: 18,
                          color: ctx.palette.accentInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('Connect Kamera', style: textTheme.titleLarge),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pilih kamera perangkat yang digunakan saat mengambil foto pengunjung.',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: selected,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Perangkat kamera',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'front',
                          child: Text('Kamera Depan (Live Selfie)'),
                        ),
                        DropdownMenuItem(
                          value: 'rear',
                          child: Text('Kamera Belakang (Utama)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selected = val);
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Batal'),
                          ),
                          FilledButton.icon(
                            onPressed: () async {
                              await CameraConnectionStore.instance.setConnected(
                                deviceId: selected,
                                label: selected == 'rear'
                                    ? 'Kamera Belakang (Utama)'
                                    : 'Kamera Depan (Live Selfie)',
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            },
                            icon: const Icon(LucideIcons.plugZap, size: 15),
                            label: const Text('Hubungkan'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    return saved == true;
  }
}
