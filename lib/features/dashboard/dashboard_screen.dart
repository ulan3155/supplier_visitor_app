import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/suspicious_report.dart';
import '../../models/visit.dart';
import '../../models/visitor_card.dart';
import '../../widgets/active_visit_card.dart';
import '../../widgets/card_number_checkout_dialog.dart';
import '../../widgets/checkout_confirm_dialog.dart';
import '../../widgets/polri_report_dialog.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/suspicious_report_sheet.dart';
import '../../widgets/visit_detail_sheet.dart';
import '../../widgets/visitor_card_badge.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.visits,
    required this.cards,
    required this.settings,
    required this.onOpenCheckIn,
    required this.onOpenCards,
  });

  final AppServices services;
  final AppUser currentUser;
  final List<Visit> visits;
  final List<VisitorCard> cards;
  final PosSettings settings;
  final VoidCallback onOpenCheckIn;
  final VoidCallback onOpenCards;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Timer? _clockTimer;
  String _search = '';
  late final Stream<List<SuspiciousReport>> _suspiciousStream;

  @override
  void initState() {
    super.initState();
    _suspiciousStream =
        widget.services.suspiciousReportRepository.watchReports(limit: 10);
    // Refresh live elapsed durations every 30 seconds.
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleCardNumberCheckOut(List<Visit> activeVisits) async {
    final selectedCard = await CardNumberCheckoutDialog.show(
      context,
      activeVisits: activeVisits,
      title: 'Check-Out Nomor Kartu',
      subtitle:
          'Pilih nomor kartu VISITOR yang dikembalikan atau ketik nomornya secara manual.',
    );
    if (selectedCard == null || !mounted) return;

    try {
      final activeVisit = await widget.services.visitRepository
          .findActiveVisitByCardCode(selectedCard);
      if (!mounted) return;

      if (activeVisit == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tidak ada kunjungan aktif dengan kartu $selectedCard',
            ),
          ),
        );
        return;
      }

      await _confirmAndCheckOut(activeVisit);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memproses nomor kartu: $e')),
        );
      }
    }
  }

  Future<void> _confirmAndCheckOut(Visit visit) async {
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
                  : 'Log ${visit.visitCategory.label} (${visit.displayPrimaryTitle}) ditandai selesai',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal update status selesai: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();

    final todayVisits = widget.visits
        .where((v) => DateFormatters.isSameDay(v.checkInAt, now))
        .toList();
    final activeVisits = widget.visits.where((v) => v.isActive).toList()
      ..sort((a, b) {
        final oa = a.isOverstay(widget.settings.overstayHours, now) ? 0 : 1;
        final ob = b.isOverstay(widget.settings.overstayHours, now) ? 0 : 1;
        if (oa != ob) return oa.compareTo(ob);
        return a.checkInAt.compareTo(b.checkInAt);
      });
    final completedToday = todayVisits.where((v) => !v.isActive).length;
    final overstayCount = activeVisits
        .where((v) => v.isOverstay(widget.settings.overstayHours, now))
        .length;
    final availableCards = widget.cards.where((c) => c.isAvailable).length;

    final filteredActive = activeVisits.where((v) {
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return v.displayCardTag.toLowerCase().contains(q) ||
          v.allCardsSummary.toLowerCase().contains(q) ||
          v.visitorName.toLowerCase().contains(q) ||
          v.companyName.toLowerCase().contains(q) ||
          v.visitPurpose.toLowerCase().contains(q) ||
          v.hostTarget.toLowerCase().contains(q) ||
          v.escortName.toLowerCase().contains(q) ||
          v.vehiclePlate.toLowerCase().contains(q);
    }).toList();

    return PosPageLayout(
      title: 'Dashboard',
      subtitle:
          '${DateFormatters.dayHeading(now)} · ${widget.settings.siteLocation}',
      actions: [
        OutlinedButton.icon(
          onPressed: () => _handleCardNumberCheckOut(activeVisits),
          icon: const Icon(LucideIcons.hash, size: 16),
          label: const Text('Check-Out Nomor Kartu'),
        ),
        FilledButton.icon(
          onPressed: widget.onOpenCheckIn,
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text('Tambah Kunjungan'),
        ),
      ],
      children: [

              // Empty master cards notice
              if (widget.cards.isEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.warningTint,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.warning.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.creditCard, size: 18, color: p.accentInk),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Master Kartu VISITOR belum diinisialisasi. Buat daftar VIS-01 s/d VIS-20 sebelum check-in.',
                              style: textTheme.bodyMedium
                                  ?.copyWith(color: p.accentInk),
                            ),
                            if (widget.currentUser.isAdmin) ...[
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: widget.onOpenCards,
                                child: const Text('Buka Master Kartu'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // 4 compact operational stat cards
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 900
                      ? 4
                      : constraints.maxWidth >= 520
                          ? 2
                          : 2;
                  const gap = 12.0;
                  final tileWidth =
                      (constraints.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      SizedBox(
                        width: tileWidth,
                        child: _StatCard(
                          label: 'Kartu dipinjam',
                          value: '${activeVisits.length}',
                          meta: '$availableCards dari ${widget.cards.length} kartu tersedia',
                          valueColor: activeVisits.isNotEmpty
                              ? p.accentInk
                              : p.textPrimary,
                        ),
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _StatCard(
                          label: 'Kunjungan hari ini',
                          value: '${todayVisits.length}',
                          meta: '$completedToday selesai hari ini',
                        ),
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _StatCard(
                          label: 'Overstay',
                          value: '$overstayCount',
                          meta: 'Batas > ${widget.settings.overstayHours} jam atau beda hari',
                          valueColor: overstayCount > 0 ? p.danger : p.textPrimary,
                          highlightDanger: overstayCount > 0,
                        ),
                      ),
                      SizedBox(
                        width: tileWidth,
                        child: _StatCard(
                          label: 'Total tercatat',
                          value: '${widget.visits.length}',
                          meta: 'Log kunjungan tersinkronisasi',
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),

              // Active Visits Section Header + inline search
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 640;
                  final titleBlock = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Kartu VISITOR aktif', style: textTheme.titleLarge),
                      const SizedBox(width: 8),
                      Text(
                        '${activeVisits.length}',
                        style: AppTheme.mono(color: p.textMuted, fontSize: 13),
                      ),
                    ],
                  );
                  final searchBox = SizedBox(
                    width: compact ? double.infinity : 280,
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(
                        hintText: 'Cari kartu, pengunjung, instansi, plat',
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                      ),
                    ),
                  );

                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleBlock,
                        const SizedBox(height: 12),
                        searchBox,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      titleBlock,
                      const Spacer(),
                      searchBox,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // Active cards grid
              if (filteredActive.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 40,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.checkCheck, size: 24, color: p.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        _search.isNotEmpty
                            ? 'Tidak ada kunjungan aktif yang cocok dengan "$_search"'
                            : 'Tidak ada kartu VISITOR yang sedang dipinjam',
                        style: textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Catat kedatangan pengunjung baru saat melapor ke pos security.',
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
                      children: filteredActive.map((visit) {
                        return SizedBox(
                          width: cardWidth,
                          child: ActiveVisitCard(
                            visit: visit,
                            overstayHours: widget.settings.overstayHours,
                            onCheckOut: () => _confirmAndCheckOut(visit),
                            onTapDetail: () => VisitDetailSheet.show(
                              context,
                              visit: visit,
                              currentUser: widget.currentUser,
                              services: widget.services,
                              overstayHours: widget.settings.overstayHours,
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

              // Tinjau Tamu / Laporan Curiga section
              StreamBuilder<List<SuspiciousReport>>(
                stream: _suspiciousStream,
                builder: (context, snap) {
                  final reports = snap.data ?? const <SuspiciousReport>[];
                  if (reports.isEmpty) return const SizedBox.shrink();
                  final openCount = reports.where((r) => r.isOpen).length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldAlert,
                            size: 18,
                            color: p.danger,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Tinjau Tamu / Laporan Curiga',
                              style: textTheme.titleLarge,
                            ),
                          ),
                          if (openCount > 0)
                            StatusLabel(
                              label: '$openCount perlu tinjauan',
                              tone: BadgeTone.overstay,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusCard),
                          border: Border.all(
                            color: openCount > 0
                                ? p.danger.withValues(alpha: 0.35)
                                : p.border,
                          ),
                        ),
                        child: Column(
                          children:
                              reports.take(5).toList().asMap().entries.map((entry) {
                            final idx = entry.key;
                            final r = entry.value;
                            final rTone = switch (r.status) {
                              SuspiciousReportStatus.terbuka =>
                                BadgeTone.overstay,
                              SuspiciousReportStatus.ditinjau =>
                                BadgeTone.active,
                              SuspiciousReportStatus.selesai =>
                                BadgeTone.completed,
                            };
                                return Column(
                                  children: [
                                    if (idx > 0) const Divider(),
                                    InkWell(
                                      onTap: () => SuspiciousReportSheet.show(
                                        context,
                                        report: r,
                                        currentUser: widget.currentUser,
                                        services: widget.services,
                                        settings: widget.settings,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: LayoutBuilder(
                                          builder: (context, rowConstraints) {
                                            final titleText =
                                                '${r.visitorName}${r.companyName.isNotEmpty ? ' (${r.companyName})' : ''} — ${r.suspicionReason}';
                                            final subText =
                                                '${DateFormatters.dateTime(r.createdAt)} · Pelapor: ${r.reportedByName}';
                                            if (rowConstraints.maxWidth < 520) {
                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      VisitorCardBadge(
                                                        cardNumber: r.idLabel,
                                                        tone: rTone,
                                                      ),
                                                      const Spacer(),
                                                      StatusLabel(
                                                        label: r.status.label,
                                                        tone: rTone,
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Text(
                                                    titleText,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.bodyMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    subText,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.bodySmall,
                                                  ),
                                                  const SizedBox(height: 8),
                                                  OutlinedButton.icon(
                                                    onPressed: () =>
                                                        PolriReportDialog.show(
                                                      context,
                                                      report: r,
                                                      currentUser:
                                                          widget.currentUser,
                                                      services: widget.services,
                                                      settings: widget.settings,
                                                    ),
                                                    icon: Icon(
                                                      LucideIcons.shieldAlert,
                                                      size: 14,
                                                      color: p.danger,
                                                    ),
                                                    label: Text(
                                                      'Laporan POLRI',
                                                      style: TextStyle(
                                                        color: p.danger,
                                                      ),
                                                    ),
                                                    style: OutlinedButton
                                                        .styleFrom(
                                                      minimumSize:
                                                          const Size(0, 32),
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 10,
                                                        vertical: 4,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );
                                            }
                                            return Row(
                                              children: [
                                                VisitorCardBadge(
                                                  cardNumber: r.idLabel,
                                                  tone: rTone,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        titleText,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .bodyMedium
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        subText,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            textTheme.bodySmall,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                StatusLabel(
                                                  label: r.status.label,
                                                  tone: rTone,
                                                ),
                                                const SizedBox(width: 8),
                                                OutlinedButton.icon(
                                                  onPressed: () =>
                                                      PolriReportDialog.show(
                                                    context,
                                                    report: r,
                                                    currentUser:
                                                        widget.currentUser,
                                                    services: widget.services,
                                                    settings: widget.settings,
                                                  ),
                                                  icon: Icon(
                                                    LucideIcons.shieldAlert,
                                                    size: 14,
                                                    color: p.danger,
                                                  ),
                                                  label: Text(
                                                    'Laporan POLRI',
                                                    style: TextStyle(
                                                      color: p.danger,
                                                    ),
                                                  ),
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                    minimumSize:
                                                        const Size(0, 32),
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                          }).toList(),
                        ),
                      ),
                    ],
                  );
                },
              ),

              // Recent completed today strip
              if (todayVisits.where((v) => !v.isActive).isNotEmpty) ...[
                const SizedBox(height: 32),
                Text('Baru selesai hari ini', style: textTheme.titleLarge),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: todayVisits
                        .where((v) => !v.isActive)
                        .take(5)
                        .toList()
                        .asMap()
                        .entries
                        .map((entry) {
                      final idx = entry.key;
                      final v = entry.value;
                      final completedTitle =
                          '${v.visitorName}${v.companyName.isNotEmpty ? ' (${v.companyName})' : ''} — ${v.visitPurpose}';
                      final completedSub =
                          'Masuk ${DateFormatters.time(v.checkInAt)} · Keluar ${v.checkOutAt != null ? DateFormatters.time(v.checkOutAt!) : '-'}';
                      return Column(
                        children: [
                          if (idx > 0) const Divider(),
                          InkWell(
                            onTap: () => VisitDetailSheet.show(
                              context,
                              visit: v,
                              currentUser: widget.currentUser,
                              services: widget.services,
                              overstayHours: widget.settings.overstayHours,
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                          completedTitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          completedSub,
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
                                              completedTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              completedSub,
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
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.meta,
    this.valueColor,
    this.highlightDanger = false,
  });

  final String label;
  final String value;
  final String meta;
  final Color? valueColor;
  final bool highlightDanger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < 480;
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: highlightDanger ? p.danger.withValues(alpha: 0.4) : p.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.labelMedium),
          const SizedBox(height: 8),
          Text(
            value,
            style: AppTheme.mono(
              color: valueColor ?? p.textPrimary,
              fontSize: compact ? 24 : 28,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            meta,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
