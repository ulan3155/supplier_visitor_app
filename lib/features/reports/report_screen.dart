import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/suspicious_report.dart';
import '../../models/visit.dart';
import '../../repositories/image_storage_repository.dart';
import '../../services/pdf_report_service.dart';
import '../../widgets/evidence_photo_viewer.dart';
import '../../widgets/polri_report_dialog.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/suspicious_report_sheet.dart';
import '../../widgets/visitor_card_badge.dart';

enum _ReportTab { laporan, arsip, polri }

enum _ArchiveMediaKind { fotoWajah, suratTugas, laporanCuriga }

class _ArchiveMediaItem {
  const _ArchiveMediaItem({
    required this.kind,
    required this.label,
    required this.path,
    required this.fileName,
    required this.visitorName,
    required this.companyName,
    required this.cardTag,
    required this.timestamp,
    this.isDanger = false,
  });

  final _ArchiveMediaKind kind;
  final String label;
  final String path;
  final String fileName;
  final String visitorName;
  final String companyName;
  final String cardTag;
  final DateTime timestamp;
  final bool isDanger;
}

class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.settings,
  });

  final AppServices services;
  final AppUser currentUser;
  final PosSettings settings;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  _ReportTab _activeTab = _ReportTab.laporan;
  String _statusFilter = 'all';
  String _mediaFilter = 'all';
  final _archiveSearchCtrl = TextEditingController();

  bool _loading = true;
  bool _exporting = false;
  String? _loadError;
  List<Visit> _rangeVisits = const [];
  List<SuspiciousReport> _suspiciousReports = const [];
  StreamSubscription<List<SuspiciousReport>>? _suspiciousSub;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = DateTime(now.year, now.month, now.day);
    _suspiciousSub = widget.services.suspiciousReportRepository
        .watchReports(limit: 100)
        .listen(
      (reports) {
        if (mounted) setState(() => _suspiciousReports = reports);
      },
      onError: (_) {},
    );
    _loadRange();
  }

  @override
  void dispose() {
    _suspiciousSub?.cancel();
    _archiveSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRange() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final fetched = await widget.services.visitRepository
          .fetchVisitsByDateRange(start: _startDate, end: _endDate);
      if (!mounted) return;
      setState(() {
        _rangeVisits = fetched;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _applyPreset(int daysBack) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _startDate = today.subtract(Duration(days: daysBack));
      _endDate = today;
    });
    _loadRange();
  }

  void _applyThisMonth() {
    final now = DateTime.now();
    setState(() {
      _startDate = DateTime(now.year, now.month, 1);
      _endDate = DateTime(now.year, now.month, now.day);
    });
    _loadRange();
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _loadRange();
    }
  }

  List<Visit> get _filteredVisits {
    return _rangeVisits.where((v) {
      if (_statusFilter == 'dipinjam' && !v.isActive) return false;
      if (_statusFilter == 'selesai' && v.isActive) return false;
      if (_statusFilter == 'khusus' &&
          v.visitCategory == VisitCategory.reguler) {
        return false;
      }
      return true;
    }).toList();
  }

  List<_ArchiveMediaItem> get _allArchiveItems {
    final items = <_ArchiveMediaItem>[];
    final startBoundary =
        DateTime(_startDate.year, _startDate.month, _startDate.day);
    final endBoundary = DateTime(
      _endDate.year,
      _endDate.month,
      _endDate.day,
      23,
      59,
      59,
      999,
    );

    for (final v in _rangeVisits) {
      final dateTag =
          DateFormatters.dateShort(v.checkInAt).replaceAll('/', '-');
      if (v.facePhotoPath != null && v.facePhotoPath!.trim().isNotEmpty) {
        items.add(
          _ArchiveMediaItem(
            kind: _ArchiveMediaKind.fotoWajah,
            label: 'Foto Wajah',
            path: v.facePhotoPath!,
            fileName: 'foto_wajah_${v.visitorName}_$dateTag.jpg',
            visitorName: v.visitorName,
            companyName: v.companyName,
            cardTag: v.displayCardTag,
            timestamp: v.checkInAt,
          ),
        );
      }
      if (v.assignmentLetterPhotoPath != null &&
          v.assignmentLetterPhotoPath!.trim().isNotEmpty) {
        final letterPath = v.assignmentLetterPhotoPath!;
        final isPdf = ImageStorageRepository.isPdfPath(letterPath);
        items.add(
          _ArchiveMediaItem(
            kind: _ArchiveMediaKind.suratTugas,
            label: isPdf ? 'Surat Tugas (PDF)' : 'Surat Tugas / Undangan',
            path: letterPath,
            fileName:
                'surat_tugas_${v.visitorName}_$dateTag.${isPdf ? 'pdf' : 'jpg'}',
            visitorName: v.visitorName,
            companyName: v.companyName,
            cardTag: v.displayCardTag,
            timestamp: v.checkInAt,
          ),
        );
      }
    }

    for (final r in _suspiciousReports) {
      if (r.createdAt.isBefore(startBoundary) ||
          r.createdAt.isAfter(endBoundary)) {
        continue;
      }
      final dateTag =
          DateFormatters.dateShort(r.createdAt).replaceAll('/', '-');
      if (r.idCardPhotoPath.trim().isNotEmpty) {
        items.add(
          _ArchiveMediaItem(
            kind: _ArchiveMediaKind.laporanCuriga,
            label: 'Foto ${r.idLabel} (Curiga)',
            path: r.idCardPhotoPath,
            fileName: 'curiga_id_${r.visitorName}_$dateTag.jpg',
            visitorName: r.visitorName,
            companyName: r.companyName,
            cardTag: 'CURIGA',
            timestamp: r.createdAt,
            isDanger: true,
          ),
        );
      }
      if (r.facePhotoPath != null && r.facePhotoPath!.trim().isNotEmpty) {
        items.add(
          _ArchiveMediaItem(
            kind: _ArchiveMediaKind.laporanCuriga,
            label: 'Foto Wajah (Curiga)',
            path: r.facePhotoPath!,
            fileName: 'curiga_wajah_${r.visitorName}_$dateTag.jpg',
            visitorName: r.visitorName,
            companyName: r.companyName,
            cardTag: 'CURIGA',
            timestamp: r.createdAt,
            isDanger: true,
          ),
        );
      }
    }

    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return items;
  }

  List<_ArchiveMediaItem> get _filteredArchiveItems {
    final query = _archiveSearchCtrl.text.trim().toLowerCase();
    return _allArchiveItems.where((item) {
      if (_mediaFilter == 'wajah' && item.kind != _ArchiveMediaKind.fotoWajah) {
        return false;
      }
      if (_mediaFilter == 'surat' &&
          item.kind != _ArchiveMediaKind.suratTugas) {
        return false;
      }
      if (_mediaFilter == 'curiga' &&
          item.kind != _ArchiveMediaKind.laporanCuriga) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystack =
            '${item.visitorName} ${item.companyName} ${item.cardTag} ${item.label}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _printOrExportPdf({required bool shareOnly}) async {
    setState(() => _exporting = true);
    try {
      final bytes = await PdfReportService.buildReceivingReport(
        visits: _filteredVisits,
        settings: widget.settings,
        startDate: _startDate,
        endDate: _endDate,
        generatedBy: widget.currentUser.name,
      );
      final fileName =
          'laporan_kunjungan_${DateFormatters.dateShort(_startDate).replaceAll('/', '-')}.pdf';
      if (shareOnly) {
        await Printing.sharePdf(bytes: bytes, filename: fileName);
      } else {
        await Printing.layoutPdf(
          name: fileName,
          onLayout: (_) async => bytes,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat laporan PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allMedia = _allArchiveItems;

    return PosPageLayout(
      title: 'Laporan Keamanan Kunjungan',
      subtitle:
          'Periode ${DateFormatters.date(_startDate)} s/d ${DateFormatters.date(_endDate)}',
      actions: [
        OutlinedButton.icon(
          onPressed: _exporting
              ? null
              : () => _printOrExportPdf(shareOnly: true),
          icon: const Icon(LucideIcons.download, size: 16),
          label: const Text('Export PDF'),
        ),
        FilledButton.icon(
          onPressed: _exporting
              ? null
              : () => _printOrExportPdf(shareOnly: false),
          icon: const Icon(LucideIcons.printer, size: 16),
          label: const Text('Cetak Laporan'),
        ),
      ],
      children: [
        // 2-Tab Switcher: Laporan Kunjungan | Arsip Foto & Surat
        _buildTabSwitcher(context, mediaCount: allMedia.length),
        const SizedBox(height: 16),

        // Shared date presets toolbar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              onPressed: () => _applyPreset(0),
              child: const Text('Hari ini'),
            ),
            OutlinedButton(
              onPressed: () => _applyPreset(6),
              child: const Text('7 hari'),
            ),
            OutlinedButton(
              onPressed: _applyThisMonth,
              child: const Text('Bulan ini'),
            ),
            OutlinedButton.icon(
              onPressed: _pickDateRange,
              icon: const Icon(LucideIcons.calendarRange, size: 15),
              label: const Text('Pilih rentang'),
            ),
            if (_activeTab == _ReportTab.laporan) ...[
              const SizedBox(width: 8),
              ChoiceChip(
                showCheckmark: false,
                label: const Text('Semua status'),
                selected: _statusFilter == 'all',
                onSelected: (_) => setState(() => _statusFilter = 'all'),
              ),
              ChoiceChip(
                showCheckmark: false,
                label: const Text('Dipinjam'),
                selected: _statusFilter == 'dipinjam',
                onSelected: (_) => setState(() => _statusFilter = 'dipinjam'),
              ),
              ChoiceChip(
                showCheckmark: false,
                label: const Text('Selesai'),
                selected: _statusFilter == 'selesai',
                onSelected: (_) => setState(() => _statusFilter = 'selesai'),
              ),
              ChoiceChip(
                showCheckmark: false,
                label: const Text('Instansi / Darurat'),
                selected: _statusFilter == 'khusus',
                onSelected: (_) => setState(() => _statusFilter = 'khusus'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),

        if (_activeTab == _ReportTab.laporan)
          _buildVisitReportTable(context)
        else if (_activeTab == _ReportTab.arsip)
          _buildMediaArchiveSection(context, allMedia)
        else
          _buildSuspiciousPolriSection(context),
      ],
    );
  }

  Widget _buildTabSwitcher(BuildContext context, {required int mediaCount}) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final tabs = [
      (
        tab: _ReportTab.laporan,
        title: 'Laporan Kunjungan',
        subtitle: 'Rekap tabel, ringkasan, dan export PDF',
        icon: LucideIcons.fileSpreadsheet,
        badge: '${_rangeVisits.length}',
        isDanger: false,
      ),
      (
        tab: _ReportTab.arsip,
        title: 'Arsip Foto & Surat',
        subtitle: 'Preview & download foto wajah, surat tugas, curiga',
        icon: LucideIcons.images,
        badge: '$mediaCount',
        isDanger: false,
      ),
      (
        tab: _ReportTab.polri,
        title: 'Laporan Curiga (POLRI)',
        subtitle: 'Dokumen & teks siap kirim langsung ke POLRI / SPKT',
        icon: LucideIcons.shieldAlert,
        badge: '${_suspiciousReports.length}',
        isDanger: true,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 820
            ? 3
            : (constraints.maxWidth >= 540 ? 2 : 1);
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: tabs.map((item) {
            final selected = _activeTab == item.tab;
            final activeBg = item.isDanger ? p.dangerTint : p.accentTint;
            final activeBorder = item.isDanger ? p.danger : p.accent;
            final activeInk = item.isDanger ? p.danger : p.accentInk;
            final activeBadgeBg = item.isDanger ? p.danger : p.accent;
            final activeBadgeFg = item.isDanger ? Colors.white : p.accentOn;
            return SizedBox(
              width: width,
              child: InkWell(
                onTap: () => setState(() => _activeTab = item.tab),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected ? activeBg : p.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? activeBorder : p.border,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.icon,
                        size: 18,
                        color: selected ? activeInk : p.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: selected ? activeInk : p.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? activeBadgeBg : p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.badge,
                          style: AppTheme.mono(
                            color: selected ? activeBadgeFg : p.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildVisitReportTable(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final rows = _filteredVisits;
    final activeCount = rows.where((v) => v.isActive).length;
    final doneCount = rows.where((v) => !v.isActive).length;
    final overstayCount = rows
        .where((v) => v.isOverstay(widget.settings.overstayHours))
        .length;
    final compact = MediaQuery.sizeOf(context).width < 600;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 16 : 24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (compact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.settings.companyDisplayName,
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(widget.settings.siteLocation, style: textTheme.bodySmall),
                const SizedBox(height: 10),
                Text(
                  'Total: ${rows.length} kunjungan',
                  style: AppTheme.mono(
                    color: p.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Dipinjam $activeCount · Selesai $doneCount · Overstay $overstayCount',
                  style: textTheme.labelSmall,
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.settings.companyDisplayName,
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.settings.siteLocation,
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Total: ${rows.length} kunjungan',
                      style: AppTheme.mono(
                        color: p.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dipinjam $activeCount · Selesai $doneCount · Overstay $overstayCount',
                      style: textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 12),
          Container(height: 2, color: p.accent),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_loadError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Gagal memuat laporan: $_loadError',
                style: textTheme.bodyMedium?.copyWith(color: p.danger),
              ),
            )
          else if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  'Tidak ada data kunjungan pada periode ini',
                  style: textTheme.bodyMedium?.copyWith(color: p.textMuted),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, tableConstraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: tableConstraints.maxWidth,
                  ),
                  child: DataTable(
                    headingRowColor: WidgetStatePropertyAll(p.surfaceSubtle),
                    columnSpacing: 18,
                    horizontalMargin: 12,
                    columns: const [
                      DataColumn(label: Text('No')),
                      DataColumn(label: Text('Kartu')),
                      DataColumn(label: Text('Pengunjung / Instansi')),
                      DataColumn(label: Text('Keperluan')),
                      DataColumn(label: Text('Masuk')),
                      DataColumn(label: Text('Keluar')),
                      DataColumn(label: Text('Status')),
                    ],
                    rows: List.generate(rows.length, (i) {
                      final v = rows[i];
                      final overstay =
                          v.isOverstay(widget.settings.overstayHours);
                      final isDarurat =
                          v.visitCategory == VisitCategory.darurat;
                      final tone = !v.isActive
                          ? BadgeTone.completed
                          : (overstay || isDarurat)
                              ? BadgeTone.overstay
                              : (v.hasVisitorCard
                                  ? BadgeTone.active
                                  : BadgeTone.neutral);
                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              '${i + 1}',
                              style: AppTheme.mono(
                                color: p.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataCell(
                            VisitorCardBadge(
                              cardNumber: v.displayCardTag,
                              tone: tone,
                            ),
                          ),
                          DataCell(
                            Text(
                              v.companyName.isEmpty
                                  ? v.visitorName
                                  : '${v.visitorName} (${v.companyName})',
                            ),
                          ),
                          DataCell(
                            Text(
                              v.hostTarget.isEmpty
                                  ? v.visitPurpose
                                  : '${v.visitPurpose} · ${v.hostTarget}',
                            ),
                          ),
                          DataCell(
                            Text(
                              DateFormatters.dateTime(v.checkInAt),
                              style: AppTheme.mono(
                                color: p.textPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              v.checkOutAt != null
                                  ? DateFormatters.dateTime(v.checkOutAt!)
                                  : '-',
                              style: AppTheme.mono(
                                color: p.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataCell(
                            StatusLabel(
                              label: overstay
                                  ? 'Overstay'
                                  : v.activeStatusLabel,
                              tone: tone,
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMediaArchiveSection(
    BuildContext context,
    List<_ArchiveMediaItem> allMedia,
  ) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final filtered = _filteredArchiveItems;
    final wajahCount =
        allMedia.where((i) => i.kind == _ArchiveMediaKind.fotoWajah).length;
    final suratCount =
        allMedia.where((i) => i.kind == _ArchiveMediaKind.suratTugas).length;
    final curigaCount =
        allMedia.where((i) => i.kind == _ArchiveMediaKind.laporanCuriga).length;
    final compact = MediaQuery.sizeOf(context).width < 600;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 16 : 24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 680;
              final chips = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('Semua (${allMedia.length})'),
                    selected: _mediaFilter == 'all',
                    onSelected: (_) => setState(() => _mediaFilter = 'all'),
                  ),
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('Foto Wajah ($wajahCount)'),
                    selected: _mediaFilter == 'wajah',
                    onSelected: (_) => setState(() => _mediaFilter = 'wajah'),
                  ),
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('Surat Tugas ($suratCount)'),
                    selected: _mediaFilter == 'surat',
                    onSelected: (_) => setState(() => _mediaFilter = 'surat'),
                  ),
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('Laporan Curiga ($curigaCount)'),
                    selected: _mediaFilter == 'curiga',
                    onSelected: (_) => setState(() => _mediaFilter = 'curiga'),
                  ),
                ],
              );

              final searchField = SizedBox(
                width: narrow ? double.infinity : 260,
                child: TextField(
                  controller: _archiveSearchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama, instansi, kartu...',
                    prefixIcon: Icon(LucideIcons.search, size: 16),
                    isDense: true,
                  ),
                ),
              );

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    chips,
                    const SizedBox(height: 12),
                    searchField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: chips),
                  const SizedBox(width: 12),
                  searchField,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.images, size: 32, color: p.textMuted),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada foto atau surat tugas pada periode ini',
                      style: textTheme.bodyMedium?.copyWith(color: p.textMuted),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Coba ubah rentang tanggal ke 7 hari atau Bulan ini.',
                      style: textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final cols = w >= 1080
                    ? 4
                    : (w >= 760 ? 3 : (w >= 480 ? 2 : 1));
                const gap = 14.0;
                final cardWidth = (w - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: filtered
                      .map(
                        (item) => SizedBox(
                          width: cardWidth,
                          child: _ArchiveMediaCard(
                            item: item,
                            services: widget.services,
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSuspiciousPolriSection(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final end = DateTime(_endDate.year, _endDate.month, _endDate.day, 23, 59, 59);
    final inRange = _suspiciousReports.where((r) {
      final dt = r.createdAt.toLocal();
      return !dt.isBefore(start) && !dt.isAfter(end);
    }).toList();
    final displayed = inRange.isNotEmpty ? inRange : _suspiciousReports;
    final showingAllFallback = inRange.isEmpty && _suspiciousReports.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 16 : 24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.dangerTint,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.danger.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.shieldAlert, size: 18, color: p.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Setiap laporan tamu mencurigakan dapat langsung dicetak/diunduh menjadi PDF Laporan Resmi POLRI (sudah termasuk foto KTP/identitas & foto wajah) atau dikirim langsung via WhatsApp / Email ke Polsek, Polres, atau SPKT setempat. Call Center Darurat POLRI: 110.',
                    style: textTheme.bodySmall?.copyWith(color: p.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          if (showingAllFallback) ...[
            const SizedBox(height: 10),
            Text(
              'Tidak ada laporan curiga pada rentang tanggal ini — menampilkan seluruh ${_suspiciousReports.length} laporan tersimpan.',
              style: textTheme.labelSmall?.copyWith(color: p.textMuted),
            ),
          ],
          const SizedBox(height: 16),
          if (displayed.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.shieldCheck,
                      size: 28,
                      color: p.textMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada laporan orang mencurigakan',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Laporan dibuat otomatis saat petugas memilih "Tinjau Tamu" pada halaman Check-In.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: displayed.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final r = displayed[index];
                final tone = switch (r.status) {
                  SuspiciousReportStatus.terbuka => BadgeTone.overstay,
                  SuspiciousReportStatus.ditinjau => BadgeTone.active,
                  SuspiciousReportStatus.selesai => BadgeTone.completed,
                };
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: r.isOpen
                          ? p.danger.withValues(alpha: 0.35)
                          : p.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          VisitorCardBadge(
                            cardNumber: r.polriReferenceNumber,
                            tone: tone,
                          ),
                          StatusLabel(label: r.status.label, tone: tone),
                          Text(
                            '${DateFormatters.dateTime(r.createdAt)} WIB',
                            style: AppTheme.mono(
                              color: p.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${r.visitorName}${r.companyName.trim().isNotEmpty ? ' · ${r.companyName.trim()}' : ''}',
                        style: textTheme.titleSmall?.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Alasan: ${r.suspicionReason}',
                        style: textTheme.bodySmall?.copyWith(
                          color: p.danger,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Identitas: ${r.idLabel} · Kendaraan: ${r.vehicleSummary} · Pelapor: ${r.reportedByName}',
                        style: textTheme.labelSmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => PolriReportDialog.show(
                              context,
                              report: r,
                              currentUser: widget.currentUser,
                              services: widget.services,
                              settings: widget.settings,
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.danger,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 36),
                            ),
                            icon: const Icon(LucideIcons.shieldAlert, size: 15),
                            label: const Text('Siapkan Laporan POLRI'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => SuspiciousReportSheet.show(
                              context,
                              report: r,
                              currentUser: widget.currentUser,
                              services: widget.services,
                              settings: widget.settings,
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                            ),
                            icon: const Icon(LucideIcons.eye, size: 15),
                            label: const Text('Detail & Bukti Foto'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ArchiveMediaCard extends StatefulWidget {
  const _ArchiveMediaCard({
    required this.item,
    required this.services,
  });

  final _ArchiveMediaItem item;
  final AppServices services;

  @override
  State<_ArchiveMediaCard> createState() => _ArchiveMediaCardState();
}

class _ArchiveMediaCardState extends State<_ArchiveMediaCard> {
  late Future<String?> _signedUrlFuture;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _signedUrlFuture = _initFuture();
  }

  @override
  void didUpdateWidget(covariant _ArchiveMediaCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.path != widget.item.path) {
      _signedUrlFuture = _initFuture();
    }
  }

  Future<String?> _initFuture() {
    if (ImageStorageRepository.isPdfPath(widget.item.path)) {
      return Future.value(null);
    }
    final local = widget.services.imageStorageRepository
        .getLocalPreviewBytes(widget.item.path);
    if (local != null) return Future.value(null);
    return widget.services.imageStorageRepository.getSignedUrl(widget.item.path);
  }

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      await EvidencePhotoViewer.downloadPath(
        context,
        path: widget.item.path,
        fileName: widget.item.fileName,
        services: widget.services,
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _openPreview() {
    final sub =
        '${widget.item.visitorName}${widget.item.companyName.isNotEmpty ? ' (${widget.item.companyName})' : ''} · ${DateFormatters.dateTime(widget.item.timestamp)}';
    EvidencePhotoViewer.show(
      context,
      label: widget.item.label,
      path: widget.item.path,
      fileName: widget.item.fileName,
      services: widget.services,
      subtitle: sub,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final item = widget.item;
    final isPdf = ImageStorageRepository.isPdfPath(item.path);
    final localBytes = widget.services.imageStorageRepository
        .getLocalPreviewBytes(item.path);

    return Container(
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: item.isDanger ? p.danger.withValues(alpha: 0.4) : p.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _openPreview,
            child: Stack(
              children: [
                SizedBox(
                  height: 156,
                  width: double.infinity,
                  child: isPdf
                      ? Container(
                          color: p.dangerTint,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.fileText,
                                size: 38,
                                color: p.danger,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'DOKUMEN PDF',
                                style: AppTheme.mono(
                                  color: p.danger,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        )
                      : (localBytes != null
                          ? Image.memory(localBytes, fit: BoxFit.cover)
                          : FutureBuilder<String?>(
                              future: _signedUrlFuture,
                              builder: (context, snap) {
                                if (snap.connectionState ==
                                    ConnectionState.waiting) {
                                  return const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  );
                                }
                                if (snap.hasData && snap.data != null) {
                                  return Image.network(
                                    snap.data!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (c, e, s) => Center(
                                      child: Icon(
                                        LucideIcons.imageOff,
                                        size: 24,
                                        color: p.textMuted,
                                      ),
                                    ),
                                  );
                                }
                                return Center(
                                  child: Icon(
                                    LucideIcons.image,
                                    size: 24,
                                    color: p.textMuted,
                                  ),
                                );
                              },
                            )),
                ),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: item.isDanger
                          ? p.danger
                          : Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.label,
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.58),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      LucideIcons.maximize2,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.visitorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    VisitorCardBadge(
                      cardNumber: item.cardTag,
                      tone: item.isDanger
                          ? BadgeTone.overstay
                          : BadgeTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.companyName.isEmpty
                      ? DateFormatters.dateTime(item.timestamp)
                      : '${item.companyName} · ${DateFormatters.dateTime(item.timestamp)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openPreview,
                        icon: Icon(
                          isPdf ? LucideIcons.externalLink : LucideIcons.eye,
                          size: 14,
                        ),
                        label: Text(isPdf ? 'Buka PDF' : 'Perbesar'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _downloading ? null : _download,
                        icon: _downloading
                            ? SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: p.accentOn,
                                ),
                              )
                            : const Icon(LucideIcons.download, size: 14),
                        label: const Text('Unduh'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
