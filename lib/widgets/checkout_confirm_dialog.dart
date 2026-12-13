import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../models/visit.dart';
import 'visitor_card_badge.dart';

class CheckOutDialogResult {
  const CheckOutDialogResult({
    required this.confirmed,
    this.notes = '',
  });

  final bool confirmed;
  final String notes;
}

/// Check-Out Confirmation Dialog:
/// Verifies physical return of all assigned VISITOR cards (multi-card aware),
/// records departure notes, and respects UU PDP (no physical ID retention).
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

  static Future<CheckOutDialogResult> show(
    BuildContext context, {
    required Visit visit,
    required int overstayHours,
    bool fromQrScan = false,
  }) async {
    final result = await showDialog<CheckOutDialogResult>(
      context: context,
      builder: (_) => CheckOutConfirmDialog(
        visit: visit,
        overstayHours: overstayHours,
        fromQrScan: fromQrScan,
      ),
    );
    return result ?? const CheckOutDialogResult(confirmed: false);
  }

  @override
  State<CheckOutConfirmDialog> createState() => _CheckOutConfirmDialogState();
}

class _CheckOutConfirmDialogState extends State<CheckOutConfirmDialog> {
  final TextEditingController _notesCtrl = TextEditingController();
  bool _cardsVerified = true;
  bool _departureVerified = true;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final v = widget.visit;
    final isOverstay = v.isOverstay(widget.overstayHours);
    final isDarurat = v.visitCategory == VisitCategory.darurat;
    final canConfirm =
        _departureVerified && (!v.hasVisitorCard || _cardsVerified);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  VisitorCardBadge(
                    cardNumber: v.displayCardTag,
                    tone: (isOverstay || isDarurat)
                        ? BadgeTone.overstay
                        : BadgeTone.active,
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
                          Icon(
                            LucideIcons.scanLine,
                            size: 13,
                            color: p.success,
                          ),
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
              Text(
                v.hasVisitorCard
                    ? 'Konfirmasi Check-Out & Pengembalian Kartu'
                    : 'Konfirmasi Check-Out Tamu / Tim',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                v.hasVisitorCard
                    ? 'Pastikan seluruh kartu VISITOR diterima kembali sebelum mencatat jam keluar.'
                    : 'Pastikan seluruh tamu atau tim telah meninggalkan area kantor.',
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
                    _row(context, 'Mode', v.visitCategory.label),
                    const SizedBox(height: 6),
                    _row(context, 'Tamu / Instansi', v.displayPrimaryTitle),
                    const SizedBox(height: 6),
                    _row(
                      context,
                      'Jumlah orang',
                      '${v.personCount} orang',
                    ),
                    const SizedBox(height: 6),
                    _row(context, 'Tujuan / Area', v.hostTarget),
                    if (v.escortName.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _row(context, 'Pendamping', v.escortName),
                    ],
                    if (v.hasVisitorCard) ...[
                      const SizedBox(height: 6),
                      _row(context, 'Kartu VISITOR', v.allCardsSummary),
                    ],
                    const SizedBox(height: 6),
                    _row(
                      context,
                      'Masuk & durasi',
                      '${DateFormatters.dateTime(v.checkInAt)} (${DateFormatters.duration(v.elapsedDuration())})',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (v.hasVisitorCard)
                CheckboxListTile(
                  value: _cardsVerified,
                  onChanged: (val) =>
                      setState(() => _cardsVerified = val ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  title: Text(
                    v.allCardNumbers.length > 1
                        ? 'Seluruh ${v.allCardNumbers.length} kartu (${v.allCardsSummary}) sudah diterima kembali'
                        : 'Kartu VISITOR ${v.visitorCardNumber} sudah diterima kembali',
                    style: textTheme.bodyMedium,
                  ),
                ),
              CheckboxListTile(
                value: _departureVerified,
                onChanged: (val) =>
                    setState(() => _departureVerified = val ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                title: Text(
                  'Tamu / rombongan (${v.personCount} orang) telah keluar dari area gedung',
                  style: textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan Check-Out (opsional)',
                  hintText: 'Contoh: Selesai aman / 1 kartu rusak / catatan pos',
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context)
                        .pop(const CheckOutDialogResult(confirmed: false)),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: canConfirm
                        ? () => Navigator.of(context).pop(
                              CheckOutDialogResult(
                                confirmed: true,
                                notes: _notesCtrl.text.trim(),
                              ),
                            )
                        : null,
                    icon: const Icon(LucideIcons.logOut, size: 16),
                    label: Text(
                      v.hasVisitorCard
                          ? 'Selesaikan Check-Out'
                          : 'Konfirmasi Keluar',
                    ),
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
          width: 112,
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
