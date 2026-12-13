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
import '../../widgets/live_camera/live_camera_dialog.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visitor_card_badge.dart';

/// Redesigned 3-Mode Check-In for Digital Office Visitor Management System:
/// 1) Mode 1: Reguler / Perorangan (UU PDP visual ID check, Live Selfie, exact card count == jumlah_orang, privacy consent)
/// 2) Mode 2: Instansi / Rombongan / Dinas (daftar peserta, foto surat tugas, wajah ketua, exact cards OR Kartu Kolektif)
/// 3) Mode 3: Darurat (Fast-Track: Medis, Damkar, Aparat Keamanan, Gangguan Teknis, VIP Mendadak; cards OR Bypass)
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
  static const List<String> _vehicleTypes = [
    'Tanpa Kendaraan',
    'Motor',
    'Mobil',
    'Pick-up / Mobil Box',
    'Truk / Kendaraan Berat',
    'Bus / Minibus',
    'Ambulans / Damkar / Dinas',
    'Sepeda',
    'Lainnya',
  ];

  static const List<String> _picPresets = [
    'Resepsionis / Front Office',
    'HRD & GA',
    'Operasional / Gedung',
    'IT & Teknis',
    'Direksi / Manajemen',
  ];

  static const List<IdentityType> _regulerIdTypes = [
    IdentityType.ktp,
    IdentityType.sim,
    IdentityType.paspor,
    IdentityType.kartuPelajar,
    IdentityType.lainnya,
  ];

  static const List<IdentityType> _instansiIdTypes = [
    IdentityType.idCard,
    IdentityType.ktp,
    IdentityType.sim,
    IdentityType.lainnya,
  ];

  final _visitorNameCtrl = TextEditingController();
  final _companyNameCtrl = TextEditingController();
  final _positionTitleCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _personCountCtrl = TextEditingController(text: '1');
  final _vehiclePlateCtrl = TextEditingController();
  final _hostTargetCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _escortNameCtrl = TextEditingController();
  final _participantListCtrl = TextEditingController();
  final _idTypeOtherCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  VisitCategory _category = VisitCategory.reguler;
  String _emergencyCategory = '';
  String _vehicleType = 'Tanpa Kendaraan';
  IdentityType _idType = IdentityType.ktp;
  bool _idVerifiedVisually = false;
  bool _privacyConsent = false;
  bool _isCollectiveCard = false;
  bool _bypassCard = true;

  final List<String> _selectedCardIds = [];
  Uint8List? _facePhotoBytes;
  Uint8List? _assignmentLetterBytes;

  VisitorProfile? _linkedVisitor;
  List<VisitorProfile> _quickVisitors = const [];
  bool _submitting = false;
  VisitValidationResult? _validation;

  @override
  void initState() {
    super.initState();
    _loadQuickVisitors();
    CameraConnectionStore.instance.addListener(_onCameraStoreChanged);
    CameraConnectionStore.instance.ensureLoaded();
  }

  @override
  void dispose() {
    CameraConnectionStore.instance.removeListener(_onCameraStoreChanged);
    _visitorNameCtrl.dispose();
    _companyNameCtrl.dispose();
    _positionTitleCtrl.dispose();
    _phoneCtrl.dispose();
    _personCountCtrl.dispose();
    _vehiclePlateCtrl.dispose();
    _hostTargetCtrl.dispose();
    _purposeCtrl.dispose();
    _escortNameCtrl.dispose();
    _participantListCtrl.dispose();
    _idTypeOtherCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _onCameraStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadQuickVisitors() async {
    try {
      final list = await widget.services.visitorRepository
          .fetchQuickVisitors(limit: 10);
      if (mounted) setState(() => _quickVisitors = list);
    } catch (_) {
      // Non-blocking quick suggestions.
    }
  }

  int get _personCount {
    final v = int.tryParse(_personCountCtrl.text.trim()) ?? 1;
    return v.clamp(1, 500);
  }

  List<VisitorCard> get _availableCards =>
      widget.cards.where((c) => c.isAvailable).toList();

  List<VisitorCard> get _selectedCards {
    final map = {for (final c in _availableCards) c.id: c};
    return _selectedCardIds.map((id) => map[id]).whereType<VisitorCard>().toList();
  }

  bool get _needsExactCardCount =>
      _category == VisitCategory.reguler ||
      (_category == VisitCategory.instansi && !_isCollectiveCard);

  void _switchCategory(VisitCategory next) {
    if (_category == next) return;
    setState(() {
      _category = next;
      _validation = null;
      _selectedCardIds.clear();
      _linkedVisitor = null;

      if (next == VisitCategory.reguler) {
        _idType = IdentityType.ktp;
        _isCollectiveCard = false;
        _bypassCard = false;
      } else if (next == VisitCategory.instansi) {
        _idType = IdentityType.idCard;
        _bypassCard = false;
      } else if (next == VisitCategory.darurat) {
        _bypassCard = true;
        _isCollectiveCard = false;
        if (_escortNameCtrl.text.trim().isEmpty) {
          _escortNameCtrl.text = widget.currentUser.name;
        }
      }
    });
  }

  void _setPersonCount(int next) {
    final clamped = next.clamp(1, 500);
    setState(() {
      _personCountCtrl.text = '$clamped';
      if (_needsExactCardCount && _selectedCardIds.length > clamped) {
        _selectedCardIds.removeRange(clamped, _selectedCardIds.length);
      }
      _validation = null;
    });
  }

  void _selectSingleCardFromDropdown(String? cardId) {
    setState(() {
      _validation = null;
      _selectedCardIds.clear();
      if (cardId != null && cardId.isNotEmpty) {
        _selectedCardIds.add(cardId);
      }
    });
  }

  void _addCardFromDropdown(String? cardId) {
    if (cardId == null || cardId.isEmpty) return;
    setState(() {
      _validation = null;
      if (!_selectedCardIds.contains(cardId) && _selectedCardIds.length < 50) {
        _selectedCardIds.add(cardId);
        if (_needsExactCardCount && _selectedCardIds.length > _personCount) {
          _personCountCtrl.text = '${_selectedCardIds.length}';
        }
      }
    });
  }

  void _removeSelectedCard(String cardId) {
    setState(() {
      _validation = null;
      _selectedCardIds.remove(cardId);
    });
  }

  void _autoPickCards() {
    final target = _personCount.clamp(1, 50);
    final picked = _availableCards.take(target).map((c) => c.id).toList();
    setState(() {
      _validation = null;
      _selectedCardIds
        ..clear()
        ..addAll(picked);
    });
    if (picked.length < target && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tersedia ${picked.length} kartu dari $target orang yang dibutuhkan',
          ),
        ),
      );
    }
  }

  Future<void> _connectCamera() async {
    final connected = await LiveCameraDialog.connectCamera(context);
    if (connected && mounted) {
      final label = CameraConnectionStore.instance.deviceLabel ?? 'Kamera';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kamera terhubung: $label')),
      );
    }
  }

  Future<void> _captureLiveSelfie({required bool preferCamera}) async {
    try {
      Uint8List? bytes;
      if (preferCamera) {
        bytes = await LiveCameraDialog.capturePhoto(
          context,
          title: _facePhotoBytes == null
              ? 'Ambil Foto Wajah (Live Kamera)'
              : 'Ambil Ulang Foto Wajah',
          subtitle: 'Pastikan wajah pengunjung terlihat jelas lalu tekan Ambil Foto.',
          preferFrontCamera: true,
        );
      } else {
        final file = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1280,
          imageQuality: 82,
        );
        if (file != null) {
          bytes = await file.readAsBytes();
        }
      }
      if (bytes == null || !mounted) return;
      setState(() {
        _facePhotoBytes = bytes;
        _validation = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto wajah: $e')),
        );
      }
    }
  }

  Future<void> _pickAssignmentLetter({required bool fromCamera}) async {
    try {
      Uint8List? bytes;
      if (fromCamera) {
        bytes = await LiveCameraDialog.capturePhoto(
          context,
          title: 'Foto Surat Tugas / SPK',
          subtitle: 'Arahkan kamera ke dokumen surat tugas lalu tekan Ambil Foto.',
          preferFrontCamera: false,
        );
      } else {
        final file = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          imageQuality: 85,
        );
        if (file != null) {
          bytes = await file.readAsBytes();
        }
      }
      if (bytes == null || !mounted) return;
      setState(() => _assignmentLetterBytes = bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto surat tugas: $e')),
        );
      }
    }
  }

  void _applyVisitorProfile(VisitorProfile v) {
    setState(() {
      _linkedVisitor = v;
      _visitorNameCtrl.text = v.fullName;
      _companyNameCtrl.text = v.companyName;
      _phoneCtrl.text = v.activePhone;
      if (v.vehiclePlate.isNotEmpty) {
        _vehiclePlateCtrl.text = v.vehiclePlate;
      }
      if (_vehicleTypes.contains(v.vehicleType)) {
        _vehicleType = v.vehicleType;
      }
      final allowed = _category == VisitCategory.instansi
          ? _instansiIdTypes
          : _regulerIdTypes;
      _idType = allowed.contains(v.idType) ? v.idType : IdentityType.lainnya;
      _idTypeOtherCtrl.text =
          _idType == IdentityType.lainnya ? v.idLabel : '';
    });
  }

  Future<void> _submit() async {
    final chosenCards = (_category == VisitCategory.darurat && _bypassCard)
        ? const <VisitorCard>[]
        : _selectedCards;
    final chosenIds = chosenCards.map((c) => c.id).toList();
    final chosenNums = chosenCards.map((c) => c.cardNumber).toList();

    final preDraft = VisitDraft(
      visitCategory: _category,
      emergencyCategory: _emergencyCategory,
      visitorName: _visitorNameCtrl.text,
      companyName: _companyNameCtrl.text,
      positionTitle: _positionTitleCtrl.text,
      phoneNumber: _phoneCtrl.text,
      personCount: _personCount,
      vehicleType: _category == VisitCategory.reguler ? _vehicleType : '',
      vehiclePlate: _vehiclePlateCtrl.text,
      hostTarget: _hostTargetCtrl.text,
      visitPurpose: _category == VisitCategory.darurat
          ? (_purposeCtrl.text.trim().isEmpty
              ? 'Darurat: $_emergencyCategory'
              : _purposeCtrl.text)
          : _purposeCtrl.text,
      escortName: _escortNameCtrl.text,
      participantList: _participantListCtrl.text,
      guaranteedIdType: _idType,
      guaranteedIdTypeOther: _idTypeOtherCtrl.text,
      idVerifiedVisually: _idVerifiedVisually,
      privacyConsent: _privacyConsent,
      isCollectiveCard:
          _category == VisitCategory.instansi && _isCollectiveCard,
      bypassCard: _category == VisitCategory.darurat && _bypassCard,
      visitorCardId: chosenIds.isEmpty ? '' : chosenIds.first,
      visitorCardNumber: chosenNums.isEmpty ? '' : chosenNums.first,
      visitorCardIds: chosenIds,
      visitorCardNumbers: chosenNums,
      hasFacePhoto: _facePhotoBytes != null,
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
      String? facePath;
      String? letterPath;

      if (_facePhotoBytes != null) {
        facePath = await widget.services.imageStorageRepository.uploadEvidence(
          visitId: visitId,
          type: EvidenceType.fotoWajah,
          rawBytes: _facePhotoBytes!,
        );
      }
      if (_assignmentLetterBytes != null) {
        letterPath =
            await widget.services.imageStorageRepository.uploadEvidence(
          visitId: visitId,
          type: EvidenceType.fotoSuratTugas,
          rawBytes: _assignmentLetterBytes!,
        );
      }

      final finalDraft = VisitDraft(
        visitCategory: preDraft.visitCategory,
        emergencyCategory: preDraft.emergencyCategory,
        visitorName: preDraft.visitorName,
        companyName: preDraft.companyName,
        positionTitle: preDraft.positionTitle,
        phoneNumber: preDraft.phoneNumber,
        personCount: preDraft.personCount,
        vehicleType: preDraft.vehicleType,
        vehiclePlate: preDraft.vehiclePlate,
        hostTarget: preDraft.hostTarget,
        visitPurpose: preDraft.visitPurpose,
        escortName: preDraft.escortName,
        participantList: preDraft.participantList,
        guaranteedIdType: preDraft.guaranteedIdType,
        guaranteedIdTypeOther: preDraft.guaranteedIdTypeOther,
        idVerifiedVisually: preDraft.idVerifiedVisually,
        privacyConsent: preDraft.privacyConsent,
        isCollectiveCard: preDraft.isCollectiveCard,
        bypassCard: preDraft.bypassCard,
        visitorCardId: preDraft.visitorCardId,
        visitorCardNumber: preDraft.visitorCardNumber,
        visitorCardIds: preDraft.visitorCardIds,
        visitorCardNumbers: preDraft.visitorCardNumbers,
        facePhotoPath: facePath,
        assignmentLetterPhotoPath: letterPath,
        hasFacePhoto: facePath != null,
        notes: preDraft.notes,
      );

      final savedVisit = await widget.services.visitRepository.checkIn(
        draft: finalDraft,
        officer: widget.currentUser,
        forcedVisitId: visitId,
      );

      if (_linkedVisitor != null && _category != VisitCategory.darurat) {
        await widget.services.visitorRepository.recordVisitCheckIn(
          visitor: _linkedVisitor!,
          actor: widget.currentUser,
          activePhone: _phoneCtrl.text,
          vehiclePlate: _vehiclePlateCtrl.text,
        );
      }

      if (!mounted) return;
      _resetForm();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedVisit.hasVisitorCard
                ? 'Check-In berhasil · Kartu ${savedVisit.allCardsSummary} aktif'
                : 'Check-In ${savedVisit.visitCategory.label} tercatat (${savedVisit.displayCardTag})',
          ),
        ),
      );
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _resetForm() {
    _visitorNameCtrl.clear();
    _companyNameCtrl.clear();
    _positionTitleCtrl.clear();
    _phoneCtrl.clear();
    _personCountCtrl.text = '1';
    _vehiclePlateCtrl.clear();
    _hostTargetCtrl.clear();
    _purposeCtrl.clear();
    _escortNameCtrl.clear();
    _participantListCtrl.clear();
    _idTypeOtherCtrl.clear();
    _notesCtrl.clear();
    setState(() {
      _emergencyCategory = '';
      _vehicleType = 'Tanpa Kendaraan';
      _idType = _category == VisitCategory.instansi
          ? IdentityType.idCard
          : IdentityType.ktp;
      _idVerifiedVisually = false;
      _privacyConsent = false;
      _isCollectiveCard = false;
      _bypassCard = _category == VisitCategory.darurat;
      _selectedCardIds.clear();
      _facePhotoBytes = null;
      _assignmentLetterBytes = null;
      _linkedVisitor = null;
      _validation = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final errors = _validation?.fieldErrors ?? const <String, String>{};

    return PosPageLayout(
      title: 'Check-In Tamu Digital',
      subtitle:
          'Pilih mode Check-In sesuai kategori tamu (Reguler, Instansi/Rombongan, atau Darurat).',
      children: [
        // 3 Mode Selector
        _buildModeSelector(context),
        const SizedBox(height: 16),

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

              // Quick pick from Master Visitor for Reguler & Instansi
              if (_category != VisitCategory.darurat &&
                  _quickVisitors.isNotEmpty) ...[
                Text(
                  'Isi cepat dari Data Visitor',
                  style: textTheme.labelMedium,
                ),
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
                const SizedBox(height: 16),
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

              // Render mode-specific form body
              if (_category == VisitCategory.reguler)
                ..._buildRegulerForm(context, errors)
              else if (_category == VisitCategory.instansi)
                ..._buildInstansiForm(context, errors)
              else
                ..._buildDaruratForm(context, errors),

              const SizedBox(height: 24),

              // Submit bar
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
                    style: _category == VisitCategory.darurat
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
                              color: _category == VisitCategory.darurat
                                  ? Colors.white
                                  : p.accentOn,
                            ),
                          )
                        : Icon(
                            _category == VisitCategory.darurat
                                ? LucideIcons.siren
                                : LucideIcons.check,
                            size: 16,
                          ),
                    label: Text(_submitLabel),
                  ),
                ],
              ),
      ],
    );
  }

  String get _submitLabel {
    if (_category == VisitCategory.darurat) {
      return _bypassCard
          ? 'Catat Check-In Darurat (Bypass)'
          : 'Catat Darurat & Pinjamkan ${_selectedCards.length} Kartu';
    }
    if (_category == VisitCategory.instansi && _isCollectiveCard) {
      return _selectedCards.isEmpty
          ? 'Check-In Instansi (Tanpa Kartu Satuan)'
          : 'Check-In Instansi (Kartu Kolektif)';
    }
    return _selectedCards.length > 1
        ? 'Check-In & Pinjamkan ${_selectedCards.length} Kartu'
        : 'Simpan Check-In';
  }

  Widget _buildModeSelector(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 680 ? 3 : 1;
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: VisitCategory.values.map((cat) {
            final selected = _category == cat;
            final isDarurat = cat == VisitCategory.darurat;
            final accentColor = isDarurat ? p.danger : p.accent;
            final accentTint = isDarurat ? p.dangerTint : p.accentTint;
            final accentInk = isDarurat ? p.danger : p.accentInk;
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
                    color: selected ? accentTint : p.surface,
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
                        color: selected ? accentInk : p.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.label,
                              style: textTheme.titleSmall?.copyWith(
                                color: selected ? accentInk : p.textPrimary,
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
    );
  }

  // ===========================================================================
  // MODE 1: REGULER / PERORANGAN
  // ===========================================================================
  List<Widget> _buildRegulerForm(
    BuildContext context,
    Map<String, String> errors,
  ) {
    final p = context.palette;

    return [
      _FormSection(
        title: 'Identitas & kontak pengunjung',
        subtitle: 'Data tamu perorangan atau rombongan kecil',
        child: Column(
          children: [
            _ResponsivePair(
              left: TextField(
                controller: _visitorNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama pengunjung *',
                  hintText: 'Nama lengkap sesuai identitas',
                  errorText: errors['visitorName'],
                ),
              ),
              right: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'No. HP *',
                  hintText: '081234567890',
                  errorText: errors['phoneNumber'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: _buildPersonStepperField(
                context,
                label: 'Jumlah orang *',
                errorText: errors['personCount'],
              ),
              right: TextField(
                controller: _companyNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Asal perusahaan / instansi (opsional)',
                  hintText: 'Contoh: PT Karya Mandiri / Pribadi',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Jenis kendaraan (opsional)',
                ),
                items: _vehicleTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _vehicleType = v);
                },
              ),
              right: TextField(
                controller: _vehiclePlateCtrl,
                enabled: _vehicleType != 'Tanpa Kendaraan',
                textCapitalization: TextCapitalization.characters,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Nomor Polisi / Nopol (opsional)',
                  hintText: 'B 1234 XYZ',
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Tujuan & keperluan kunjungan',
        subtitle: 'Orang atau divisi yang dituju serta pendamping internal',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _picPresets.map((div) {
                return ActionChip(
                  label: Text(div),
                  onPressed: () => setState(() => _hostTargetCtrl.text = div),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: TextField(
                controller: _hostTargetCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Tujuan / PIC (orang atau divisi) *',
                  hintText: 'Contoh: Bpk. Andi (HRD)',
                  errorText: errors['hostTarget'],
                ),
              ),
              right: TextField(
                controller: _escortNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Pendamping internal (opsional)',
                  hintText: 'Nama staf pendamping bila ada',
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _purposeCtrl,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Keperluan kunjungan *',
                hintText: 'Contoh: Interview, Meeting proyek, Pengantaran dokumen',
                errorText: errors['visitPurpose'],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      // UU PDP Visual ID Verification + Live Selfie
      _buildVisualIdAndSelfieSection(
        context,
        allowedTypes: _regulerIdTypes,
        selfieTitle: 'Foto wajah (Live Selfie) *',
        selfieHint: 'Ambil foto wajah langsung dengan kamera depan',
        errors: errors,
      ),
      const SizedBox(height: 16),

      // Multi-select VISITOR cards (exact count == jumlah_orang)
      _buildMultiCardSection(
        context,
        title: 'Kartu VISITOR (wajib tepat $_personCount kartu)',
        subtitle:
            'Pilih nomor kartu VISITOR melalui dropdown sejumlah $_personCount orang',
        showCollectiveToggle: false,
        showBypassToggle: false,
        errors: errors,
      ),
    ];
  }

  // ===========================================================================
  // MODE 2: INSTANSI / ROMBONGAN / DINAS
  // ===========================================================================
  List<Widget> _buildInstansiForm(
    BuildContext context,
    Map<String, String> errors,
  ) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return [
      _FormSection(
        title: 'Data instansi & penanggung jawab',
        subtitle: 'Identitas instansi, ketua rombongan, dan jumlah peserta',
        child: Column(
          children: [
            _ResponsivePair(
              left: TextField(
                controller: _companyNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama instansi / dinas *',
                  hintText: 'Contoh: Dinas Tenaga Kerja / Kelurahan',
                  errorText: errors['companyName'],
                ),
              ),
              right: TextField(
                controller: _visitorNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama penanggung jawab *',
                  hintText: 'Ketua rombongan / koordinator',
                  errorText: errors['visitorName'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: TextField(
                controller: _positionTitleCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Jabatan (opsional)',
                  hintText: 'Contoh: Kepala Seksi / Kasi Pengawasan',
                ),
              ),
              right: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'No. HP penanggung jawab *',
                  hintText: '081234567890',
                  errorText: errors['phoneNumber'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildPersonStepperField(
              context,
              label: 'Jumlah orang / rombongan *',
              errorText: errors['personCount'],
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Jenis kendaraan (opsional)',
                ),
                items: _vehicleTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _vehicleType = v);
                },
              ),
              right: TextField(
                controller: _vehiclePlateCtrl,
                enabled: _vehicleType != 'Tanpa Kendaraan',
                textCapitalization: TextCapitalization.characters,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Nomor Polisi / Nopol (opsional)',
                  hintText: 'B 1029 PQA',
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Daftar peserta, surat tugas, & tujuan',
        subtitle: 'Catat tujuan PIC, keperluan dinas, daftar nama, dan foto SPK/surat tugas',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _picPresets.map((div) {
                return ActionChip(
                  label: Text(div),
                  onPressed: () => setState(() => _hostTargetCtrl.text = div),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: TextField(
                controller: _hostTargetCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Tujuan / PIC *',
                  hintText: 'Contoh: Divisi Legal / Manajemen',
                  errorText: errors['hostTarget'],
                ),
              ),
              right: TextField(
                controller: _purposeCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Keperluan dinas / rombongan *',
                  hintText: 'Contoh: Audit K3, Kunjungan kerja, Koordinasi',
                  errorText: errors['visitPurpose'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _participantListCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Daftar peserta rombongan (opsional)',
                hintText: 'Tulis atau paste daftar nama peserta (1 nama per baris)',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Foto surat tugas / SPK (opsional)',
                  style: textTheme.labelMedium,
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => _pickAssignmentLetter(fromCamera: true),
                  icon: const Icon(LucideIcons.camera, size: 15),
                  label: const Text('Kamera'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _pickAssignmentLetter(fromCamera: false),
                  icon: const Icon(LucideIcons.upload, size: 15),
                  label: const Text('Upload'),
                ),
              ],
            ),
            if (_assignmentLetterBytes != null) ...[
              const SizedBox(height: 10),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _assignmentLetterBytes!,
                      height: 132,
                      width: 220,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Material(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(6),
                      child: InkWell(
                        onTap: () =>
                            setState(() => _assignmentLetterBytes = null),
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
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),

      _buildVisualIdAndSelfieSection(
        context,
        allowedTypes: _instansiIdTypes,
        selfieTitle: 'Foto wajah ketua rombongan *',
        selfieHint: 'Capture kamera wajah penanggung jawab rombongan',
        errors: errors,
      ),
      const SizedBox(height: 16),

      _buildMultiCardSection(
        context,
        title: 'Kartu VISITOR rombongan',
        subtitle:
            'Pilih kartu sesuai jumlah orang atau aktifkan Kartu Kolektif / Tanpa Kartu Satuan',
        showCollectiveToggle: true,
        showBypassToggle: false,
        errors: errors,
      ),
    ];
  }

  // ===========================================================================
  // MODE 3: DARURAT (FAST-TRACK / EMERGENCY)
  // ===========================================================================
  List<Widget> _buildDaruratForm(
    BuildContext context,
    Map<String, String> errors,
  ) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return [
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
                'Mode Fast-Track Darurat: tanpa selfie, tanpa verifikasi KTP, dan bisa Bypass Tanpa Kartu. Fokus kecepatan akses dengan pengawalan PIC internal.',
                style: textTheme.bodySmall?.copyWith(color: p.danger),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Kategori & data darurat',
        subtitle: 'Pilih jenis kondisi mendesak dan instansi/tim yang hadir',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kategori darurat *', style: textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: EmergencyCategories.all.map((cat) {
                final selected = _emergencyCategory == cat;
                return ChoiceChip(
                  showCheckmark: false,
                  selected: selected,
                  label: Text(cat),
                  selectedColor: p.dangerTint,
                  side: BorderSide(
                    color: selected ? p.danger : p.border,
                    width: selected ? 1.2 : 1,
                  ),
                  labelStyle: textTheme.labelMedium?.copyWith(
                    color: selected ? p.danger : p.textPrimary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                  onSelected: (_) => setState(() {
                    _emergencyCategory = cat;
                    _validation = null;
                  }),
                );
              }).toList(),
            ),
            if (errors['emergencyCategory'] != null) ...[
              const SizedBox(height: 6),
              Text(
                errors['emergencyCategory']!,
                style: textTheme.bodySmall?.copyWith(color: p.danger),
              ),
            ],
            const SizedBox(height: 16),
            _ResponsivePair(
              left: TextField(
                controller: _companyNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Instansi darurat / kesatuan *',
                  hintText: 'Contoh: RSUD / Damkar Sektor 2 / Polres / PLN',
                  errorText: errors['companyName'],
                ),
              ),
              right: TextField(
                controller: _visitorNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nama perwakilan / komandan tim (opsional)',
                  hintText: 'Kosongkan bila tidak sempat tercatat',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildPersonStepperField(
              context,
              label: 'Jumlah personel *',
              errorText: errors['personCount'],
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Jenis kendaraan darurat (opsional)',
                ),
                items: _vehicleTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _vehicleType = v);
                },
              ),
              right: TextField(
                controller: _vehiclePlateCtrl,
                enabled: _vehicleType != 'Tanpa Kendaraan',
                textCapitalization: TextCapitalization.characters,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Nopol kendaraan darurat (opsional)',
                  hintText: 'B 9001 PMK / 1234-VII',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: TextField(
                controller: _hostTargetCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Area tujuan *',
                  hintText: 'Contoh: Gedung B Lt. 3 / Ruang Panel Listrik',
                  errorText: errors['hostTarget'],
                ),
              ),
              right: TextField(
                controller: _escortNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'PIC pengawal (satpam / staf) *',
                  hintText: 'Nama petugas yang mengawal di lokasi',
                  errorText: errors['escortName'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan kejadian singkat (opsional)',
                hintText: 'Keterangan kondisi darurat atau nomor surat perintah',
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _buildMultiCardSection(
        context,
        title: 'Kartu khusus darurat / Bypass',
        subtitle:
            'Aktifkan Bypass Tanpa Kartu untuk akses instan, atau pilih kartu darurat',
        showCollectiveToggle: false,
        showBypassToggle: true,
        errors: errors,
      ),
    ];
  }

  // ===========================================================================
  // SHARED BUILDING BLOCKS
  // ===========================================================================
  Widget _buildPersonStepperField(
    BuildContext context, {
    required String label,
    String? errorText,
  }) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _personCountCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              labelText: label,
              errorText: errorText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: p.surfaceSubtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed:
                    _personCount > 1 ? () => _setPersonCount(_personCount - 1) : null,
                icon: const Icon(LucideIcons.minus, size: 15),
                tooltip: 'Kurangi',
              ),
              IconButton(
                onPressed: _personCount < 500
                    ? () => _setPersonCount(_personCount + 1)
                    : null,
                icon: const Icon(LucideIcons.plus, size: 15),
                tooltip: 'Tambah',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVisualIdAndSelfieSection(
    BuildContext context, {
    required List<IdentityType> allowedTypes,
    required String selfieTitle,
    required String selfieHint,
    required Map<String, String> errors,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final shownIdLabel = _idType == IdentityType.idCard
        ? 'ID Card Pegawai'
        : _idType.displayLabel(_idTypeOtherCtrl.text);
    final combinedCheckError =
        errors['idVerifiedVisually'] ?? errors['privacyConsent'];
    final connectedCameraLabel = CameraConnectionStore.instance.deviceLabel;

    return _FormSection(
      title: 'Verifikasi identitas, foto wajah & persetujuan pencatatan',
      subtitle:
          'Cocokkan foto wajah dengan identitas fisik (tanpa menyimpan foto kartu — UU PDP) sekaligus persetujuan pencatatan keamanan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Jenis identitas yang diperlihatkan *',
              style: textTheme.labelMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: allowedTypes.map((type) {
              final selected = _idType == type;
              return ChoiceChip(
                showCheckmark: false,
                selected: selected,
                label: Text(
                  type == IdentityType.idCard ? 'ID Card Pegawai' : type.label,
                ),
                onSelected: (_) => setState(() {
                  _idType = type;
                  _validation = null;
                }),
              );
            }).toList(),
          ),
          if (_idType == IdentityType.lainnya) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _idTypeOtherCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Sebutkan jenis identitas *',
                hintText: 'Contoh: KTA, Kartu Anggota, dll.',
                errorText: errors['guaranteedIdTypeOther'],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(selfieTitle, style: textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(selfieHint, style: textTheme.bodySmall),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        errors.containsKey('facePhoto') ? p.danger : p.border,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _facePhotoBytes != null
                    ? Image.memory(_facePhotoBytes!, fit: BoxFit.cover)
                    : Center(
                        child: Icon(
                          LucideIcons.scanFace,
                          size: 28,
                          color: errors.containsKey('facePhoto')
                              ? p.danger
                              : p.textMuted,
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () =>
                              _captureLiveSelfie(preferCamera: true),
                          icon: const Icon(LucideIcons.camera, size: 16),
                          label: Text(
                            _facePhotoBytes == null
                                ? 'Ambil Foto Wajah'
                                : 'Ambil Ulang',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _connectCamera,
                          icon: const Icon(LucideIcons.video, size: 15),
                          label: const Text('Connect Kamera'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _captureLiveSelfie(preferCamera: false),
                          icon: const Icon(LucideIcons.image, size: 15),
                          label: const Text('Dari File'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: connectedCameraLabel != null
                                ? p.success
                                : p.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            connectedCameraLabel != null
                                ? 'Kamera terhubung: $connectedCameraLabel'
                                : 'Belum memilih kamera — klik Connect Kamera atau langsung Ambil Foto',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                    if (errors['facePhoto'] != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        errors['facePhoto']!,
                        style: textTheme.bodySmall?.copyWith(color: p.danger),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: combinedCheckError != null ? p.danger : p.border,
              ),
            ),
            child: CheckboxListTile(
              value: _idVerifiedVisually &&
                  (_category != VisitCategory.reguler || _privacyConsent),
              onChanged: (v) => setState(() {
                final checked = v ?? false;
                _idVerifiedVisually = checked;
                _privacyConsent = checked;
                _validation = null;
              }),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                'Apakah foto sama dengan $shownIdLabel *',
                style:
                    textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
              subtitle: Text(
                combinedCheckError ??
                    'Sekaligus persetujuan pengunjung atas pencatatan nama, kontak, dan foto wajah untuk keamanan gedung (UU PDP, tanpa menyimpan foto kartu identitas).',
                style: textTheme.bodySmall?.copyWith(
                  color:
                      combinedCheckError != null ? p.danger : p.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiCardSection(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool showCollectiveToggle,
    required bool showBypassToggle,
    required Map<String, String> errors,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final hidePicker = (showBypassToggle && _bypassCard);

    return _FormSection(
      title: title,
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showCollectiveToggle) ...[
            Container(
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: SwitchListTile(
                value: _isCollectiveCard,
                onChanged: (val) => setState(() {
                  _isCollectiveCard = val;
                  _validation = null;
                  if (val) _selectedCardIds.clear();
                }),
                title: Text(
                  'Kartu Kolektif / Tanpa Kartu Satuan',
                  style: textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  _isCollectiveCard
                      ? 'Aktif — rombongan besar tidak wajib kartu satuan (opsional pilih 1 kartu perwakilan di bawah)'
                      : 'Nonaktif — pilih tepat $_personCount kartu VISITOR sesuai jumlah orang',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (showBypassToggle) ...[
            Container(
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: SwitchListTile(
                value: _bypassCard,
                onChanged: (val) => setState(() {
                  _bypassCard = val;
                  _validation = null;
                  if (val) _selectedCardIds.clear();
                }),
                title: Text(
                  'Bypass Tanpa Kartu',
                  style: textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  _bypassCard
                      ? 'Aktif — akses darurat langsung dicatat tanpa meminjamkan kartu fisik'
                      : 'Nonaktif — pilih kartu khusus darurat di bawah',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!hidePicker) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                VisitorCardBadge(
                  cardNumber: _needsExactCardCount
                      ? '${_selectedCards.length} / $_personCount KARTU'
                      : '${_selectedCards.length} KARTU DIPILIH',
                  tone: _needsExactCardCount
                      ? (_selectedCards.length == _personCount
                          ? BadgeTone.completed
                          : BadgeTone.active)
                      : BadgeTone.neutral,
                ),
                if (_personCount > 1 || _category == VisitCategory.darurat)
                  OutlinedButton.icon(
                    onPressed: _availableCards.isEmpty ? null : _autoPickCards,
                    icon: const Icon(LucideIcons.layers, size: 15),
                    label: Text('Pilih otomatis $_personCount kartu'),
                  ),
                if (_selectedCardIds.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _selectedCardIds.clear()),
                    child: const Text('Kosongkan'),
                  ),
              ],
            ),
            if (errors['visitorCard'] != null) ...[
              const SizedBox(height: 8),
              Text(
                errors['visitorCard']!,
                style: textTheme.bodySmall?.copyWith(color: p.danger),
              ),
            ],
            const SizedBox(height: 12),
            if (_availableCards.isEmpty)
              Text(
                'Belum ada kartu VISITOR tersedia. Inisialisasi di menu Kartu Visitor terlebih dahulu.',
                style: textTheme.bodySmall?.copyWith(color: p.textMuted),
              )
            else if (_personCount == 1 &&
                (_category == VisitCategory.reguler ||
                    (_category == VisitCategory.instansi &&
                        !_isCollectiveCard))) ...[
              DropdownButtonFormField<String>(
                key: ValueKey('single-card-${_selectedCardIds.join(',')}'),
                initialValue: _selectedCards.isNotEmpty
                    ? _selectedCards.first.id
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Nomor kartu VISITOR *',
                  prefixIcon: const Icon(LucideIcons.creditCard, size: 16),
                  errorText: errors['visitorCard'],
                ),
                hint: const Text('Pilih nomor kartu (mis. VIS-01)'),
                items: _availableCards
                    .map(
                      (card) => DropdownMenuItem<String>(
                        value: card.id,
                        child: Text(
                          '${card.cardNumber} — Tersedia',
                          style: AppTheme.mono(
                            color: p.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _selectSingleCardFromDropdown,
              ),
            ] else ...[
              Builder(
                builder: (context) {
                  final remaining = _availableCards
                      .where((c) => !_selectedCardIds.contains(c.id))
                      .toList();
                  final isDarurat = _category == VisitCategory.darurat;
                  final activeTint = isDarurat ? p.dangerTint : p.accentTint;
                  final activeBorder = isDarurat ? p.danger : p.accent;
                  final activeInk = isDarurat ? p.danger : p.accentInk;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey(
                          'multi-card-${_selectedCardIds.length}-${remaining.length}',
                        ),
                        initialValue: null,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: _isCollectiveCard
                              ? 'Nomor kartu VISITOR perwakilan (opsional)'
                              : 'Pilih / tambah nomor kartu VISITOR',
                          prefixIcon:
                              const Icon(LucideIcons.creditCard, size: 16),
                        ),
                        hint: Text(
                          remaining.isEmpty
                              ? 'Semua kartu tersedia sudah dipilih'
                              : 'Pilih nomor kartu untuk ditambahkan',
                        ),
                        items: remaining
                            .map(
                              (card) => DropdownMenuItem<String>(
                                value: card.id,
                                child: Text(
                                  '${card.cardNumber} — Tersedia',
                                  style: AppTheme.mono(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged:
                            remaining.isEmpty ? null : _addCardFromDropdown,
                      ),
                      if (_selectedCards.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _selectedCards.map((card) {
                            return Container(
                              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                              decoration: BoxDecoration(
                                color: activeTint,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: activeBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    card.cardNumber,
                                    style: AppTheme.mono(
                                      color: activeInk,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  InkWell(
                                    onTap: () => _removeSelectedCard(card.id),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Icon(
                                      LucideIcons.x,
                                      size: 14,
                                      color: activeInk,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ],
        ],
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
