import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../models/visit.dart';
import '../../repositories/image_storage_repository.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visit_detail_sheet.dart';
import '../../widgets/visitor_card_badge.dart';

enum _HistoryFilter { all, active, completed, overstay, special }

/// Paginated lazy-loading History screen with infinite scroll (20 items/page).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.settings,
  });

  final AppServices services;
  final AppUser currentUser;
  final PosSettings settings;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const int _pageSize = 20;

  final ScrollController _scrollController = ScrollController();
  final List<Visit> _items = [];

  Object? _cursor;
  bool _hasMore = true;
  bool _initialLoading = true;
  bool _loadingMore = false;
  String? _loadError;

  String _query = '';
  _HistoryFilter _filter = _HistoryFilter.all;
  DateTimeRange? _dateRange;

  bool _selectionMode = false;
  final Set<String> _selectedIds = {};
  bool _deleting = false;

  bool get _isAdmin => widget.currentUser.isAdmin;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _refresh();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      _loadMore();
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _initialLoading = true;
      _loadError = null;
      _cursor = null;
      _hasMore = true;
    });
    try {
      final page = await widget.services.visitRepository.fetchVisitsPage(
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        final validIds = _items.map((e) => e.id).toSet();
        _selectedIds.removeWhere((id) => !validIds.contains(id));
        if (_items.isEmpty) {
          _selectionMode = false;
        }
        _cursor = page.cursor;
        _hasMore = page.hasMore;
        _initialLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString().replaceFirst('Exception: ', '');
        _initialLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_initialLoading || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await widget.services.visitRepository.fetchVisitsPage(
        limit: _pageSize,
        cursor: _cursor,
      );
      if (!mounted) return;
      setState(() {
        final existingIds = _items.map((e) => e.id).toSet();
        for (final item in page.items) {
          if (existingIds.add(item.id)) {
            _items.add(item);
          }
        }
        _cursor = page.cursor;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat halaman berikutnya: $e')),
      );
    }
  }

  Future<void> _openDetail(Visit v) async {
    await VisitDetailSheet.show(
      context,
      visit: v,
      currentUser: widget.currentUser,
      services: widget.services,
      overstayHours: widget.settings.overstayHours,
    );
    if (mounted) _refresh();
  }

  void _toggleSelectionMode() {
    if (!_isAdmin || _deleting) return;
    setState(() {
      _selectionMode = !_selectionMode;
      _selectedIds.clear();
    });
  }

  void _toggleItemSelection(String visitId) {
    if (!_isAdmin || _deleting) return;
    setState(() {
      if (!_selectedIds.add(visitId)) {
        _selectedIds.remove(visitId);
      }
    });
  }

  Future<void> _confirmDeleteSingle(Visit visit) async {
    if (!_isAdmin || _deleting) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus riwayat kunjungan'),
        content: Text(
          visit.isActive
              ? 'Kunjungan "${visit.visitorName}" masih berstatus Dipinjam. Menghapus akan mengembalikan kartu ${visit.allCardsSummary} ke status Tersedia dan menghapus riwayat secara permanen.'
              : 'Hapus riwayat kunjungan "${visit.visitorName}"${visit.companyName.trim().isNotEmpty ? ' (${visit.companyName.trim()})' : ''} secara permanen?',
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

    setState(() => _deleting = true);
    try {
      await widget.services.visitRepository.deleteVisitByAdmin(visit);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((e) => e.id == visit.id);
        _selectedIds.remove(visit.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Riwayat kunjungan berhasil dihapus')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal menghapus riwayat: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _confirmDeleteSelected() async {
    if (!_isAdmin || _deleting || _selectedIds.isEmpty) return;
    final targets =
        _items.where((v) => _selectedIds.contains(v.id)).toList(growable: false);
    if (targets.isEmpty) return;

    final activeCount = targets.where((v) => v.isActive).length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus ${targets.length} riwayat terpilih?'),
        content: Text(
          activeCount > 0
              ? 'Sebanyak ${targets.length} riwayat akan dihapus permanen ($activeCount di antaranya masih Dipinjam — kartu visitor terkait akan otomatis dikembalikan ke status Tersedia).'
              : 'Sebanyak ${targets.length} riwayat kunjungan akan dihapus secara permanen dan tidak dapat dikembalikan.',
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
            child: Text('Hapus ${targets.length} riwayat'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _deleting = true);
    var deletedCount = 0;
    String? lastError;
    final deletedIds = <String>{};

    for (final visit in targets) {
      try {
        await widget.services.visitRepository.deleteVisitByAdmin(visit);
        deletedIds.add(visit.id);
        deletedCount++;
      } catch (e) {
        lastError = e.toString().replaceFirst('Exception: ', '');
      }
    }

    if (!mounted) return;
    setState(() {
      _items.removeWhere((e) => deletedIds.contains(e.id));
      _selectedIds.removeAll(deletedIds);
      if (_selectedIds.isEmpty) {
        _selectionMode = false;
      }
      _deleting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          lastError == null
              ? '$deletedCount riwayat kunjungan berhasil dihapus'
              : '$deletedCount dari ${targets.length} riwayat dihapus. Sebagian gagal: $lastError',
        ),
      ),
    );
  }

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

    final filtered = _items.where((v) {
      final overstay = v.isOverstay(overstayHours);
      final matchesFilter = switch (_filter) {
        _HistoryFilter.all => true,
        _HistoryFilter.active => v.isActive,
        _HistoryFilter.completed => !v.isActive,
        _HistoryFilter.overstay => overstay,
        _HistoryFilter.special => v.visitCategory != VisitCategory.reguler,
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
        return v.displayCardTag.toLowerCase().contains(q) ||
            v.allCardsSummary.toLowerCase().contains(q) ||
            v.visitorName.toLowerCase().contains(q) ||
            v.companyName.toLowerCase().contains(q) ||
            v.visitPurpose.toLowerCase().contains(q) ||
            v.hostTarget.toLowerCase().contains(q) ||
            v.escortName.toLowerCase().contains(q) ||
            v.vehiclePlate.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return PosPageLayout(
      title: 'Riwayat Kunjungan',
      subtitle:
          '${filtered.length} ditampilkan dari ${_items.length} log dimuat${_hasMore ? ' (scroll untuk muat lagi)' : ''}',
      scrollController: _scrollController,
      onRefresh: _refresh,
      actions: [
        if (_isAdmin && _selectionMode) ...[
          FilledButton.icon(
            onPressed: (_selectedIds.isEmpty || _deleting)
                ? null
                : _confirmDeleteSelected,
            style: FilledButton.styleFrom(
              backgroundColor: p.danger,
              foregroundColor: Colors.white,
            ),
            icon: _deleting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(LucideIcons.trash2, size: 15),
            label: Text('Hapus (${_selectedIds.length})'),
          ),
          OutlinedButton(
            onPressed: _deleting ? null : _toggleSelectionMode,
            child: const Text('Batal'),
          ),
        ] else ...[
          if (_isAdmin)
            OutlinedButton.icon(
              onPressed:
                  (_initialLoading || _items.isEmpty || _deleting)
                      ? null
                      : _toggleSelectionMode,
              icon: Icon(LucideIcons.trash2, size: 15, color: p.danger),
              label: Text(
                'Pilih & Hapus',
                style: TextStyle(color: p.danger),
              ),
            ),
          OutlinedButton.icon(
            onPressed: (_initialLoading || _deleting) ? null : _refresh,
            icon: const Icon(LucideIcons.refreshCw, size: 15),
            label: const Text('Muat ulang'),
          ),
        ],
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
                          width: compact ? double.infinity : 280,
                          child: TextField(
                            onChanged: (val) => setState(() => _query = val),
                            decoration: const InputDecoration(
                              hintText: 'Cari pengunjung, instansi, keperluan, kartu, plat',
                              prefixIcon: Icon(LucideIcons.search, size: 16),
                            ),
                          ),
                        ),
                        _filterChip('Semua', _HistoryFilter.all),
                        _filterChip('Dipinjam', _HistoryFilter.active),
                        _filterChip('Selesai', _HistoryFilter.completed),
                        _filterChip('Overstay', _HistoryFilter.overstay),
                        _filterChip('Instansi / Darurat', _HistoryFilter.special),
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
                    );
                  },
                ),
                const SizedBox(height: 16),

                if (_isAdmin && _selectionMode && filtered.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: p.dangerTint,
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                      border: Border.all(
                        color: p.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Mode Hapus Admin · ${_selectedIds.length} riwayat dipilih',
                          style: textTheme.bodySmall?.copyWith(
                            color: p.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton(
                          onPressed: _deleting
                              ? null
                              : () {
                                  final filteredIds =
                                      filtered.map((e) => e.id).toSet();
                                  final allSelected = filteredIds.every(
                                    _selectedIds.contains,
                                  );
                                  setState(() {
                                    if (allSelected) {
                                      _selectedIds.removeAll(filteredIds);
                                    } else {
                                      _selectedIds.addAll(filteredIds);
                                    }
                                  });
                                },
                          child: Text(
                            filtered.every((e) => _selectedIds.contains(e.id))
                                ? 'Batal pilih semua'
                                : 'Pilih semua (${filtered.length})',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (_initialLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_loadError != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: p.dangerTint,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    ),
                    child: Text(
                      'Gagal memuat riwayat: $_loadError',
                      style: textTheme.bodyMedium?.copyWith(color: p.danger),
                    ),
                  )
                else if (filtered.isEmpty)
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

                // Lazy-load footer
                if (!_initialLoading && _items.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: _loadingMore
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : _hasMore
                            ? OutlinedButton.icon(
                                onPressed: _loadMore,
                                icon: const Icon(LucideIcons.chevronDown, size: 16),
                                label: const Text('Muat 20 riwayat berikutnya'),
                              )
                            : Text(
                                'Semua riwayat sudah dimuat (${_items.length})',
                                style: textTheme.labelSmall,
                              ),
                  ),
                ],
      ],
    );
  }

  Widget _filterChip(String label, _HistoryFilter value) {
    return ChoiceChip(
      showCheckmark: false,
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
      child: LayoutBuilder(
        builder: (context, tableConstraints) {
          final minWidth = tableConstraints.maxWidth > 960
              ? tableConstraints.maxWidth
              : 960.0;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: minWidth),
              child: DataTable(
            headingRowColor: WidgetStatePropertyAll(p.surfaceSubtle),
            dividerThickness: 1,
            columnSpacing: 14,
            horizontalMargin: 16,
            dataRowMinHeight: 56,
            dataRowMaxHeight: 68,
            showCheckboxColumn: _isAdmin && _selectionMode,
            columns: [
              const DataColumn(label: Text('Kartu')),
              const DataColumn(label: Text('Pengunjung & Instansi')),
              const DataColumn(label: Text('Keperluan & Tujuan')),
              const DataColumn(label: Text('Lampiran')),
              const DataColumn(label: Text('Plat Kendaraan')),
              const DataColumn(label: Text('Masuk')),
              const DataColumn(label: Text('Keluar')),
              const DataColumn(label: Text('Status')),
              if (_isAdmin && !_selectionMode)
                const DataColumn(label: Text('Aksi')),
            ],
            rows: items.map((v) {
              final overstay = v.isOverstay(overstayHours);
              final isDarurat = v.visitCategory == VisitCategory.darurat;
              final tone = !v.isActive
                  ? BadgeTone.completed
                  : (overstay || isDarurat)
                      ? BadgeTone.overstay
                      : (v.hasVisitorCard ? BadgeTone.active : BadgeTone.neutral);
              final isSelected =
                  _isAdmin && _selectionMode && _selectedIds.contains(v.id);
              return DataRow(
                selected: isSelected,
                onSelectChanged: (_) {
                  if (_isAdmin && _selectionMode) {
                    _toggleItemSelection(v.id);
                  } else {
                    _openDetail(v);
                  }
                },
                cells: [
                  DataCell(
                    VisitorCardBadge(
                      cardNumber: v.displayCardTag,
                      tone: tone,
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.visitorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            [
                              if (v.companyName.trim().isNotEmpty)
                                v.companyName.trim(),
                              if (v.phoneNumber.trim().isNotEmpty)
                                v.phoneNumber.trim(),
                            ].join(' · ').ifEmpty('-'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.visitPurpose,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium,
                          ),
                          if (v.hostTarget.isNotEmpty)
                            Text(
                              v.hostTarget,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall,
                            ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(_buildAttachmentBadges(context, v)),
                  DataCell(
                    Text(
                      v.vehiclePlate.ifEmpty('-'),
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
                      label: overstay ? 'Overstay' : v.activeStatusLabel,
                      tone: tone,
                    ),
                  ),
                  if (_isAdmin && !_selectionMode)
                    DataCell(
                      IconButton(
                        onPressed:
                            _deleting ? null : () => _confirmDeleteSingle(v),
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: p.danger,
                        ),
                        tooltip: 'Hapus riwayat (Admin)',
                      ),
                    ),
                ],
              );
            }).toList(),
          ),
            ),
          );
        },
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
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, index) {
          final v = items[index];
          final overstay = v.isOverstay(overstayHours);
          final isDarurat = v.visitCategory == VisitCategory.darurat;
          final tone = !v.isActive
              ? BadgeTone.completed
              : (overstay || isDarurat)
                  ? BadgeTone.overstay
                  : (v.hasVisitorCard ? BadgeTone.active : BadgeTone.neutral);
          final isSelected =
              _isAdmin && _selectionMode && _selectedIds.contains(v.id);
          return InkWell(
            onTap: () {
              if (_isAdmin && _selectionMode) {
                _toggleItemSelection(v.id);
              } else {
                _openDetail(v);
              }
            },
            child: Container(
              color: isSelected ? p.dangerTint.withValues(alpha: 0.45) : null,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isAdmin && _selectionMode) ...[
                        Checkbox(
                          value: isSelected,
                          visualDensity: VisualDensity.compact,
                          onChanged: _deleting
                              ? null
                              : (_) => _toggleItemSelection(v.id),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            VisitorCardBadge(
                              cardNumber: v.displayCardTag,
                              tone: tone,
                            ),
                            StatusLabel(
                              label:
                                  overstay ? 'Overstay' : v.activeStatusLabel,
                              tone: tone,
                            ),
                            Text(
                              DateFormatters.dateTime(v.checkInAt),
                              style: AppTheme.mono(
                                color: p.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isAdmin && !_selectionMode)
                        IconButton(
                          onPressed:
                              _deleting ? null : () => _confirmDeleteSingle(v),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: p.danger,
                          ),
                          tooltip: 'Hapus riwayat (Admin)',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    v.visitorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (v.companyName.trim().isNotEmpty) v.companyName.trim(),
                      if (v.visitPurpose.trim().isNotEmpty)
                        v.visitPurpose.trim(),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                  if ((v.facePhotoPath != null &&
                          v.facePhotoPath!.trim().isNotEmpty) ||
                      (v.assignmentLetterPhotoPath != null &&
                          v.assignmentLetterPhotoPath!.trim().isNotEmpty)) ...[
                    const SizedBox(height: 8),
                    _buildAttachmentBadges(context, v),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAttachmentBadges(BuildContext context, Visit v) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final hasFace = v.facePhotoPath != null && v.facePhotoPath!.trim().isNotEmpty;
    final hasLetter = v.assignmentLetterPhotoPath != null &&
        v.assignmentLetterPhotoPath!.trim().isNotEmpty;
    final isPdf = hasLetter &&
        ImageStorageRepository.isPdfPath(v.assignmentLetterPhotoPath!);

    if (!hasFace && !hasLetter) {
      return Text(
        '-',
        style: textTheme.labelSmall?.copyWith(color: p.textMuted),
      );
    }

    Widget pill(IconData icon, String label, {bool accent = false}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: accent ? p.accentTint : p.surfaceSubtle,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: accent ? p.accent.withValues(alpha: 0.35) : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: accent ? p.accentInk : p.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: accent ? p.accentInk : p.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (hasFace) pill(LucideIcons.scanFace, 'Foto'),
        if (hasLetter)
          pill(
            LucideIcons.fileText,
            isPdf ? 'Surat PDF' : 'Surat',
            accent: true,
          ),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}
