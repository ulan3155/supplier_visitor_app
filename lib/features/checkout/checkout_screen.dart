import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visit.dart';
import '../../widgets/checkout_confirm_dialog.dart';
import '../../widgets/qr_scanner_dialog.dart';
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

  Future<void> _scanQrCheckOut() async {
    final scanned = await QrScannerDialog.show(
      context,
      title: 'Scan QR Kartu VISITOR untuk Check-Out',
      subtitle:
          'Scan salah satu kartu VISITOR tamu atau rombongan untuk memproses pengembalian.',
    );
    if (scanned == null || !mounted) return;

    try {
      final activeVisit = await widget.services.visitRepository
          .findActiveVisitByCardCode(scanned);
      if (!mounted) return;
      if (activeVisit == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak ditemukan tamu aktif dengan kartu $scanned'),
          ),
        );
        return;
      }
      await _processCheckOut(activeVisit, fromQrScan: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memproses scan QR: $e')),
        );
      }
    }
  }

  Future<void> _processCheckOut(
    Visit visit, {
    bool fromQrScan = false,
  }) async {
    final result = await CheckOutConfirmDialog.show(
      context,
      visit: visit,
      overstayHours: widget.settings.overstayHours,
      fromQrScan: fromQrScan,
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header + Scan QR primary CTA
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Check-Out Tamu', style: textTheme.headlineMedium),
                      const SizedBox(height: 4),
                      Text(
                        '${activeVisits.length} kunjungan aktif · $totalCardsOut kartu VISITOR di area · ${completedToday.length} selesai hari ini',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                  FilledButton.icon(
                    onPressed: _scanQrCheckOut,
                    icon: const Icon(LucideIcons.scanLine, size: 16),
                    label: const Text('Scan QR Check-Out'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Search & Filter Bar
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 300,
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: 'Cari no. kartu VIS-01, nama, instansi, PIC',
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                      ),
                    ),
                  ),
                  _chip('Semua (${activeVisits.length})', _CheckOutFilter.all),
                  _chip('Reguler', _CheckOutFilter.reguler),
                  _chip('Instansi', _CheckOutFilter.instansi),
                  _chip('Darurat', _CheckOutFilter.darurat),
                  _chip('Overstay', _CheckOutFilter.overstay),
                ],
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
                        'Gunakan tombol Scan QR Check-Out saat tamu mengembalikan kartu VISITOR.',
                        style: textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredActive.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final v = filteredActive[index];
                      final overstay = v.isOverstay(overstayHours, now);
                      final isDarurat = v.visitCategory == VisitCategory.darurat;
                      final tone = (overstay || isDarurat)
                          ? BadgeTone.overstay
                          : (v.hasVisitorCard
                              ? BadgeTone.active
                              : BadgeTone.neutral);

                      return InkWell(
                        onTap: () => VisitDetailSheet.show(
                          context,
                          visit: v,
                          currentUser: widget.currentUser,
                          services: widget.services,
                          overstayHours: overstayHours,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: LayoutBuilder(
                            builder: (ctx, c) {
                              final compact = c.maxWidth < 680;
                              final info = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      VisitorCardBadge(
                                        cardNumber: v.displayCardTag,
                                        tone: tone,
                                      ),
                                      StatusLabel(
                                        label: overstay
                                            ? 'Overstay (> ${overstayHours}j)'
                                            : v.visitCategory.label,
                                        tone: tone,
                                      ),
                                      Text(
                                        'Masuk ${DateFormatters.time(v.checkInAt)} · ${DateFormatters.duration(v.elapsedDuration(now))}',
                                        style: AppTheme.mono(
                                          color: overstay
                                              ? p.danger
                                              : p.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    v.displayPrimaryTitle,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    v.displaySecondarySubtitle,
                                    style: textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tujuan: ${v.hostTarget} · ${v.visitPurpose}${v.allCardNumbers.length > 1 ? ' · Kartu: ${v.allCardsSummary}' : ''}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ],
                              );

                              final actionButton = FilledButton.icon(
                                onPressed: () => _processCheckOut(v),
                                icon: const Icon(LucideIcons.logOut, size: 15),
                                label: const Text('Check-Out'),
                              );

                              if (compact) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    info,
                                    const SizedBox(height: 12),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: actionButton,
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: info),
                                  const SizedBox(width: 16),
                                  actionButton,
                                ],
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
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
                      return ListTile(
                        onTap: () => VisitDetailSheet.show(
                          context,
                          visit: v,
                          currentUser: widget.currentUser,
                          services: widget.services,
                          overstayHours: overstayHours,
                        ),
                        leading: VisitorCardBadge(
                          cardNumber: v.displayCardTag,
                          tone: BadgeTone.completed,
                        ),
                        title: Text(
                          v.displayPrimaryTitle,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          'Masuk ${DateFormatters.time(v.checkInAt)} · Keluar ${v.checkOutAt != null ? DateFormatters.time(v.checkOutAt!) : '-'} · Durasi ${DateFormatters.duration(v.elapsedDuration())}${v.checkOutNotes.isNotEmpty ? ' · ${v.checkOutNotes}' : ''}',
                          style: textTheme.bodySmall,
                        ),
                        trailing: const StatusLabel(
                          label: 'Selesai',
                          tone: BadgeTone.completed,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, _CheckOutFilter value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}
