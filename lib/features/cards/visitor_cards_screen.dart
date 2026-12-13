import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visitor_card.dart';
import '../../services/qr_card_pdf_service.dart';
import '../../widgets/visitor_card_badge.dart';

/// Master Kartu VISITOR with scannable QR code per card and printable PDF export.
class VisitorCardsScreen extends StatefulWidget {
  const VisitorCardsScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.cards,
    required this.settings,
  });

  final AppServices services;
  final AppUser currentUser;
  final List<VisitorCard> cards;
  final PosSettings settings;

  @override
  State<VisitorCardsScreen> createState() => _VisitorCardsScreenState();
}

class _VisitorCardsScreenState extends State<VisitorCardsScreen> {
  bool _busy = false;

  Future<void> _seedDefaults() async {
    setState(() => _busy = true);
    try {
      await widget.services.visitorCardRepository.seedDefaultCards(count: 20);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kartu VIS-01 s/d VIS-20 berhasil dibuat'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat master kartu: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addCardDialog() async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah kartu VISITOR'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: AppTheme.mono(color: context.palette.textPrimary, fontSize: 14),
          decoration: const InputDecoration(
            labelText: 'Nomor kartu',
            hintText: 'Contoh: VIS-21',
          ),
          onSubmitted: (val) => Navigator.of(ctx).pop(val),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (created == null || created.trim().isEmpty || !mounted) return;
    try {
      await widget.services.visitorCardRepository.addCard(created);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kartu ${created.toUpperCase()} ditambahkan')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _printQrCards(List<VisitorCard> targets) async {
    if (targets.isEmpty) return;
    setState(() => _busy = true);
    try {
      final bytes = await QrCardPdfService.buildCardsPdf(
        cards: targets,
        settings: widget.settings,
      );
      await Printing.layoutPdf(
        name: 'kartu_visitor_qr.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencetak PDF kartu QR: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showLargeQrModal(VisitorCard card) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.settings.companyDisplayName,
                  style: textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  card.cardNumber,
                  style: AppTheme.mono(
                    color: p.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderStrong),
                  ),
                  child: QrImageView(
                    data: card.qrCode,
                    version: QrVersions.auto,
                    size: 200,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF111315),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF111315),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  card.qrCode,
                  style: AppTheme.mono(color: p.textMuted, fontSize: 11),
                ),
                const SizedBox(height: 6),
                Text(
                  'Scan QR ini di tombol Scan QR Pengembalian saat supplier pulang.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _printQrCards([card]);
                        },
                        icon: const Icon(LucideIcons.printer, size: 15),
                        label: const Text('Cetak kartu'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Tutup'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final activeCards = widget.cards.where((c) => c.status != VisitorCardStatus.nonaktif).toList();
    final availableCount = widget.cards.where((c) => c.isAvailable).length;
    final borrowedCount = widget.cards.where((c) => c.isBorrowed).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Master Kartu VISITOR QR', style: textTheme.headlineMedium),
                      const SizedBox(height: 4),
                      Text(
                        '$availableCount tersedia · $borrowedCount sedang dipinjam · Total ${widget.cards.length} kartu',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.cards.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _printQrCards(activeCards),
                          icon: const Icon(LucideIcons.printer, size: 16),
                          label: const Text('Cetak PDF Kartu QR'),
                        ),
                      if (widget.currentUser.isAdmin) ...[
                        if (widget.cards.length < 20)
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _seedDefaults,
                            icon: const Icon(LucideIcons.layers, size: 16),
                            label: const Text('Seed VIS-01 s/d VIS-20'),
                          ),
                        FilledButton.icon(
                          onPressed: _busy ? null : _addCardDialog,
                          icon: const Icon(LucideIcons.plus, size: 16),
                          label: const Text('Tambah Kartu'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              if (widget.cards.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(40),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.qrCode, size: 28, color: p.textMuted),
                      const SizedBox(height: 12),
                      Text('Belum ada kartu VISITOR', style: textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        widget.currentUser.isAdmin
                            ? 'Klik Seed VIS-01 s/d VIS-20 untuk membuat 20 kartu lengkap dengan QR code.'
                            : 'Minta Admin untuk membuat master kartu VISITOR terlebih dahulu.',
                        style: textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1160
                        ? 4
                        : constraints.maxWidth >= 820
                            ? 3
                            : constraints.maxWidth >= 500
                                ? 2
                                : 1;
                    const gap = 16.0;
                    final width =
                        (constraints.maxWidth - gap * (cols - 1)) / cols;

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: widget.cards.map((card) {
                        final tone = switch (card.status) {
                          VisitorCardStatus.tersedia => BadgeTone.completed,
                          VisitorCardStatus.dipinjam => BadgeTone.active,
                          VisitorCardStatus.nonaktif => BadgeTone.neutral,
                        };
                        return SizedBox(
                          width: width,
                          child: InkWell(
                            onTap: () => _showLargeQrModal(card),
                            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusCard),
                                border: Border.all(color: p.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      VisitorCardBadge(
                                        cardNumber: card.cardNumber,
                                        tone: tone,
                                      ),
                                      const Spacer(),
                                      StatusLabel(
                                        label: card.status.label,
                                        tone: tone,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: p.border),
                                      ),
                                      child: QrImageView(
                                        data: card.qrCode,
                                        version: QrVersions.auto,
                                        size: 96,
                                        eyeStyle: const QrEyeStyle(
                                          eyeShape: QrEyeShape.square,
                                          color: Color(0xFF111315),
                                        ),
                                        dataModuleStyle: const QrDataModuleStyle(
                                          dataModuleShape:
                                              QrDataModuleShape.square,
                                          color: Color(0xFF111315),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Ketuk untuk perbesar QR',
                                          style: textTheme.labelSmall,
                                        ),
                                      ),
                                      if (widget.currentUser.isAdmin &&
                                          !card.isBorrowed) ...[
                                        IconButton(
                                          onPressed: () => widget
                                              .services.visitorCardRepository
                                              .setCardDisabled(
                                            card,
                                            card.status !=
                                                VisitorCardStatus.nonaktif,
                                          ),
                                          icon: Icon(
                                            card.status ==
                                                    VisitorCardStatus.nonaktif
                                                ? LucideIcons.circleCheck
                                                : LucideIcons.ban,
                                            size: 16,
                                            color: p.textSecondary,
                                          ),
                                          tooltip: card.status ==
                                                  VisitorCardStatus.nonaktif
                                              ? 'Aktifkan kartu'
                                              : 'Nonaktifkan kartu',
                                        ),
                                        IconButton(
                                          onPressed: () => widget
                                              .services.visitorCardRepository
                                              .deleteCard(card),
                                          icon: Icon(
                                            LucideIcons.trash2,
                                            size: 16,
                                            color: p.danger,
                                          ),
                                          tooltip: 'Hapus kartu',
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
