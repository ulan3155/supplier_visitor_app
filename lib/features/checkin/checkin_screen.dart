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
/// Supports 3 operational modes:
/// 1) `Reguler`: strict ID collateral + VISITOR card required.
/// 2) `Instansi / Setempat`: RT/RW, Kelurahan, Babinsa, Dinas (card & ID optional).
/// 3) `Aparat / Darurat`: Police operation/raid, fire, ambulance (fast log, no card/ID required).
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.cards,
    required this.recentVisits,
    required this.onSaved,
  });

  final AppServices services;
  final AppUser currentUser;
  final List<VisitorCard> cards;
  final List<Visit> recentVisits;
  final VoidCallback onSaved;

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  static const Map<VisitCategory, List<String>> _purposePresetsByCategory = {
    VisitCategory.reguler: [
      'Tamu / Meeting',
      'Vendor / Teknisi',
      'Kurir / Ekspedisi',
      'Kontraktor',
    ],
    VisitCategory.instansi: [
      'Kunjungan RT / RW & Kelurahan',
      'Koordinasi Babinsa / Bhabinkamtibmas',
      'Inspeksi Dinas / Instansi',
      'Kunjungan Tokoh Masyarakat',
    ],
    VisitCategory.darurat: [
      'Operasi / Pemeriksaan Polisi',
      'Penanganan Darurat / Medis',
      'Pemadam Kebakaran (Damkar)',
      'Sidak / Surat Perintah Aparat',
    ],
  };

  final _visitorNameCtrl = TextEditingController();
  final _companyNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _hostTargetCtrl = TextEditingController();
  final _vehiclePlateCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _idTypeOtherCtrl = TextEditingController();
  final _personCountCtrl = TextEditingController(text: '1');
  final _officialLetterCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final Map<EvidenceType, Uint8List> _pendingPhotos = {};

  VisitCategory _category = VisitCategory.reguler;
  IdentityType _guaranteedIdType = IdentityType.ktp;
  bool _ktpGuaranteed = false;
  String? _selectedCardId;
  bool _useInstansiCards = false;
  final List<String> _selectedInstansiCardIds = [];
  VisitorProfile? _linkedVisitor;
  List<VisitorProfile> _quickVisitors = const [];
  bool _submitting = false;
  VisitValidationResult? _validation;

  @override
  void initState() {
    super.initState();
    _loadQuickVisitors();
  }

  Future<void> _loadQuickVisitors() async {
    try {
      final list = await widget.services.visitorRepository
          .fetchQuickVisitors(limit: 12);
      if (mounted) setState(() => _quickVisitors = list);
    } catch (_) {
      // Non-blocking quick suggestions.
    }
  }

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
    _personCountCtrl.dispose();
    _officialLetterCtrl.dispose();
    super.dispose();
  }

  bool get _isRegular => _category == VisitCategory.reguler;
  bool get _isDarurat => _category == VisitCategory.darurat;

  List<VisitorCard> get _availableCards =>
      widget.cards.where((c) => c.isAvailable).toList();

  VisitorCard? get _selectedCard {
    if (_selectedCardId == null) return null;
    for (final c in _availableCards) {
      if (c.id == _selectedCardId) return c;
    }
    return null;
  }

  int get _parsedPersonCount {
    final v = int.tryParse(_personCountCtrl.text.trim()) ?? 1;
    return v.clamp(1, 500);
  }

  List<VisitorCard> get _selectedInstansiCards {
    final availableMap = {for (final c in _availableCards) c.id: c};
    return _selectedInstansiCardIds
        .map((id) => availableMap[id])
        .whereType<VisitorCard>()
        .toList();
  }

  void _setPersonCount(int count) {
    final clamped = count.clamp(1, 500);
    setState(() {
      _personCountCtrl.text = '$clamped';
      if (_selectedInstansiCardIds.length > clamped) {
        _selectedInstansiCardIds.removeRange(
          clamped,
          _selectedInstansiCardIds.length,
        );
      }
    });
  }

  void _toggleInstansiCard(VisitorCard card) {
    setState(() {
      _validation = null;
      if (_selectedInstansiCardIds.contains(card.id)) {
        _selectedInstansiCardIds.remove(card.id);
      } else {
        if (_selectedInstansiCardIds.length >= 50) return;
        _selectedInstansiCardIds.add(card.id);
        if (_selectedInstansiCardIds.length > _parsedPersonCount) {
          _personCountCtrl.text = '${_selectedInstansiCardIds.length}';
        }
      }
    });
  }

  void _autoPickInstansiCards() {
    final target = _parsedPersonCount.clamp(1, 50);
    final picked = _availableCards.take(target).map((c) => c.id).toList();
    setState(() {
      _validation = null;
      _selectedInstansiCardIds
        ..clear()
        ..addAll(picked);
    });
    if (picked.length < target && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Hanya ${picked.length} kartu yang tersedia saat ini dari $target personel',
          ),
        ),
      );
    }
  }

  void _switchCategory(VisitCategory next) {
    if (_category == next) return;
    setState(() {
      _category = next;
      _validation = null;
      if (next == VisitCategory.darurat) {
        _ktpGuaranteed = false;
        _selectedCardId = null;
        _useInstansiCards = false;
        _selectedInstansiCardIds.clear();
        _linkedVisitor = null;
      } else if (next == VisitCategory.reguler) {
        _useInstansiCards = false;
        _selectedInstansiCardIds.clear();
      } else if (next == VisitCategory.instansi) {
        _selectedCardId = null;
      }
    });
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
      if (_category == VisitCategory.instansi) {
        _useInstansiCards = true;
        if (!_selectedInstansiCardIds.contains(match.id)) {
          _selectedInstansiCardIds.add(match.id);
          if (_selectedInstansiCardIds.length > _parsedPersonCount) {
            _personCountCtrl.text = '${_selectedInstansiCardIds.length}';
          }
        }
      } else {
        _selectedCardId = match.id;
      }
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
    final parsedCount = _parsedPersonCount;
    final List<VisitorCard> chosenCards;
    if (_isRegular) {
      chosenCards = _selectedCard != null ? [_selectedCard!] : const [];
    } else if (_category == VisitCategory.instansi && _useInstansiCards) {
      chosenCards = _selectedInstansiCards;
    } else {
      chosenCards = const [];
    }
    final chosenIds = chosenCards.map((c) => c.id).toList();
    final chosenNums = chosenCards.map((c) => c.cardNumber).toList();

    final preDraft = VisitDraft(
      visitCategory: _category,
      personCount: parsedCount,
      officialLetterNumber: _officialLetterCtrl.text,
      visitorName: _visitorNameCtrl.text,
      companyName: _companyNameCtrl.text,
      phoneNumber: _phoneCtrl.text,
      visitPurpose: _purposeCtrl.text,
      hostTarget: _hostTargetCtrl.text,
      guaranteedIdType: _guaranteedIdType,
      guaranteedIdTypeOther: _idTypeOtherCtrl.text,
      ktpGuaranteed: _isDarurat ? false : _ktpGuaranteed,
      visitorCardId: chosenIds.isEmpty ? '' : chosenIds.first,
      visitorCardNumber: chosenNums.isEmpty ? '' : chosenNums.first,
      visitorCardIds: chosenIds,
      visitorCardNumbers: chosenNums,
      requireVisitorCard:
          _category == VisitCategory.instansi && _useInstansiCards,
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
        visitCategory: _category,
        personCount: parsedCount,
        officialLetterNumber: _officialLetterCtrl.text,
        visitorName: _visitorNameCtrl.text,
        companyName: _companyNameCtrl.text,
        phoneNumber: _phoneCtrl.text,
        visitPurpose: _purposeCtrl.text,
        hostTarget: _hostTargetCtrl.text,
        guaranteedIdType: _guaranteedIdType,
        guaranteedIdTypeOther: _idTypeOtherCtrl.text,
        ktpGuaranteed: _isDarurat ? false : _ktpGuaranteed,
        visitorCardId: chosenIds.isEmpty ? '' : chosenIds.first,
        visitorCardNumber: chosenNums.isEmpty ? '' : chosenNums.first,
        visitorCardIds: chosenIds,
        visitorCardNumbers: chosenNums,
        requireVisitorCard:
            _category == VisitCategory.instansi && _useInstansiCards,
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

      if (_linkedVisitor != null && _isRegular) {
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
      final msg = savedVisit.hasVisitorCard
          ? 'Data tersimpan · Kartu ${savedVisit.allCardsSummary} status Dipinjam'
          : 'Log ${savedVisit.visitCategory.label} tersimpan (${savedVisit.displayCardTag})';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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
    _personCountCtrl.text = '1';
    _officialLetterCtrl.clear();
    setState(() {
      _guaranteedIdType = IdentityType.ktp;
      _ktpGuaranteed = false;
      _selectedCardId = null;
      _useInstansiCards = false;
      _selectedInstansiCardIds.clear();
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
    final presets = _purposePresetsByCategory[_category] ?? const <String>[];

    // Unique recent regular visitors for 1-tap autocomplete
    final seenVisitors = <String>{};
    final quickVisitors = <Visit>[];
    if (_isRegular) {
      for (final v in widget.recentVisits) {
        if (v.visitCategory != VisitCategory.reguler) continue;
        final key =
            '${v.visitorName.toLowerCase()}|${v.companyName.toLowerCase()}';
        if (seenVisitors.add(key)) {
          quickVisitors.add(v);
          if (quickVisitors.length == 5) break;
        }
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
              Text('Tambah Kunjungan & Log Pos', style: textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(
                'Pilih kategori kunjungan agar aturan kartu VISITOR dan jaminan sesuai prosedur lapangan.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 20),

              // Category selector cards (Reguler / Instansi Setempat / Aparat & Darurat)
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 680 ? 3 : 1;
                  const gap = 10.0;
                  final width =
                      (constraints.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: VisitCategory.values.map((cat) {
                      final selected = _category == cat;
                      final accentColor = cat == VisitCategory.darurat
                          ? p.danger
                          : p.accent;
                      final icon = switch (cat) {
                        VisitCategory.reguler => LucideIcons.userCheck,
                        VisitCategory.instansi => LucideIcons.landmark,
                        VisitCategory.darurat => LucideIcons.siren,
                      };
                      return SizedBox(
                        width: width,
                        child: InkWell(
                          onTap: () => _switchCategory(cat),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: selected ? p.surfaceActive : p.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected ? accentColor : p.border,
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  icon,
                                  size: 18,
                                  color: selected ? accentColor : p.textMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cat.label,
                                        style: textTheme.titleSmall?.copyWith(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        cat.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall,
                                      ),
                                    ],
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
              ),
              const SizedBox(height: 16),

              if (_isDarurat) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.dangerTint,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    border: Border.all(color: p.danger.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.siren, size: 18, color: p.danger),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Mode Aparat / Darurat: tidak memerlukan jaminan identitas atau kartu VISITOR. Catat kesatuan/instansi, keterangan kejadian, jumlah personel, dan nomor surat perintah (jika ada) untuk arsip laporan pos.',
                          style: textTheme.bodySmall?.copyWith(color: p.danger),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else if (_category == VisitCategory.instansi) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.accentTint,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    border: Border.all(color: p.accent.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.landmark, size: 18, color: p.accentInk),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Mode Instansi / Daerah Setempat: jaminan identitas dan kartu VISITOR bersifat opsional. Cukup catat perwakilan, instansi (RT/RW, Kelurahan, Babinsa, Dinas), dan nomor surat tugas bila ada.',
                          style:
                              textTheme.bodySmall?.copyWith(color: p.accentInk),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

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

              if (_isRegular && _quickVisitors.isNotEmpty) ...[
                Text('Pilih dari Data Visitor', style: textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickVisitors.take(6).map((v) {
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

              // Section 1: Identitas Pengunjung / Tim
              _FormSection(
                title: _isRegular
                    ? 'Data pengunjung'
                    : (_isDarurat
                        ? 'Data kesatuan / tim aparat'
                        : 'Data perwakilan instansi'),
                subtitle: _isRegular
                    ? 'Identitas tamu, vendor, atau kurir yang melapor ke pos'
                    : 'Catat nama kesatuan/instansi, perwakilan (jika ada), dan jumlah personel',
                child: Column(
                  children: [
                    _ResponsivePair(
                      left: TextField(
                        controller: _companyNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: _isRegular
                              ? 'Instansi / perusahaan *'
                              : (_isDarurat
                                  ? 'Kesatuan / instansi *'
                                  : 'Instansi / wilayah setempat *'),
                          hintText: switch (_category) {
                            VisitCategory.reguler => 'Contoh: PT Karya Mandiri',
                            VisitCategory.instansi =>
                              'Contoh: Kelurahan Sukamaju / Babinsa',
                            VisitCategory.darurat =>
                              'Contoh: Polres Metro / Damkar Sektor 2',
                          },
                          errorText: errors['companyName'],
                        ),
                      ),
                      right: TextField(
                        controller: _visitorNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: _isRegular
                              ? 'Nama pengunjung *'
                              : 'Nama pimpinan / perwakilan (opsional)',
                          hintText: _isRegular
                              ? 'Contoh: Ahmad Fauzi'
                              : 'Kosongkan jika tim tidak menyebutkan nama',
                          errorText: errors['visitorName'],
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
                          labelText: _isRegular
                              ? 'No. HP *'
                              : 'No. HP / kontak (opsional)',
                          hintText: '081234567890',
                          errorText: errors['phoneNumber'],
                        ),
                      ),
                      right: TextField(
                        controller: _vehiclePlateCtrl,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.next,
                        style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: _isDarurat
                              ? 'Plat kendaraan dinas (opsional)'
                              : 'No. Polisi / plat kendaraan',
                          hintText: _isDarurat ? '1234-VII / B 9241 TXU' : 'B 9241 TXU',
                        ),
                      ),
                    ),
                    if (!_isRegular) ...[
                      const SizedBox(height: 12),
                      _ResponsivePair(
                        left: TextField(
                          controller: _personCountCtrl,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() {}),
                          style:
                              AppTheme.mono(color: p.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            labelText: 'Jumlah orang / personel',
                            hintText: '1',
                            errorText: errors['personCount'],
                          ),
                        ),
                        right: TextField(
                          controller: _officialLetterCtrl,
                          textInputAction: TextInputAction.next,
                          style:
                              AppTheme.mono(color: p.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            labelText: _isDarurat
                                ? 'No. Surat Perintah / Tugas (opsional)'
                                : 'No. Surat Tugas / Undangan (opsional)',
                            hintText: 'SPRIN / ST-045/XII',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Section 2: Keperluan & Tujuan
              _FormSection(
                title: _isDarurat
                    ? 'Keterangan kejadian / operasi'
                    : 'Keperluan & tujuan kunjungan',
                subtitle: _isDarurat
                    ? 'Ringkasan kejadian atau area yang diperiksa untuk berita acara pos'
                    : 'Alasan kunjungan dan divisi atau pihak yang ditemui',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: presets.map((preset) {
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
                          labelText: _isDarurat
                              ? 'Keterangan kejadian / operasi *'
                              : 'Keperluan kunjungan *',
                          hintText: _isDarurat
                              ? 'Contoh: Pemeriksaan surat perintah dari Polres'
                              : 'Contoh: Meeting HRD / Koordinasi keamanan',
                          errorText: errors['visitPurpose'],
                        ),
                      ),
                      right: TextField(
                        controller: _hostTargetCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: _isDarurat
                              ? 'Area / penanggung jawab internal'
                              : 'Tujuan / menemui (opsional)',
                          hintText: _isDarurat
                              ? 'Contoh: Gedung B · Didampingi Manager'
                              : 'Contoh: Bpk. Andi (Operasional)',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: _isDarurat
                            ? 'Kronologi singkat / catatan insiden'
                            : 'Catatan pos security (opsional)',
                        hintText: _isDarurat
                            ? 'Catat kondisi gerbang, pendampingan manajemen, dll.'
                            : 'Area tujuan atau catatan pemeriksaan keamanan',
                      ),
                    ),
                  ],
                ),
              ),

              // Section 3: Jaminan & Kartu VISITOR (required for reguler, optional for instansi, skipped for darurat)
              if (!_isDarurat) ...[
                const SizedBox(height: 16),
                _FormSection(
                  title: _isRegular
                      ? 'Jaminan tanda pengenal & kartu VISITOR'
                      : 'Jaminan tanda pengenal & kartu VISITOR (opsional)',
                  subtitle: _isRegular
                      ? 'Pilih jenis tanda pengenal jaminan (KTP, SIM, Paspor, dll.) dan kartu VISITOR yang tersedia'
                      : 'Biarkan kosong jika kunjungan instansi langsung didampingi manajemen tanpa penitipan kartu',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ResponsivePair(
                        left: DropdownButtonFormField<IdentityType>(
                          initialValue: _guaranteedIdType,
                          decoration: InputDecoration(
                            labelText: _isRegular
                                ? 'Jenis tanda pengenal jaminan *'
                                : 'Jenis tanda pengenal (opsional)',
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
                            _isRegular
                                ? '$activeIdLabel pengunjung telah diterima sebagai jaminan di pos *'
                                : '$activeIdLabel dititipkan sebagai jaminan (opsional untuk instansi)',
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
                      if (_isRegular)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String?>(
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
                                  return DropdownMenuItem<String?>(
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
                                    : (val) =>
                                        setState(() => _selectedCardId = val),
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
                        )
                      else ...[
                        // Instansi toggle: switch ON to assign 1..N cards for the group
                        Container(
                          decoration: BoxDecoration(
                            color: p.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: errors.containsKey('visitorCard')
                                  ? p.danger
                                  : p.border,
                            ),
                          ),
                          child: SwitchListTile(
                            value: _useInstansiCards,
                            onChanged: (val) {
                              setState(() {
                                _useInstansiCards = val;
                                _validation = null;
                                if (!val) {
                                  _selectedInstansiCardIds.clear();
                                } else if (_selectedInstansiCardIds.isEmpty &&
                                    _availableCards.isNotEmpty) {
                                  final target = _parsedPersonCount.clamp(1, 50);
                                  _selectedInstansiCardIds.addAll(
                                    _availableCards
                                        .take(target)
                                        .map((c) => c.id),
                                  );
                                }
                              });
                            },
                            title: Text(
                              'Pinjamkan kartu VISITOR',
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              _useInstansiCards
                                  ? 'Pilih kartu sesuai jumlah orang/personel (${_selectedInstansiCards.length} dari $_parsedPersonCount orang dipilih)'
                                  : 'Nonaktif — kunjungan dicatat tanpa kartu VISITOR',
                              style: textTheme.bodySmall,
                            ),
                          ),
                        ),
                        if (_useInstansiCards) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: p.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Personel:',
                                      style: textTheme.labelMedium,
                                    ),
                                    IconButton(
                                      onPressed: _parsedPersonCount > 1
                                          ? () => _setPersonCount(
                                              _parsedPersonCount - 1)
                                          : null,
                                      icon: const Icon(LucideIcons.minus, size: 14),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    Text(
                                      '$_parsedPersonCount',
                                      style: AppTheme.mono(
                                        color: p.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: _parsedPersonCount < 50
                                          ? () => _setPersonCount(
                                              _parsedPersonCount + 1)
                                          : null,
                                      icon: const Icon(LucideIcons.plus, size: 14),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _availableCards.isEmpty
                                    ? null
                                    : _autoPickInstansiCards,
                                icon: const Icon(LucideIcons.layers, size: 15),
                                label: Text(
                                  'Pilih otomatis $_parsedPersonCount kartu',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _scanCardQr,
                                icon: const Icon(LucideIcons.qrCode, size: 15),
                                label: const Text('Scan QR'),
                              ),
                            ],
                          ),
                          if (errors['visitorCard'] != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              errors['visitorCard']!,
                              style:
                                  textTheme.bodySmall?.copyWith(color: p.danger),
                            ),
                          ],
                          const SizedBox(height: 12),
                          if (_availableCards.isEmpty)
                            Text(
                              'Tidak ada kartu VISITOR yang tersedia saat ini.',
                              style: textTheme.bodySmall
                                  ?.copyWith(color: p.textMuted),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _availableCards.map((card) {
                                final isPicked =
                                    _selectedInstansiCardIds.contains(card.id);
                                return FilterChip(
                                  selected: isPicked,
                                  label: Text(
                                    card.cardNumber,
                                    style: AppTheme.mono(
                                      color: isPicked
                                          ? p.accentInk
                                          : p.textPrimary,
                                      fontSize: 12,
                                      fontWeight: isPicked
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  onSelected: (_) => _toggleInstansiCard(card),
                                );
                              }).toList(),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Section 4: Foto Bukti (Opsional)
              _FormSection(
                title: _isDarurat
                    ? 'Foto dokumentasi / surat perintah (opsional)'
                    : 'Foto bukti internal (opsional)',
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
                    final label = _isDarurat && type == EvidenceType.ktp
                        ? 'Foto Surat Tugas / Perintah'
                        : type.label;
                    return InkWell(
                      onTap: () => _pickPhoto(type),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 168,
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
                                        label,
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
                                      label,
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
                    style: _isDarurat
                        ? FilledButton.styleFrom(
                            backgroundColor: p.danger,
                            foregroundColor: Colors.white,
                          )
                        : null,
                    icon: _submitting
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _isDarurat
                                  ? Colors.white
                                  : (context.isDarkShift
                                      ? p.canvas
                                      : p.accentOn),
                            ),
                          )
                        : Icon(
                            _isDarurat ? LucideIcons.siren : LucideIcons.check,
                            size: 16,
                          ),
                    label: Text(
                      _isDarurat
                          ? 'Catat Log Aparat / Darurat'
                          : (_isRegular ||
                                  (_useInstansiCards &&
                                      _selectedInstansiCards.isNotEmpty)
                              ? (_selectedInstansiCards.length > 1
                                  ? 'Simpan & Pinjamkan ${_selectedInstansiCards.length} Kartu'
                                  : 'Simpan & Pinjamkan Kartu')
                              : 'Simpan Log Kunjungan'),
                    ),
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
