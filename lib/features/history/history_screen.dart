import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visit.dart';
import '../../widgets/visit_detail_sheet.dart';
import '../../widgets/visitor_card_badge.dart';

enum _HistoryFilter { all, active, completed, overstay }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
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
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';
  _HistoryFilter _filter = _HistoryFilter.all;
  DateTimeRange? _dateRange;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _dateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final overstayHours = widget.settings.overstayHours;

    final filtered = widget.visits.where((v) {
      final overstay = v.isOverstay(overstayHours);
      final matchesFilter = switch (_filter) {
        _HistoryFilter.all => true,
        _HistoryFilter.active => v.isActive,
        _HistoryFilter.completed => !v.isActive,
        _HistoryFilter.overstay => overstay,
      };
      if (!matchesFilter) return false;

      if (_dateRange != null) {
        final start = DateTime(
          _dateRange!.start.year,
          _dateRange!.start.month,
          _dateRange!.start.day,
        );
        final end = DateTime(
          _dateRange!.end.year,
          _dateRange!.end.month,
          _dateRange!.end.day,
          23,
          59,
          59,
        );
        final localIn = v.checkInAt.toLocal();
        if (localIn.isBefore(start) || localIn.isAfter(end)) return false;
      }

      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return v.visitorCardNumber.toLowerCase().contains(q) ||
            v.supplierName.toLowerCase().contains(q) ||
            v.companyName.toLowerCase().contains(q) ||
            v.itemName.toLowerCase().contains(q) ||
            v.vehiclePlate.toLowerCase().contains(q) ||
            v.deliveryOrderNumber.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Riwayat Kunjungan', style: textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        Text(
                          '${filtered.length} dari ${widget.visits.length} log penerimaan barang ditampilkan',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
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
                    width: 280,
                    child: TextField(
                      onChanged: (val) => setState(() => _query = val),
                      decoration: const InputDecoration(
                        hintText: 'Cari supplier, PT, barang, kartu, plat',
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                      ),
                    ),
                  ),
                  _filterChip('Semua', _HistoryFilter.all),
                  _filterChip('Dipinjam', _HistoryFilter.active),
                  _filterChip('Selesai', _HistoryFilter.completed),
                  _filterChip('Overstay', _HistoryFilter.overstay),
                  OutlinedButton.icon(
                    onPressed: _pickRange,
                    icon: const Icon(LucideIcons.calendar, size: 15),
                    label: Text(
                      _dateRange == null
                          ? 'Filter tanggal'
                          : '${DateFormatters.dateShort(_dateRange!.start)} - ${DateFormatters.dateShort(_dateRange!.end)}',
                    ),
                  ),
                  if (_dateRange != null)
                    IconButton(
                      onPressed: () => setState(() => _dateRange = null),
                      icon: const Icon(LucideIcons.x, size: 16),
                      tooltip: 'Hapus filter tanggal',
                    ),
                ],
              ),
              const SizedBox(height: 16),

              if (filtered.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 48,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.fileSearch, size: 24, color: p.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada riwayat yang cocok dengan filter',
                        style: textTheme.titleMedium,
                      ),
                    ],
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 860) {
                      return _buildDesktopTable(context, filtered);
                    }
                    return _buildMobileList(context, filtered);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, _HistoryFilter value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildDesktopTable(BuildContext context, List<Visit> items) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final overstayHours = widget.settings.overstayHours;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 960),
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll(p.surfaceSubtle),
            dividerThickness: 1,
            columnSpacing: 20,
            horizontalMargin: 20,
            dataRowMinHeight: 56,
            dataRowMaxHeight: 68,
            showCheckboxColumn: false,
            columns: const [
              DataColumn(label: Text('Kartu')),
              DataColumn(label: Text('Supplier & PT')),
              DataColumn(label: Text('Barang')),
              DataColumn(label: Text('Plat / Surat Jalan')),
              DataColumn(label: Text('Masuk')),
              DataColumn(label: Text('Keluar')),
              DataColumn(label: Text('Status')),
            ],
            rows: items.map((v) {
              final overstay = v.isOverstay(overstayHours);
              final tone = !v.isActive
                  ? BadgeTone.completed
                  : overstay
                      ? BadgeTone.overstay
                      : BadgeTone.active;
              return DataRow(
                onSelectChanged: (_) => VisitDetailSheet.show(
                  context,
                  visit: v,
                  currentUser: widget.currentUser,
                  services: widget.services,
                  overstayHours: overstayHours,
                ),
                cells: [
                  DataCell(
                    VisitorCardBadge(
                      cardNumber: v.visitorCardNumber,
                      tone: tone,
                    ),
                  ),
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.companyName,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${v.supplierName} · ${v.phoneNumber}',
                          style: textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.itemName, style: textTheme.bodyMedium),
                        if (v.quantitySummary != '-')
                          Text(v.quantitySummary, style: textTheme.labelSmall),
                      ],
                    ),
                  ),
                  DataCell(
                    Text(
                      [
                        if (v.vehiclePlate.isNotEmpty) v.vehiclePlate,
                        if (v.deliveryOrderNumber.isNotEmpty)
                          v.deliveryOrderNumber,
                      ].join(' · ').ifEmpty('-'),
                      style: AppTheme.mono(color: p.textSecondary, fontSize: 12),
                    ),
                  ),
                  DataCell(
                    Text(
                      DateFormatters.dateTime(v.checkInAt),
                      style: AppTheme.mono(color: p.textPrimary, fontSize: 12),
                    ),
                  ),
                  DataCell(
                    Text(
                      v.checkOutAt != null
                          ? DateFormatters.dateTime(v.checkOutAt!)
                          : '-',
                      style: AppTheme.mono(color: p.textSecondary, fontSize: 12),
                    ),
                  ),
                  DataCell(
                    StatusLabel(
                      label: overstay ? 'Overstay' : v.status.label,
                      tone: tone,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileList(BuildContext context, List<Visit> items) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final overstayHours = widget.settings.overstayHours;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final v = items[index];
          final overstay = v.isOverstay(overstayHours);
          final tone = !v.isActive
              ? BadgeTone.completed
              : overstay
                  ? BadgeTone.overstay
                  : BadgeTone.active;
          return Column(
            children: [
              if (index > 0) const Divider(),
              InkWell(
                onTap: () => VisitDetailSheet.show(
                  context,
                  visit: v,
                  currentUser: widget.currentUser,
                  services: widget.services,
                  overstayHours: overstayHours,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          VisitorCardBadge(
                            cardNumber: v.visitorCardNumber,
                            tone: tone,
                          ),
                          const SizedBox(width: 8),
                          StatusLabel(
                            label: overstay ? 'Overstay' : v.status.label,
                            tone: tone,
                          ),
                          const Spacer(),
                          Text(
                            DateFormatters.dateTime(v.checkInAt),
                            style: AppTheme.mono(
                              color: p.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        v.companyName,
                        style: textTheme.titleSmall?.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${v.supplierName} · ${v.itemName}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}
