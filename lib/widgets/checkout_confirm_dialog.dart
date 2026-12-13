import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../models/visit.dart';
import 'visitor_card_badge.dart';

/// Check-out Confirmation Dialog:
/// Verifies both physical VISITOR card return and KTP handover before
/// marking the visit `Selesai`.
class CheckOutConfirmDialog extends StatefulWidget {
  const CheckOutConfirmDialog({
    super.key,
    required this.visit,
    required this.overstayHours,
    this.fromQrScan = false,
  });

  final Visit visit;
  final int overstayHours;
  final bool fromQrScan;

  static Future<bool> show(
    BuildContext context, {
    required Visit visit,
    required int overstayHours,
    bool fromQrScan = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => CheckOutConfirmDialog(
        visit: visit,
        overstayHours: overstayHours,
        fromQrScan: fromQrScan,
      ),
    );
    return result ?? false;
  }

  @override
  State<CheckOutConfirmDialog> createState() => _CheckOutConfirmDialogState();
}

class _CheckOutConfirmDialogState extends State<CheckOutConfirmDialog> {
  bool _cardChecked = true;
  bool _ktpChecked = true;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final v = widget.visit;
    final isOverstay = v.isOverstay(widget.overstayHours);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  VisitorCardBadge(
                    cardNumber: v.visitorCardNumber,
                    tone: isOverstay ? BadgeTone.overstay : BadgeTone.active,
                    large: true,
                  ),
                  const SizedBox(width: 12),
                  if (widget.fromQrScan)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: p.successTint,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.scanLine, size: 13, color: p.success),
                          const SizedBox(width: 4),
                          Text(
                            'QR Terverifikasi',
                            style: textTheme.labelSmall?.copyWith(
                              color: p.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Konfirmasi pengembalian kartu', style: textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Pastikan kartu VISITOR diterima kembali dan jaminan ${v.guaranteedIdLabel} sudah diserahkan ke pengunjung.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row(context, 'Pengunjung', '${v.visitorName} (${v.companyName})'),
                    const SizedBox(height: 6),
                    _row(
                      context,
                      'Keperluan',
                      v.hostTarget.isEmpty
                          ? v.visitPurpose
                          : '${v.visitPurpose} · ${v.hostTarget}',
                    ),
                    const SizedBox(height: 6),
                    _row(
                      context,
                      'Waktu masuk',
                      '${DateFormatters.dateTime(v.checkInAt)} (${DateFormatters.duration(v.elapsedDuration())})',
                    ),
                    if (v.vehiclePlate.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _row(context, 'Plat kendaraan', v.vehiclePlate),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CheckboxListTile(
                value: _cardChecked,
                onChanged: (val) => setState(() => _cardChecked = val ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                title: Text(
                  'Kartu VISITOR ${v.visitorCardNumber} sudah diterima kembali',
                  style: textTheme.bodyMedium,
                ),
              ),
              CheckboxListTile(
                value: _ktpChecked,
                onChanged: (val) => setState(() => _ktpChecked = val ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                title: Text(
                  'Jaminan ${v.guaranteedIdLabel} sudah diserahkan kembali ke pengunjung',
                  style: textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: (_cardChecked && _ktpChecked)
                        ? () => Navigator.of(context).pop(true)
                        : null,
                    icon: const Icon(LucideIcons.check, size: 16),
                    label: const Text('Selesai (Kartu Kembali)'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: p.textMuted,
                ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }
}
