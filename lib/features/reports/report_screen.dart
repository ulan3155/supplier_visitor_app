import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visit.dart';
import '../../services/pdf_report_service.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visitor_card_badge.dart';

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
  String _statusFilter = 'all';
  bool _loading = true;
  bool _exporting = false;
  String? _loadError;
  List<Visit> _rangeVisits = const [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = DateTime(now.year, now.month, now.day);
    _loadRange();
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
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final rows = _filteredVisits;
    final activeCount = rows.where((v) => v.isActive).length;
    final doneCount = rows.where((v) => !v.isActive).length;
    final overstayCount = rows
        .where((v) => v.isOverstay(widget.settings.overstayHours))
        .length;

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

              // Date & status toolbar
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
                    onSelected: (_) =>
                        setState(() => _statusFilter = 'dipinjam'),
                  ),
                  ChoiceChip(
                    showCheckmark: false,
                    label: const Text('Selesai'),
                    selected: _statusFilter == 'selesai',
                    onSelected: (_) =>
                        setState(() => _statusFilter = 'selesai'),
                  ),
                  ChoiceChip(
                    showCheckmark: false,
                    label: const Text('Rombongan / Darurat'),
                    selected: _statusFilter == 'khusus',
                    onSelected: (_) =>
                        setState(() => _statusFilter = 'khusus'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Moment 2: Official document preview sheet
              Builder(
                builder: (context) {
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
                              Text(
                                widget.settings.siteLocation,
                                style: textTheme.bodySmall,
                              ),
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
                            style: textTheme.bodyMedium?.copyWith(
                              color: p.textMuted,
                            ),
                          ),
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, tableConstraints) =>
                            SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: tableConstraints.maxWidth,
                            ),
                            child: DataTable(
                          headingRowColor:
                              WidgetStatePropertyAll(p.surfaceSubtle),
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
                                  Text('${v.visitorName} (${v.companyName})'),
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
                },
              ),
      ],
    );
  }
}
