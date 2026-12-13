import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../models/app_user.dart';
import '../../models/identity_type.dart';
import '../../models/visitor_profile.dart';
import '../../repositories/image_storage_repository.dart';
import '../../widgets/visitor_card_badge.dart';

enum _VisitorFilter { all, verified, blacklist, inactive }

class VisitorsScreen extends StatefulWidget {
  const VisitorsScreen({
    super.key,
    required this.services,
    required this.currentUser,
  });

  final AppServices services;
  final AppUser currentUser;

  @override
  State<VisitorsScreen> createState() => _VisitorsScreenState();
}

class _VisitorsScreenState extends State<VisitorsScreen> {
  static const int _pageSize = 20;

  final ScrollController _scrollController = ScrollController();
  final List<VisitorProfile> _visitors = [];

  Object? _cursor;
  bool _hasMore = true;
  bool _initialLoading = true;
  bool _loadingMore = false;
  String? _loadError;

  String _query = '';
  _VisitorFilter _filter = _VisitorFilter.all;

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
      final page = await widget.services.visitorRepository.fetchVisitorsPage(
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _visitors
          ..clear()
          ..addAll(page.items);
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
      final page = await widget.services.visitorRepository.fetchVisitorsPage(
        limit: _pageSize,
        cursor: _cursor,
      );
      if (!mounted) return;
      setState(() {
        final existingIds = _visitors.map((e) => e.id).toSet();
        for (final item in page.items) {
          if (existingIds.add(item.id)) {
            _visitors.add(item);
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
        SnackBar(content: Text('Gagal memuat data visitor berikutnya: $e')),
      );
    }
  }

  Future<void> _openForm({VisitorProfile? existing}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _VisitorProfileDialog(
        services: widget.services,
        currentUser: widget.currentUser,
        existing: existing,
      ),
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    final filtered = _visitors.where((v) {
      final matchesFilter = switch (_filter) {
        _VisitorFilter.all => true,
        _VisitorFilter.verified => v.isVerified,
        _VisitorFilter.blacklist => v.isBlacklisted,
        _VisitorFilter.inactive => v.isInactive,
      };
      if (!matchesFilter) return false;

      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return v.fullName.toLowerCase().contains(q) ||
            v.nik.toLowerCase().contains(q) ||
            v.idLabel.toLowerCase().contains(q) ||
            v.companyName.toLowerCase().contains(q) ||
            v.activePhone.toLowerCase().contains(q) ||
            v.vehiclePlate.toLowerCase().contains(q) ||
            v.knownPlates.any((plate) => plate.toLowerCase().contains(q));
      }
      return true;
    }).toList();

    final verifiedCount = _visitors.where((v) => v.isVerified).length;
    final blacklistCount = _visitors.where((v) => v.isBlacklisted).length;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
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
                        Text('Data Visitor', style: textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        Text(
                          '${_visitors.length} dimuat · $verifiedCount terverifikasi · $blacklistCount blacklist${_hasMore ? ' (scroll untuk muat lagi)' : ''}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _initialLoading ? null : _refresh,
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: const Text('Muat ulang'),
                        ),
                        FilledButton.icon(
                          onPressed: () => _openForm(),
                          icon: const Icon(LucideIcons.userPlus, size: 16),
                          label: const Text('Tambah Visitor'),
                        ),
                      ],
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
                      onChanged: (val) => setState(() => _query = val),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama, KTP/SIM/Paspor, instansi, HP, plat',
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                      ),
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('Semua'),
                    selected: _filter == _VisitorFilter.all,
                    onSelected: (_) =>
                        setState(() => _filter = _VisitorFilter.all),
                  ),
                  ChoiceChip(
                    label: const Text('Terverifikasi'),
                    selected: _filter == _VisitorFilter.verified,
                    onSelected: (_) =>
                        setState(() => _filter = _VisitorFilter.verified),
                  ),
                  ChoiceChip(
                    label: const Text('Blacklist'),
                    selected: _filter == _VisitorFilter.blacklist,
                    onSelected: (_) =>
                        setState(() => _filter = _VisitorFilter.blacklist),
                  ),
                  ChoiceChip(
                    label: const Text('Nonaktif'),
                    selected: _filter == _VisitorFilter.inactive,
                    onSelected: (_) =>
                        setState(() => _filter = _VisitorFilter.inactive),
                  ),
                ],
              ),
              const SizedBox(height: 16),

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
                    'Gagal memuat data visitor: $_loadError',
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
                      Icon(LucideIcons.users, size: 26, color: p.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        _visitors.isEmpty
                            ? 'Belum ada data visitor terdaftar'
                            : 'Tidak ada visitor yang cocok dengan pencarian',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Simpan data tanda pengenal (KTP/SIM/Paspor/lainnya), no. HP aktif, kendaraan, serta foto jangka panjang & jangka pendek visitor di sini.',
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
                        : constraints.maxWidth >= 680
                            ? 2
                            : 1;
                    const gap = 16.0;
                    final width =
                        (constraints.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: filtered.map((v) {
                        final tone = switch (v.status) {
                          VisitorStatus.aktif => v.isVerified
                              ? BadgeTone.completed
                              : BadgeTone.active,
                          VisitorStatus.blacklist => BadgeTone.overstay,
                          VisitorStatus.nonaktif => BadgeTone.neutral,
                        };
                        return SizedBox(
                          width: width,
                          child: InkWell(
                            onTap: () => _openForm(existing: v),
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusCard),
                                border: Border.all(
                                  color: v.isBlacklisted
                                      ? p.danger.withValues(alpha: 0.45)
                                      : p.border,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          v.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.titleMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusLabel(
                                        label: v.isBlacklisted
                                            ? 'Blacklist'
                                            : v.isInactive
                                                ? 'Nonaktif'
                                                : (v.isVerified
                                                    ? 'Terverifikasi'
                                                    : 'Aktif'),
                                        tone: tone,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    v.companyName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Icon(
                                        LucideIcons.idCard,
                                        size: 14,
                                        color: p.textMuted,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${v.idLabel} · ${v.nik}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.mono(
                                            color: p.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        LucideIcons.phone,
                                        size: 14,
                                        color: p.textMuted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        v.activePhone,
                                        style: AppTheme.mono(
                                          color: p.textPrimary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: p.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          LucideIcons.car,
                                          size: 14,
                                          color: p.textSecondary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            v.vehicleSummary,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall?.copyWith(
                                              color: p.textPrimary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Text(
                                        'Foto tetap ${v.longTermPhotoCount}/2 · Terkini ${v.shortTermPhotoCount}/2',
                                        style: textTheme.labelSmall,
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${v.visitCount}x masuk',
                                        style: AppTheme.mono(
                                          color: p.textMuted,
                                          fontSize: 11,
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
              // Lazy-load pagination footer
              if (!_initialLoading && _visitors.isNotEmpty) ...[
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
                              label: const Text('Muat 20 visitor berikutnya'),
                            )
                          : Text(
                              'Semua data visitor sudah dimuat (${_visitors.length})',
                              style: textTheme.labelSmall,
                            ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _VisitorProfileDialog extends StatefulWidget {
  const _VisitorProfileDialog({
    required this.services,
    required this.currentUser,
    this.existing,
  });

  final AppServices services;
  final AppUser currentUser;
  final VisitorProfile? existing;

  @override
  State<_VisitorProfileDialog> createState() => _VisitorProfileDialogState();
}

class _VisitorProfileDialogState extends State<_VisitorProfileDialog> {
  static const List<String> _vehicleTypes = [
    '',
    'Motor',
    'Mobil',
    'Pick-up',
    'Truk',
    'Tanpa Kendaraan',
  ];

  final _picker = ImagePicker();

  late TextEditingController _nameCtrl;
  late TextEditingController _idTypeOtherCtrl;
  late TextEditingController _nikCtrl;
  late TextEditingController _companyCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _brandCtrl;
  late TextEditingController _plateCtrl;
  late TextEditingController _notesCtrl;

  late IdentityType _idType;
  late String _vehicleType;
  late VisitorStatus _status;
  late bool _isVerified;

  final Map<EvidenceType, Uint8List> _pendingPhotos = {};
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;
  bool get _isAdmin => widget.currentUser.isAdmin;

  /// Long-term identity & long-term photos can be entered on initial creation,
  /// but once saved only Admin / Supervisor can modify them.
  bool get _canEditLongTerm => !_isEditing || _isAdmin;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _idType = e?.idType ?? IdentityType.ktp;
    _idTypeOtherCtrl = TextEditingController(text: e?.idTypeOther ?? '');
    _nikCtrl = TextEditingController(text: e?.nik ?? '');
    _companyCtrl = TextEditingController(text: e?.companyName ?? '');
    _phoneCtrl = TextEditingController(text: e?.activePhone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _brandCtrl = TextEditingController(text: e?.vehicleBrandModel ?? '');
    _plateCtrl = TextEditingController(text: e?.vehiclePlate ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _vehicleType = e != null && _vehicleTypes.contains(e.vehicleType)
        ? e.vehicleType
        : '';
    _status = e?.status ?? VisitorStatus.aktif;
    _isVerified = e?.isVerified ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _idTypeOtherCtrl.dispose();
    _nikCtrl.dispose();
    _companyCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _brandCtrl.dispose();
    _plateCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(EvidenceType type) async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _pendingPhotos[type] = bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Gagal memilih foto: $e');
      }
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final visitorId = widget.existing?.id ??
          widget.services.visitorRepository.newVisitorId();

      String? ktpLongPath;
      String? faceLongPath;
      String? plateShortPath;
      String? vehicleShortPath;

      for (final entry in _pendingPhotos.entries) {
        final uploaded = await widget.services.imageStorageRepository
            .uploadVisitorPhoto(
          visitorId: visitorId,
          type: entry.key,
          rawBytes: entry.value,
        );
        switch (entry.key) {
          case EvidenceType.ktpJangkaPanjang:
            ktpLongPath = uploaded;
          case EvidenceType.wajahJangkaPanjang:
            faceLongPath = uploaded;
          case EvidenceType.platJangkaPendek:
            plateShortPath = uploaded;
          case EvidenceType.kendaraanJangkaPendek:
            vehicleShortPath = uploaded;
          case EvidenceType.ktp:
          case EvidenceType.kendaraan:
          case EvidenceType.fotoWajah:
          case EvidenceType.fotoSuratTugas:
            break;
        }
      }

      if (!_isEditing) {
        await widget.services.visitorRepository.createVisitor(
          forcedId: visitorId,
          fullName: _nameCtrl.text,
          idType: _idType,
          idTypeOther: _idTypeOtherCtrl.text,
          nik: _nikCtrl.text,
          companyName: _companyCtrl.text,
          activePhone: _phoneCtrl.text,
          address: _addressCtrl.text,
          vehicleType: _vehicleType,
          vehicleBrandModel: _brandCtrl.text,
          vehiclePlate: _plateCtrl.text,
          notes: _notesCtrl.text,
          actor: widget.currentUser,
          status: _status,
          isVerified: _isVerified,
          ktpLongTermPhotoPath: ktpLongPath,
          faceLongTermPhotoPath: faceLongPath,
          plateShortTermPhotoPath: plateShortPath,
          vehicleShortTermPhotoPath: vehicleShortPath,
        );
      } else if (_isAdmin) {
        await widget.services.visitorRepository.updateByAdmin(
          existing: widget.existing!,
          actor: widget.currentUser,
          fullName: _nameCtrl.text,
          idType: _idType,
          idTypeOther: _idTypeOtherCtrl.text,
          nik: _nikCtrl.text,
          companyName: _companyCtrl.text,
          activePhone: _phoneCtrl.text,
          address: _addressCtrl.text,
          status: _status,
          isVerified: _isVerified,
          vehicleType: _vehicleType,
          vehicleBrandModel: _brandCtrl.text,
          vehiclePlate: _plateCtrl.text,
          notes: _notesCtrl.text,
          ktpLongTermPhotoPath: ktpLongPath,
          faceLongTermPhotoPath: faceLongPath,
          plateShortTermPhotoPath: plateShortPath,
          vehicleShortTermPhotoPath: vehicleShortPath,
        );
      } else {
        await widget.services.visitorRepository.updateOperationalData(
          existing: widget.existing!,
          actor: widget.currentUser,
          activePhone: _phoneCtrl.text,
          vehicleType: _vehicleType,
          vehicleBrandModel: _brandCtrl.text,
          vehiclePlate: _plateCtrl.text,
          notes: _notesCtrl.text,
          plateShortTermPhotoPath: plateShortPath,
          vehicleShortTermPhotoPath: vehicleShortPath,
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Data visitor diperbarui'
                  : 'Data visitor baru berhasil disimpan',
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null || !_isAdmin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus data visitor'),
        content: Text(
          'Hapus profil ${existing.fullName} (${existing.idLabel} ${existing.nik}) secara permanen?',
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
    if (confirmed != true || !mounted) return;
    await widget.services.visitorRepository.deleteVisitor(existing);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final e = widget.existing;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 780),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Detail & Edit Visitor' : 'Tambah Visitor Baru',
                          style: textTheme.titleLarge,
                        ),
                        if (_isEditing && !_isAdmin)
                          Text(
                            'Mode Petugas Security: tanda pengenal & foto jangka panjang dikunci (khusus Supervisor / Admin)',
                            style: textTheme.labelSmall?.copyWith(
                              color: p.accentInk,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_error != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.dangerTint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _error!,
                          style: textTheme.bodySmall?.copyWith(color: p.danger),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 1. Tanda Pengenal & Profil
                    _sectionHeader(
                      context,
                      title: 'Tanda pengenal & profil',
                      badge: _isEditing
                          ? 'Khusus Supervisor / Admin'
                          : 'Data awal',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      enabled: _canEditLongTerm,
                      decoration: const InputDecoration(
                        labelText: 'Nama lengkap sesuai tanda pengenal *',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<IdentityType>(
                            initialValue: _idType,
                            decoration: const InputDecoration(
                              labelText: 'Jenis tanda pengenal *',
                            ),
                            items: IdentityType.values
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t.label),
                                  ),
                                )
                                .toList(),
                            onChanged: _canEditLongTerm
                                ? (val) {
                                    if (val != null) {
                                      setState(() => _idType = val);
                                    }
                                  }
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _nikCtrl,
                            enabled: _canEditLongTerm,
                            style: AppTheme.mono(
                              color: p.textPrimary,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              labelText:
                                  'Nomor ${_idType.displayLabel(_idTypeOtherCtrl.text)} *',
                              hintText: switch (_idType) {
                                IdentityType.ktp => '3201xxxxxxxxxxxx',
                                IdentityType.sim => '9802xxxxxxxx',
                                IdentityType.paspor => 'C1234567',
                                _ => 'Nomor identitas resmi',
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_idType == IdentityType.lainnya) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _idTypeOtherCtrl,
                        enabled: _canEditLongTerm,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Sebutkan jenis tanda pengenal *',
                          hintText: 'Contoh: KTA TNI/Polri, Kartu Pegawai, dll.',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _companyCtrl,
                            enabled: _canEditLongTerm,
                            decoration: const InputDecoration(
                              labelText: 'Instansi / perusahaan *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _addressCtrl,
                            enabled: _canEditLongTerm,
                            decoration: const InputDecoration(
                              labelText: 'Alamat (opsional)',
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_isAdmin) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<VisitorStatus>(
                              initialValue: _status,
                              decoration: const InputDecoration(
                                labelText: 'Status visitor (Admin/Supervisor)',
                              ),
                              items: VisitorStatus.values
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _status = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CheckboxListTile(
                              value: _isVerified,
                              onChanged: (v) =>
                                  setState(() => _isVerified = v ?? false),
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(
                                'Identitas terverifikasi',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 24),

                    // 2. Kontak Aktif & Kendaraan
                    _sectionHeader(
                      context,
                      title: 'No. aktif & kendaraan yang dipakai',
                      badge: 'Dapat diperbarui Security & Admin',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: AppTheme.mono(
                              color: p.textPrimary,
                              fontSize: 13,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'No. HP aktif *',
                              hintText: '081234567890',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _vehicleType,
                            decoration: const InputDecoration(
                              labelText: 'Jenis kendaraan',
                            ),
                            items: _vehicleTypes
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t.isEmpty ? 'Pilih jenis' : t),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _vehicleType = val ?? ''),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _brandCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Merk / tipe kendaraan',
                              hintText: 'Contoh: Toyota Avanza / Honda Vario',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _plateCtrl,
                            textCapitalization: TextCapitalization.characters,
                            style: AppTheme.mono(
                              color: p.textPrimary,
                              fontSize: 13,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Plat nomor terkini',
                              hintText: 'B 9241 TXU',
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (e != null && e.knownPlates.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Text('Riwayat plat:', style: textTheme.labelSmall),
                          ...e.knownPlates.map(
                            (plate) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.surfaceSubtle,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                plate,
                                style: AppTheme.mono(
                                  color: p.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Catatan pos security',
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 3. Foto Jangka Panjang
                    _sectionHeader(
                      context,
                      title: 'Foto jangka panjang (identitas tetap)',
                      badge: _canEditLongTerm
                          ? 'Tanda pengenal & wajah visitor'
                          : 'Terkunci · Khusus Supervisor / Admin',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _buildPhotoSlot(
                          context,
                          type: EvidenceType.ktpJangkaPanjang,
                          savedPath: e?.ktpLongTermPhotoPath,
                          canEdit: _canEditLongTerm,
                        ),
                        _buildPhotoSlot(
                          context,
                          type: EvidenceType.wajahJangkaPanjang,
                          savedPath: e?.faceLongTermPhotoPath,
                          canEdit: _canEditLongTerm,
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // 4. Foto Jangka Pendek (Terus Update)
                    _sectionHeader(
                      context,
                      title: 'Foto jangka pendek (terus update tiap kunjungan)',
                      badge: e?.shortTermUpdatedAt != null
                          ? 'Update: ${DateFormatters.dateTime(e!.shortTermUpdatedAt!)}'
                          : 'Plat nomor & kendaraan terkini',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _buildPhotoSlot(
                          context,
                          type: EvidenceType.platJangkaPendek,
                          savedPath: e?.plateShortTermPhotoPath,
                          canEdit: true,
                        ),
                        _buildPhotoSlot(
                          context,
                          type: EvidenceType.kendaraanJangkaPendek,
                          savedPath: e?.vehicleShortTermPhotoPath,
                          canEdit: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  if (_isEditing && _isAdmin)
                    IconButton(
                      onPressed: _saving ? null : _delete,
                      icon: Icon(LucideIcons.trash2, size: 18, color: p.danger),
                      tooltip: 'Hapus visitor',
                    ),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Menyimpan...' : 'Simpan Visitor'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context, {
    required String title,
    required String badge,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: textTheme.titleSmall?.copyWith(
              color: p.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(badge, style: textTheme.labelSmall),
      ],
    );
  }

  Widget _buildPhotoSlot(
    BuildContext context, {
    required EvidenceType type,
    required String? savedPath,
    required bool canEdit,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final pendingBytes = _pendingPhotos[type];
    final localBytes = savedPath != null
        ? widget.services.imageStorageRepository.getLocalPreviewBytes(savedPath)
        : null;

    return InkWell(
      onTap: canEdit ? () => _pickPhoto(type) : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 196,
        height: 126,
        decoration: BoxDecoration(
          color: p.surfaceSubtle,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (pendingBytes != null)
              Image.memory(pendingBytes, fit: BoxFit.cover)
            else if (localBytes != null)
              Image.memory(localBytes, fit: BoxFit.cover)
            else if (savedPath != null &&
                savedPath.isNotEmpty &&
                !savedPath.startsWith('local://'))
              FutureBuilder<String?>(
                future: widget.services.imageStorageRepository
                    .getSignedUrl(savedPath),
                builder: (ctx, snap) {
                  if (snap.hasData && snap.data != null) {
                    return Image.network(snap.data!, fit: BoxFit.cover);
                  }
                  return _emptyPhotoContent(context, type, canEdit);
                },
              )
            else
              _emptyPhotoContent(context, type, canEdit),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        type.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (canEdit)
                      const Icon(
                        LucideIcons.upload,
                        size: 12,
                        color: Colors.white,
                      )
                    else
                      const Icon(
                        LucideIcons.lock,
                        size: 12,
                        color: Colors.white70,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyPhotoContent(
    BuildContext context,
    EvidenceType type,
    bool canEdit,
  ) {
    final p = context.palette;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          canEdit ? LucideIcons.camera : LucideIcons.lock,
          size: 20,
          color: p.textMuted,
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            canEdit ? 'Ketuk untuk pilih foto' : 'Belum diunggah',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

