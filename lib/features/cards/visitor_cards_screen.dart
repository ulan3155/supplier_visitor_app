import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  String get _nextDefaultCardCode =>
      VisitorCardTemplate.parse(VisitorCardTemplate.defaultTemplate)
          .nextCardNumbers(existingCards: widget.cards, count: 1)
          .first;

  Future<void> _quickGenerateNextCard() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final created = await widget.services.visitorCardRepository
          .generateCardsFromTemplate(
        template: VisitorCardTemplate.defaultTemplate,
        count: 1,
      );
      if (mounted && created.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Kartu ${created.first.cardNumber} otomatis ditambahkan (Template VIS-00)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
    final templateCtrl =
        TextEditingController(text: VisitorCardTemplate.defaultTemplate);
    final countCtrl = TextEditingController(text: '1');
    final manualCtrl = TextEditingController();
    var useTemplate = true;
    var count = 1;

    final result = await showDialog<({bool isTemplate, String value, int count})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final p = ctx.palette;
          final textTheme = Theme.of(ctx).textTheme;
          final parsedTemplate = VisitorCardTemplate.parse(templateCtrl.text);
          final previewCodes = parsedTemplate.nextCardNumbers(
            existingCards: widget.cards,
            count: count,
          );
          final previewText = previewCodes.length <= 6
              ? previewCodes.join(', ')
              : '${previewCodes.take(3).join(', ')} ... ${previewCodes.last}';

          void updateCount(int next) {
            final clamped = next.clamp(1, 50);
            setDialogState(() {
              count = clamped;
              countCtrl.text = '$clamped';
            });
          }

          return AlertDialog(
            title: const Text('Tambah Kartu VISITOR'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          showCheckmark: false,
                          selected: useTemplate,
                          label: const Text('Generate Otomatis (VIS-00)'),
                          onSelected: (_) =>
                              setDialogState(() => useTemplate = true),
                        ),
                        ChoiceChip(
                          showCheckmark: false,
                          selected: !useTemplate,
                          label: const Text('Input Manual'),
                          onSelected: (_) =>
                              setDialogState(() => useTemplate = false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (useTemplate) ...[
                      TextField(
                        controller: templateCtrl,
                        onChanged: (_) => setDialogState(() {}),
                        textCapitalization: TextCapitalization.characters,
                        style: AppTheme.mono(color: p.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Template nomor kartu',
                          hintText: 'VIS-00',
                          helperText:
                              'Gunakan "00" sebagai nomor urut otomatis (contoh: VIS-00)',
                          suffixIcon: IconButton(
                            onPressed: () {
                              templateCtrl.text =
                                  VisitorCardTemplate.defaultTemplate;
                              setDialogState(() {});
                            },
                            icon: const Icon(LucideIcons.rotateCcw, size: 15),
                            tooltip: 'Reset ke VIS-00',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Jumlah kartu yang di-generate',
                        style: textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [1, 5, 10, 20].map((preset) {
                          return ChoiceChip(
                            showCheckmark: false,
                            selected: count == preset,
                            label: Text('+$preset Kartu'),
                            onSelected: (_) => updateCount(preset),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: countCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (raw) {
                                final parsed = int.tryParse(raw.trim());
                                if (parsed != null) {
                                  setDialogState(
                                    () => count = parsed.clamp(1, 50),
                                  );
                                }
                              },
                              style: AppTheme.mono(
                                color: p.textPrimary,
                                fontSize: 13,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Jumlah (1 - 50)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: p.surfaceSubtle,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: count > 1
                                      ? () => updateCount(count - 1)
                                      : null,
                                  icon: const Icon(LucideIcons.minus, size: 15),
                                  tooltip: 'Kurangi',
                                ),
                                IconButton(
                                  onPressed: count < 50
                                      ? () => updateCount(count + 1)
                                      : null,
                                  icon: const Icon(LucideIcons.plus, size: 15),
                                  tooltip: 'Tambah',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.accentTint,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: p.accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Otomatis melanjutkan kartu yang sudah ada (${widget.cards.length} kartu):',
                              style: textTheme.labelSmall?.copyWith(
                                color: p.accentInk,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              previewText,
                              style: AppTheme.mono(
                                color: p.accentInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: manualCtrl,
                        autofocus: true,
                        textCapitalization: TextCapitalization.characters,
                        style: AppTheme.mono(color: p.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Nomor kartu khusus',
                          hintText: 'Contoh: $_nextDefaultCardCode atau VIP-01',
                        ),
                        onSubmitted: (val) => Navigator.of(ctx).pop((
                          isTemplate: false,
                          value: val,
                          count: 1,
                        )),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Batal'),
              ),
              FilledButton.icon(
                onPressed: () {
                  if (useTemplate) {
                    Navigator.of(ctx).pop((
                      isTemplate: true,
                      value: templateCtrl.text,
                      count: count,
                    ));
                  } else {
                    Navigator.of(ctx).pop((
                      isTemplate: false,
                      value: manualCtrl.text,
                      count: 1,
                    ));
                  }
                },
                icon: Icon(
                  useTemplate ? LucideIcons.sparkles : LucideIcons.check,
                  size: 15,
                ),
                label: Text(
                  useTemplate
                      ? (count == 1
                          ? 'Generate ${previewCodes.first}'
                          : 'Generate $count Kartu')
                      : 'Simpan',
                ),
              ),
            ],
          );
        },
      ),
    );
    templateCtrl.dispose();
    countCtrl.dispose();
    manualCtrl.dispose();

    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (result.isTemplate) {
        final created = await widget.services.visitorCardRepository
            .generateCardsFromTemplate(
          template: result.value,
          count: result.count,
        );
        if (mounted && created.isNotEmpty) {
          final summary = created.length == 1
              ? 'Kartu ${created.first.cardNumber} berhasil di-generate'
              : '${created.length} kartu (${created.first.cardNumber} s/d ${created.last.cardNumber}) berhasil di-generate';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(summary)),
          );
        }
      } else if (result.value.trim().isNotEmpty) {
        await widget.services.visitorCardRepository.addCard(result.value);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('Kartu ${result.value.trim().toUpperCase()} ditambahkan'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
          OutlinedButton.icon(
            onPressed: _busy ? null : _quickGenerateNextCard,
            icon: const Icon(LucideIcons.sparkles, size: 16),
            label: Text('Generate $_nextDefaultCardCode'),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : _addCardDialog,
            icon: const Icon(LucideIcons.plus, size: 16),
            label: const Text('Tambah Kartu (VIS-00)'),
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: VisitorCardBadge(
                                  cardNumber: card.cardNumber,
                                  tone: tone,
                                ),
                              ),
                              const SizedBox(width: 6),
                              StatusLabel(
                                label: card.status.label,
                                tone: tone,
                              ),
                            ],
                          ),
                          const Spacer(),
                          Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                card.cardNumber,
                                style: AppTheme.mono(
                                  color: numColor,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w600,
                                ),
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
