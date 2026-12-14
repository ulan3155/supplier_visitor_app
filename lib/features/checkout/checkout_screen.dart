import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visit.dart';
import '../../widgets/card_number_checkout_dialog.dart';
import '../../widgets/checkout_confirm_dialog.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visit_detail_sheet.dart';
import '../../widgets/visitor_card_badge.dart';

enum _CheckOutFilter { all, reguler, instansi, darurat, overstay }

/// Dedicated Check-Out workstation screen:
/// - Instant QR Scan Check-Out
/// - Search by card code, visitor name, instansi, PIC, or vehicle plate
/// - Category & Overstay filters
/// - 1-tap Check-Out with multi-card return verification + departure notes
/// - Today's completed Check-Out log
class CheckOutScreen extends StatefulWidget {
  const CheckOutScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.visits,
    required this.settings,
  });

  final AppServices services;
  final AppUser currentUser;
  final List<Visit> visits;
  final PosSettings settings;

  @override
  State<CheckOutScreen> createState() => _CheckOutScreenState();
}

class _CheckOutScreenState extends State<CheckOutScreen> {
  Timer? _clockTimer;
  String _query = '';
  _CheckOutFilter _filter = _CheckOutFilter.all;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkOutByCardNumber(List<Visit> activeVisits) async {
    final selected = await CardNumberCheckoutDialog.show(
      context,
      activeVisits: activeVisits,
      title: 'Check-Out Nomor Kartu VISITOR',
      subtitle:
          'Pilih nomor kartu VISITOR tamu atau ketik nomornya untuk memproses pengembalian.',
    );
    if (selected == null || !mounted) return;

    try {
      final activeVisit = await widget.services.visitRepository
          .findActiveVisitByCardCode(selected);
      if (!mounted) return;
      if (activeVisit == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak ditemukan tamu aktif dengan kartu $selected'),
          ),
        );
        return;
      }
      await _processCheckOut(activeVisit);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memproses nomor kartu: $e')),
        );
      }
    }
  }

  Future<void> _processCheckOut(Visit visit) async {
    final result = await CheckOutConfirmDialog.show(
      context,
      visit: visit,
      overstayHours: widget.settings.overstayHours,
    );
    if (!result.confirmed || !mounted) return;

    try {
      await widget.services.visitRepository.checkOut(
        visit: visit,
        officer: widget.currentUser,
        checkOutNotes: result.notes,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              visit.hasVisitorCard
                  ? 'Check-Out selesai · Kartu ${visit.allCardsSummary} kembali tersedia'
                  : 'Check-Out ${visit.displayPrimaryTitle} tercatat selesai',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyelesaikan Check-Out: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final overstayHours = widget.settings.overstayHours;

    final activeVisits = widget.visits.where((v) => v.isActive).toList()
      ..sort((a, b) {
        final oa = a.isOverstay(overstayHours, now) ? 0 : 1;
        final ob = b.isOverstay(overstayHours, now) ? 0 : 1;
        if (oa != ob) return oa.compareTo(ob);
        return a.checkInAt.compareTo(b.checkInAt);
      });

    final completedToday = widget.visits
        .where(
          (v) =>
              !v.isActive &&
              v.checkOutAt != null &&
              DateFormatters.isSameDay(v.checkOutAt!, now),
        )
        .toList();

    final filteredActive = activeVisits.where((v) {
      final matchesFilter = switch (_filter) {
        _CheckOutFilter.all => true,
        _CheckOutFilter.reguler => v.visitCategory == VisitCategory.reguler,
        _CheckOutFilter.instansi => v.visitCategory == VisitCategory.instansi,
        _CheckOutFilter.darurat => v.visitCategory == VisitCategory.darurat,
        _CheckOutFilter.overstay => v.isOverstay(overstayHours, now),
      };
      if (!matchesFilter) return false;

      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return v.displayCardTag.toLowerCase().contains(q) ||
            v.allCardsSummary.toLowerCase().contains(q) ||
            v.visitorName.toLowerCase().contains(q) ||
            v.companyName.toLowerCase().contains(q) ||
            v.hostTarget.toLowerCase().contains(q) ||
            v.vehiclePlate.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final totalCardsOut = activeVisits.fold<int>(
      0,
      (sum, v) => sum + v.allCardIds.length,
    );

    return PosPageLayout(
      title: 'Check-Out Tamu',
      subtitle:
          '${activeVisits.length} kunjungan aktif · $totalCardsOut kartu VISITOR di area · ${completedToday.length} selesai hari ini',
      actions: [
        FilledButton.icon(
          onPressed: () => _checkOutByCardNumber(activeVisits),
          icon: const Icon(LucideIcons.hash, size: 16),
          label: const Text('Check-Out Nomor Kartu'),
        ),
      ],
      children: [

              // Search & Filter Bar
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 560;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: compact ? double.infinity : 300,
                        child: TextField(
                          onChanged: (v) => setState(() => _query = v),
                          decoration: const InputDecoration(
                            hintText:
                                'Cari no. kartu VIS-01, nama, instansi, PIC',
                            prefixIcon: Icon(LucideIcons.search, size: 16),
                          ),
                        ),
                      ),
                      _chip(
                        'Semua (${activeVisits.length})',
                        _CheckOutFilter.all,
                      ),
                      _chip('Reguler', _CheckOutFilter.reguler),
                      _chip('Instansi', _CheckOutFilter.instansi),
                      _chip('Darurat', _CheckOutFilter.darurat),
                      _chip('Overstay', _CheckOutFilter.overstay),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              if (filteredActive.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 44,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.checkCheck, size: 26, color: p.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        activeVisits.isEmpty
                            ? 'Semua tamu sudah Check-Out'
                            : 'Tidak ada tamu aktif yang cocok dengan filter',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Gunakan tombol Check-Out Nomor Kartu saat tamu mengembalikan kartu VISITOR.',
                        style: textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1120
                        ? 3
                        : constraints.maxWidth >= 620
                            ? 2
                            : 1;
                    const gap = 16.0;
                    final cardWidth =
                        (constraints.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: filteredActive.map((v) {
                        final overstay = v.isOverstay(overstayHours, now);
                        final isDarurat =
                            v.visitCategory == VisitCategory.darurat;
                        final tone = (overstay || isDarurat)
                            ? BadgeTone.overstay
                            : (v.hasVisitorCard
                                ? BadgeTone.active
                                : BadgeTone.neutral);

                        return SizedBox(
                          width: cardWidth,
                          child: InkWell(
                            onTap: () => VisitDetailSheet.show(
                              context,
                              visit: v,
                              currentUser: widget.currentUser,
                              services: widget.services,
                              overstayHours: overstayHours,
                            ),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusCard),
                                border: Border.all(
                                  color: (overstay || isDarurat)
                                      ? p.danger.withValues(alpha: 0.45)
                                      : p.border,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      VisitorCardBadge(
                                        cardNumber: v.displayCardTag,
                                        tone: tone,
                                        large: true,
                                      ),
                                      const Spacer(),
                                      StatusLabel(
                                        label: overstay
                                            ? 'Overstay (> ${overstayHours}j)'
                                            : v.visitCategory.label,
                                        tone: tone,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    v.displayPrimaryTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    v.displaySecondarySubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: p.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Tujuan: ${v.hostTarget} · ${v.visitPurpose}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: p.textPrimary,
                                          ),
                                        ),
                                        if (v.allCardNumbers.length > 1) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            'Kartu: ${v.allCardsSummary}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.mono(
                                              color: p.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Masuk ${DateFormatters.time(v.checkInAt)} · ${DateFormatters.duration(v.elapsedDuration(now))}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.mono(
                                            color: overstay
                                                ? p.danger
                                                : p.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FilledButton.icon(
                                        onPressed: () => _processCheckOut(v),
                                        icon: const Icon(
                                          LucideIcons.logOut,
                                          size: 15,
                                        ),
                                        label: const Text('Check-Out'),
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 36),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                        ),
                                      ),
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

              // Completed Check-Outs today
              if (completedToday.isNotEmpty) ...[
                const SizedBox(height: 28),
                Text(
                  'Sudah Check-Out hari ini (${completedToday.length})',
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: completedToday.take(8).length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final v = completedToday[index];
                      final subText =
                          'Masuk ${DateFormatters.time(v.checkInAt)} · Keluar ${v.checkOutAt != null ? DateFormatters.time(v.checkOutAt!) : '-'} · Durasi ${DateFormatters.duration(v.elapsedDuration())}${v.checkOutNotes.isNotEmpty ? ' · ${v.checkOutNotes}' : ''}';
                      return InkWell(
                        onTap: () => VisitDetailSheet.show(
                          context,
                          visit: v,
                          currentUser: widget.currentUser,
                          services: widget.services,
                          overstayHours: overstayHours,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: LayoutBuilder(
                            builder: (context, rowConstraints) {
                              if (rowConstraints.maxWidth < 520) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        VisitorCardBadge(
                                          cardNumber: v.displayCardTag,
                                          tone: BadgeTone.completed,
                                        ),
                                        const Spacer(),
                                        const StatusLabel(
                                          label: 'Selesai',
                                          tone: BadgeTone.completed,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      v.displayPrimaryTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  VisitorCardBadge(
                                    cardNumber: v.displayCardTag,
                                    tone: BadgeTone.completed,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          v.displayPrimaryTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          subText,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const StatusLabel(
                                    label: 'Selesai',
                                    tone: BadgeTone.completed,
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
      ],
    );
  }

  Widget _chip(String label, _CheckOutFilter value) {
    return ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}
