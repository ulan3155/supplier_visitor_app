import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/identity_type.dart';
import '../../models/visit.dart';
import '../../models/visitor_card.dart';
import '../../models/visitor_profile.dart';
import '../../repositories/image_storage_repository.dart';
import '../../widgets/qr_scanner_dialog.dart';
import '../../widgets/visitor_card_badge.dart';

/// Check-in screen (`Tambah Kunjungan`):
/// Visitor identity -> Visit purpose & target -> ID collateral (KTP/SIM/Paspor/etc.) ->
/// VISITOR card assignment (dropdown or QR scan) -> Validation (`Data lengkap?`).
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.cards,
    required this.recentVisits,
    required this.visitors,
    required this.onSaved,
  });

  final AppServices services;
  final AppUser currentUser;
  final List<VisitorCard> cards;
  final List<Visit> recentVisits;
  final List<VisitorProfile> visitors;
  final VoidCallback onSaved;

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  static const List<String> _purposePresets = [
    'Tamu / Meeting',
    'Vendor / Teknisi',
    'Kurir / Ekspedisi',
    'Kontraktor',
  ];

  final _visitorNameCtrl = TextEditingController();
  final _companyNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _hostTargetCtrl = TextEditingController();
  final _vehiclePlateCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _idTypeOtherCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final Map<EvidenceType, Uint8List> _pendingPhotos = {};

  IdentityType _guaranteedIdType = IdentityType.ktp;
  bool _ktpGuaranteed = false;
  String? _selectedCardId;
  VisitorProfile? _linkedVisitor;
  bool _submitting = false;
  VisitValidationResult? _validation;

  @override
  void dispose() {
    _visitorNameCtrl.dispose();
    _companyNameCtrl.dispose();
    _phoneCtrl.dispose();
    _purposeCtrl.dispose();
    _hostTargetCtrl.dispose();
    _vehiclePlateCtrl.dispose();
    _notesCtrl.dispose();
    _idTypeOtherCtrl.dispose();
    super.dispose();
  }

  List<VisitorCard> get _availableCards =>
      widget.cards.where((c) => c.isAvailable).toList();

  VisitorCard? get _selectedCard {
    if (_selectedCardId == null) return null;
    for (final c in _availableCards) {
      if (c.id == _selectedCardId) return c;
    }
    return null;
  }

  Future<void> _scanCardQr() async {
    final code = await QrScannerDialog.show(
      context,
      title: 'Scan QR kartu VISITOR',
      subtitle: 'Scan kartu VISITOR yang akan diserahkan ke pengunjung.',
    );
    if (code == null || !mounted) return;

    final match = widget.cards.where((c) => c.cardNumber == code).firstOrNull;
    if (match == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kartu $code tidak ada di Master Kartu VISITOR')),
      );
      return;
    }
    if (!match.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kartu ${match.cardNumber} sedang ${match.status.label}. Pilih kartu lain.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _selectedCardId = match.id;
      _validation = null;
    });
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih foto: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    final card = _selectedCard;

    final preDraft = VisitDraft(
      visitorName: _visitorNameCtrl.text,
      companyName: _companyNameCtrl.text,
      phoneNumber: _phoneCtrl.text,
      visitPurpose: _purposeCtrl.text,
      hostTarget: _hostTargetCtrl.text,
      guaranteedIdType: _guaranteedIdType,
      guaranteedIdTypeOther: _idTypeOtherCtrl.text,
      ktpGuaranteed: _ktpGuaranteed,
      visitorCardId: card?.id ?? '',
      visitorCardNumber: card?.cardNumber ?? '',
      vehiclePlate: _vehiclePlateCtrl.text,
      notes: _notesCtrl.text,
    );

    final result = VisitValidator.validateDraft(preDraft);
    if (!result.isValid) {
      setState(() => _validation = result);
      return;
    }

    setState(() {
      _submitting = true;
      _validation = null;
    });

    try {
      final visitId = DateTime.now().millisecondsSinceEpoch.toString();
      String? ktpPath;
      String? vehiclePath;

      for (final entry in _pendingPhotos.entries) {
        final uploaded = await widget.services.imageStorageRepository
            .uploadEvidence(
          visitId: visitId,
          type: entry.key,
          rawBytes: entry.value,
        );
        switch (entry.key) {
          case EvidenceType.ktp:
            ktpPath = uploaded;
          case EvidenceType.kendaraan:
            vehiclePath = uploaded;
          case EvidenceType.ktpJangkaPanjang:
          case EvidenceType.wajahJangkaPanjang:
          case EvidenceType.platJangkaPendek:
          case EvidenceType.kendaraanJangkaPendek:
            break;
        }
      }

      final finalDraft = VisitDraft(
        visitorName: _visitorNameCtrl.text,
        companyName: _companyNameCtrl.text,
        phoneNumber: _phoneCtrl.text,
        visitPurpose: _purposeCtrl.text,
        hostTarget: _hostTargetCtrl.text,
        guaranteedIdType: _guaranteedIdType,
        guaranteedIdTypeOther: _idTypeOtherCtrl.text,
        ktpGuaranteed: _ktpGuaranteed,
        visitorCardId: card!.id,
        visitorCardNumber: card.cardNumber,
        vehiclePlate: _vehiclePlateCtrl.text,
        notes: _notesCtrl.text,
        ktpPhotoPath: ktpPath,
        vehiclePhotoPath: vehiclePath,
      );

      final savedVisit = await widget.services.visitRepository.checkIn(
        draft: finalDraft,
        officer: widget.currentUser,
        forcedVisitId: visitId,
      );

      if (_linkedVisitor != null) {
        await widget.services.visitorRepository.recordVisitCheckIn(
          visitor: _linkedVisitor!,
          actor: widget.currentUser,
          activePhone: _phoneCtrl.text,
          vehiclePlate: _vehiclePlateCtrl.text,
          vehiclePhotoPath: vehiclePath,
        );
      }

      if (!mounted) return;
      _resetForm();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data tersimpan · Kartu ${savedVisit.visitorCardNumber} status Dipinjam',
          ),
        ),
      );
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceFirst('Exception: ', ''),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _resetForm() {
    _visitorNameCtrl.clear();
    _companyNameCtrl.clear();
    _phoneCtrl.clear();
    _purposeCtrl.clear();
    _hostTargetCtrl.clear();
    _vehiclePlateCtrl.clear();
    _notesCtrl.clear();
    _idTypeOtherCtrl.clear();
    setState(() {
      _guaranteedIdType = IdentityType.ktp;
      _ktpGuaranteed = false;
      _selectedCardId = null;
      _linkedVisitor = null;
      _pendingPhotos.clear();
      _validation = null;
    });
  }

  void _applyVisitorProfile(VisitorProfile v) {
    setState(() {
      _linkedVisitor = v;
      _visitorNameCtrl.text = v.fullName;
      _companyNameCtrl.text = v.companyName;
      _phoneCtrl.text = v.activePhone;
      _guaranteedIdType = v.idType;
      _idTypeOtherCtrl.text = v.idTypeOther;
      if (v.vehiclePlate.isNotEmpty) {
        _vehiclePlateCtrl.text = v.vehiclePlate;
      }
    });
  }

  void _applyRecentVisitor(Visit v) {
    setState(() {
      _linkedVisitor = null;
      _visitorNameCtrl.text = v.visitorName;
      _companyNameCtrl.text = v.companyName;
      _phoneCtrl.text = v.phoneNumber;
      _guaranteedIdType = v.guaranteedIdType;
      _idTypeOtherCtrl.text = v.guaranteedIdTypeOther;
      if (v.vehiclePlate.isNotEmpty) {
        _vehiclePlateCtrl.text = v.vehiclePlate;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final errors = _validation?.fieldErrors ?? const <String, String>{};

    // Unique recent visitors for 1-tap autocomplete
    final seenVisitors = <String>{};
    final quickVisitors = <Visit>[];
    for (final v in widget.recentVisits) {
      final key = '${v.visitorName.toLowerCase()}|${v.companyName.toLowerCase()}';
      if (seenVisitors.add(key)) {
        quickVisitors.add(v);
        if (quickVisitors.length == 5) break;
      }
    }

    final activeIdLabel =
        _guaranteedIdType.displayLabel(_idTypeOtherCtrl.text);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tambah Kunjungan Visitor', style: textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(
                'Catat identitas pengunjung, keperluan kunjungan, jaminan tanda pengenal (KTP/SIM/Paspor/lainnya), dan kartu VISITOR yang diserahkan.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 20),

              if (_validation != null && !_validation!.isValid) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.dangerTint,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    border: Border.all(color: p.danger.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.triangleAlert, size: 18, color: p.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _validation!.summaryMessage ?? 'Data belum lengkap',
                          style: textTheme.bodyMedium?.copyWith(
                            color: p.danger,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (widget.visitors.isNotEmpty) ...[
                Text('Pilih dari Data Visitor', style: textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.visitors.take(6).map((v) {
                    return ActionChip(
                      label: Text(
                        v.isBlacklisted
                            ? '${v.fullName} (BLACKLIST)'
                            : '${v.fullName} · ${v.companyName}',
                      ),
                      onPressed: () => _applyVisitorProfile(v),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],

              if (_linkedVisitor != null && _linkedVisitor!.isBlacklisted) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.dangerTint,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    border: Border.all(color: p.danger.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.shieldAlert, size: 18, color: p.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Peringatan: ${_linkedVisitor!.fullName} berstatus BLACKLIST oleh Admin / Supervisor.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: p.danger,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (quickVisitors.isNotEmpty) ...[
                Text('Pengunjung sering datang', style: textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: quickVisitors.map((v) {
                    return ActionChip(
                      label: Text('${v.visitorName} · ${v.companyName}'),
                      onPressed: () => _applyRecentVisitor(v),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
              ],

              // Section 1: Data Pengunjung
              _FormSection(
                title: 'Data pengunjung',
                subtitle: 'Identitas tamu, vendor, atau kurir yang melapor ke pos',
                child: Column(
                  children: [
                    _ResponsivePair(
                      left: TextField(
                        controller: _visitorNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Nama pengunjung *',
                          hintText: 'Contoh: Ahmad Fauzi',
                          errorText: errors['visitorName'],
                        ),
                      ),
                      right: TextField(
                        controller: _companyNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Instansi / perusahaan *',
                          hintText: 'Contoh: PT Karya Mandiri',
                          errorText: errors['companyName'],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ResponsivePair(
                      left: TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'No. HP *',
                          hintText: '081234567890',
                          errorText: errors['phoneNumber'],
                        ),
                      ),
                      right: TextField(
                        controller: _vehiclePlateCtrl,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.next,
                        style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: 'No. Polisi / plat kendaraan',
                          hintText: 'B 9241 TXU',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 2: Keperluan & Tujuan Kunjungan
              _FormSection(
                title: 'Keperluan & tujuan kunjungan',
                subtitle: 'Alasan kunjungan dan divisi atau pihak yang ditemui',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _purposePresets.map((preset) {
                        return ActionChip(
                          label: Text(preset),
                          onPressed: () =>
                              setState(() => _purposeCtrl.text = preset),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    _ResponsivePair(
                      left: TextField(
                        controller: _purposeCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Keperluan kunjungan *',
                          hintText: 'Contoh: Meeting HRD / Maintenance AC',
                          errorText: errors['visitPurpose'],
                        ),
                      ),
                      right: TextField(
                        controller: _hostTargetCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Tujuan / menemui (opsional)',
                          hintText: 'Contoh: Bpk. Andi (Operasional)',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Catatan pos security (opsional)',
                        hintText: 'Area tujuan atau catatan pemeriksaan keamanan',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 3: Jaminan Tanda Pengenal & Kartu VISITOR
              _FormSection(
                title: 'Jaminan tanda pengenal & kartu VISITOR',
                subtitle:
                    'Pilih jenis tanda pengenal jaminan (KTP, SIM, Paspor, dll.) dan kartu VISITOR yang tersedia',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ResponsivePair(
                      left: DropdownButtonFormField<IdentityType>(
                        initialValue: _guaranteedIdType,
                        decoration: const InputDecoration(
                          labelText: 'Jenis tanda pengenal jaminan *',
                        ),
                        items: IdentityType.values
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.label),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _guaranteedIdType = val);
                          }
                        },
                      ),
                      right: _guaranteedIdType == IdentityType.lainnya
                          ? TextField(
                              controller: _idTypeOtherCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: 'Sebutkan tanda pengenal *',
                                hintText: 'Contoh: KTA, Kartu Pegawai',
                                errorText: errors['guaranteedIdTypeOther'],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: errors.containsKey('ktpGuaranteed')
                              ? p.danger
                              : p.border,
                        ),
                      ),
                      child: CheckboxListTile(
                        value: _ktpGuaranteed,
                        onChanged: (v) =>
                            setState(() => _ktpGuaranteed = v ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          '$activeIdLabel pengunjung telah diterima sebagai jaminan di pos *',
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: errors['ktpGuaranteed'] != null
                            ? Text(
                                errors['ktpGuaranteed']!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: p.danger,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedCard?.id,
                            decoration: InputDecoration(
                              labelText: 'Pilih nomor kartu VISITOR *',
                              errorText: errors['visitorCard'],
                            ),
                            hint: Text(
                              _availableCards.isEmpty
                                  ? 'Tidak ada kartu tersedia'
                                  : 'Pilih dari ${_availableCards.length} kartu tersedia',
                            ),
                            items: _availableCards.map((c) {
                              return DropdownMenuItem<String>(
                                value: c.id,
                                child: Row(
                                  children: [
                                    VisitorCardBadge(
                                      cardNumber: c.cardNumber,
                                      tone: BadgeTone.completed,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Tersedia',
                                      style: textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: _availableCards.isEmpty
                                ? null
                                : (val) => setState(() => _selectedCardId = val),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: _scanCardQr,
                          icon: const Icon(LucideIcons.qrCode, size: 16),
                          label: const Text('Scan QR'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 4: Foto Bukti (Opsional)
              _FormSection(
                title: 'Foto bukti internal (opsional)',
                subtitle: widget.services.imageStorageRepository
                        .isCloudStorageConfigured
                    ? 'Terkompresi otomatis & diunggah ke Supabase Storage privat'
                    : 'Mode Firebase-only: tersimpan sebagai pratinjau lokal sampai Supabase Storage dihubungkan',
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: const [
                    EvidenceType.ktp,
                    EvidenceType.kendaraan,
                  ].map((type) {
                    final bytes = _pendingPhotos[type];
                    return InkWell(
                      onTap: () => _pickPhoto(type),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 156,
                        height: 108,
                        decoration: BoxDecoration(
                          color: p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: bytes != null
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.memory(bytes, fit: BoxFit.cover),
                                  Positioned(
                                    right: 4,
                                    top: 4,
                                    child: Material(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(6),
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => _pendingPhotos.remove(type),
                                        ),
                                        child: const Padding(
                                          padding: EdgeInsets.all(4),
                                          child: Icon(
                                            LucideIcons.x,
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      color: Colors.black54,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        type.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    LucideIcons.camera,
                                    size: 18,
                                    color: p.textMuted,
                                  ),
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      type.label,
                                      textAlign: TextAlign.center,
                                      style: textTheme.labelSmall,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _submitting ? null : _resetForm,
                    child: const Text('Reset form'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.isDarkShift ? p.canvas : p.accentOn,
                            ),
                          )
                        : const Icon(LucideIcons.check, size: 16),
                    label: const Text('Simpan & Pinjamkan Kartu'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: textTheme.bodySmall),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ResponsivePair extends StatelessWidget {
  const _ResponsivePair({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            children: [
              left,
              const SizedBox(height: 12),
              right,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}
