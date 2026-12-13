import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/qr_payload.dart';

/// Opens a QR code scanner dialog with live camera preview (`mobile_scanner`)
/// and an instant manual card code fallback (ideal for desktop without webcam
/// or hardware USB QR readers).
class QrScannerDialog extends StatefulWidget {
  const QrScannerDialog({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String subtitle,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => QrScannerDialog(title: title, subtitle: subtitle),
    );
  }

  @override
  State<QrScannerDialog> createState() => _QrScannerDialogState();
}

class _QrScannerDialogState extends State<QrScannerDialog> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  final TextEditingController _manualController = TextEditingController();
  bool _cameraEnabled = true;
  bool _resolved = false;
  String? _errorMessage;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _submitRaw(String raw) {
    if (_resolved) return;
    final parsed = QrPayload.parseCardNumber(raw);
    if (parsed == null) {
      setState(() {
        _errorMessage = 'QR tidak dikenali. Gunakan kartu format VIS-01.';
      });
      return;
    }
    _resolved = true;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.qrCode, size: 18, color: p.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.title, style: textTheme.titleLarge),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(widget.subtitle, style: textTheme.bodySmall),
              const SizedBox(height: 16),
              if (_cameraEnabled)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  child: Container(
                    height: 240,
                    width: double.infinity,
                    color: p.surfaceSubtle,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _scannerController,
                          onDetect: (capture) {
                            for (final barcode in capture.barcodes) {
                              final raw = barcode.rawValue;
                              if (raw != null && raw.trim().isNotEmpty) {
                                _submitRaw(raw);
                                break;
                              }
                            }
                          },
                          errorBuilder: (context, error) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      LucideIcons.cameraOff,
                                      size: 24,
                                      color: p.textMuted,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Kamera tidak tersedia di perangkat ini',
                                      textAlign: TextAlign.center,
                                      style: textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Gunakan input kode kartu manual di bawah',
                                      textAlign: TextAlign.center,
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        // Viewfinder frame
                        Center(
                          child: Container(
                            width: 156,
                            height: 156,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: p.accent,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Material(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(8),
                            child: IconButton(
                              onPressed: () => _scannerController.toggleTorch(),
                              icon: const Icon(
                                LucideIcons.flashlight,
                                size: 16,
                                color: Colors.white,
                              ),
                              tooltip: 'Lampu flash',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualController,
                      textInputAction: TextInputAction.done,
                      style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: 'Atau ketik kode kartu (mis. VIS-04)',
                        hintText: 'VIS-04',
                      ),
                      onSubmitted: _submitRaw,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _submitRaw(_manualController.text),
                    child: const Text('Pakai'),
                  ),
                ],
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: textTheme.bodySmall?.copyWith(color: p.danger),
                ),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _cameraEnabled = !_cameraEnabled),
                  icon: Icon(
                    _cameraEnabled ? LucideIcons.cameraOff : LucideIcons.camera,
                    size: 16,
                  ),
                  label: Text(
                    _cameraEnabled ? 'Sembunyikan kamera' : 'Aktifkan kamera',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
