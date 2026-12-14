import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visitor_card.dart';
import '../../services/qr_card_pdf_service.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visitor_card_badge.dart';

/// Master Kartu VISITOR berbasis nomor kartu (`VIS-01` s/d `VIS-20`)
/// lengkap dengan cetak lembar kartu PDF.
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

  Future<void> _printCards(List<VisitorCard> targets) async {
    if (targets.isEmpty) return;
    setState(() => _busy = true);
    try {
      final bytes = await QrCardPdfService.buildCardsPdf(
        cards: targets,
        settings: widget.settings,
      );
      await Printing.layoutPdf(
        name: 'kartu_visitor.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencetak PDF kartu: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteCard(VisitorCard card) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kartu VISITOR'),
        content: Text(
          'Hapus permanen kartu ${card.cardNumber} dari Master Kartu?',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await widget.services.visitorCardRepository.deleteCard(card);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kartu ${card.cardNumber} dihapus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus kartu: $e')),
        );
      }
    }
  }

  void _showCardDetailModal(VisitorCard card) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final tone = switch (card.status) {
      VisitorCardStatus.tersedia => BadgeTone.completed,
      VisitorCardStatus.dipinjam => BadgeTone.active,
      VisitorCardStatus.nonaktif => BadgeTone.neutral,
    };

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
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderStrong),
                  ),
                  child: Column(
                    children: [
                      Text('NOMOR KARTU VISITOR', style: textTheme.labelSmall),
                      const SizedBox(height: 8),
                      Text(
                        card.cardNumber,
                        style: AppTheme.mono(
                          color: p.textPrimary,
                          fontSize: 34,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      StatusLabel(label: card.status.label, tone: tone),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Gunakan nomor kartu ini saat Check-In dan Check-Out di Pos Security.',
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
                          _printCards([card]);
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
    final activeCards = widget.cards
        .where((c) => c.status != VisitorCardStatus.nonaktif)
        .toList();
    final availableCount = widget.cards.where((c) => c.isAvailable).length;
    final borrowedCount = widget.cards.where((c) => c.isBorrowed).length;

    return PosPageLayout(
      title: 'Master Kartu VISITOR',
      subtitle:
          '$availableCount tersedia · $borrowedCount sedang dipinjam · Total ${widget.cards.length} kartu',
      actions: [
        if (widget.cards.isNotEmpty)
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _printCards(activeCards),
            icon: const Icon(LucideIcons.printer, size: 16),
            label: const Text('Cetak PDF Kartu'),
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
      children: [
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
                Icon(LucideIcons.creditCard, size: 28, color: p.textMuted),
                const SizedBox(height: 12),
                Text('Belum ada kartu VISITOR', style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  widget.currentUser.isAdmin
                      ? 'Klik Seed VIS-01 s/d VIS-20 untuk membuat 20 kartu bernomor.'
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
              final cols = constraints.maxWidth >= 1220
                  ? 5
                  : constraints.maxWidth >= 920
                      ? 4
                      : constraints.maxWidth >= 620
                          ? 3
                          : constraints.maxWidth >= 420
                              ? 2
                              : 1;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.cards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  mainAxisExtent: 176,
                ),
                itemBuilder: (context, index) {
                  final card = widget.cards[index];
                  final tone = switch (card.status) {
                    VisitorCardStatus.tersedia => BadgeTone.completed,
                    VisitorCardStatus.dipinjam => BadgeTone.active,
                    VisitorCardStatus.nonaktif => BadgeTone.neutral,
                  };
                  final numColor = switch (card.status) {
                    VisitorCardStatus.tersedia => p.textPrimary,
                    VisitorCardStatus.dipinjam => p.accentInk,
                    VisitorCardStatus.nonaktif => p.textMuted,
                  };
                  return InkWell(
                    onTap: () => _showCardDetailModal(card),
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                        border: Border.all(
                          color: card.isBorrowed
                              ? p.accent.withValues(alpha: 0.4)
                              : p.border,
                        ),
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
                          const Spacer(),
                          Center(
                            child: Text(
                              card.cardNumber,
                              style: AppTheme.mono(
                                color: numColor,
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  card.isBorrowed
                                      ? 'Sedang digunakan'
                                      : 'Ketuk untuk detail / cetak',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                                    card.status != VisitorCardStatus.nonaktif,
                                  ),
                                  icon: Icon(
                                    card.status == VisitorCardStatus.nonaktif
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
                                  onPressed: () => _confirmDeleteCard(card),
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
                  );
                },
              );
            },
          ),
      ],
    );
  }
}
