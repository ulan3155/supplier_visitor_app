import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/identity_type.dart';
import '../../models/pos_settings.dart';
import '../../models/suspicious_report.dart';
import '../../models/visit.dart';
import '../../models/visitor_card.dart';
import '../../repositories/image_storage_repository.dart';
import '../../widgets/live_camera/live_camera_dialog.dart';
import '../../widgets/polri_report_dialog.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visitor_card_badge.dart';

/// Dynamic 3-Mode Check-In for Digital Office Visitor Management System:
/// 1) Mode Reguler (default): Nama, No. HP, Nopol, Tujuan, Keperluan, Identitas, Foto Wajah,
///    Nomor Kartu Visitor (wajib); Pendamping & Jumlah Orang opsional via toggle.
/// 2) Mode Instansi: Nama Instansi, Nomor/Unggah Surat Tugas/Undangan, Perwakilan, No. HP,
///    Nopol, Tujuan, Keperluan, Pendamping/LO (wajib), Kartu Visitor Khusus (wajib),
///    Toggle Jumlah Orang otomatis aktif, Identitas perwakilan wajib, Foto Wajah disarankan.
/// 3) Mode Darurat: Minimalis & cepat — Nama Petugas/Unit, Asal Unit/Instansi, Alasan/Lokasi
///    wajib; Nopol, Jumlah Orang, Pendamping opsional; bypass identitas, foto, & kartu (DARURAT).
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.cards,
    required this.recentVisits,
    required this.onSaved,
    this.settings = PosSettings.defaults,
  });

  final AppServices services;
  final AppUser currentUser;
  final List<VisitorCard> cards;
  final List<Visit> recentVisits;
  final VoidCallback onSaved;
  final PosSettings settings;

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  static const List<String> _vehicleTypes = [
    'Motor',
    'Mobil',
    'Pick-up / Mobil Box',
    'Truk / Kendaraan Berat',
    'Bus / Minibus',
    'Ambulans / Damkar / Dinas',
    'Sepeda',
    'Tanpa Kendaraan',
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
    IdentityType.ktp,
    IdentityType.sim,
    IdentityType.paspor,
    IdentityType.kartuPelajar,
    IdentityType.idCard,
    IdentityType.lainnya,
  ];

  static const List<String> _suspicionPresets = [
    'Foto wajah tidak cocok dengan identitas',
    'Identitas diduga palsu / tidak valid',
    'Menggunakan identitas milik orang lain',
    'Keterangan / tujuan mencurigakan',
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
  final _letterNumberCtrl = TextEditingController();
  final _participantListCtrl = TextEditingController();
  final _idTypeOtherCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _suspicionReasonCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  VisitCategory _category = VisitCategory.reguler;
  String _emergencyCategory = '';
  String _vehicleType = 'Motor';
  IdentityType _idType = IdentityType.ktp;
  bool _idVerifiedVisually = false;
  bool _privacyConsent = false;
  bool _isSuspiciousReview = false;

  // Dynamic per-mode toggles
  bool _enablePersonCount = false; // Reguler: OFF, Instansi: ON, Darurat: OFF
  bool _enableEscort = false; // Reguler: OFF, Instansi: ALWAYS ON, Darurat: OFF
  bool _isCollectiveCard = false; // Instansi: ON by default (min 1 special card)

  final List<String> _selectedCardIds = [];
  Uint8List? _facePhotoBytes;
  Uint8List? _assignmentLetterBytes;
  bool _assignmentLetterIsPdf = false;
  String? _assignmentLetterFileName;
  Uint8List? _suspiciousIdPhotoBytes;

  bool _submitting = false;
  bool _submittingSuspicious = false;
  bool _showFieldErrors = false;

  late final List<TextEditingController> _reactiveControllers;

  @override
  void initState() {
    super.initState();
    _reactiveControllers = [
      _visitorNameCtrl,
      _companyNameCtrl,
      _positionTitleCtrl,
      _phoneCtrl,
      _personCountCtrl,
      _vehiclePlateCtrl,
      _hostTargetCtrl,
      _purposeCtrl,
      _escortNameCtrl,
      _letterNumberCtrl,
      _participantListCtrl,
      _idTypeOtherCtrl,
      _notesCtrl,
      _suspicionReasonCtrl,
    ];
    for (final ctrl in _reactiveControllers) {
      ctrl.addListener(_onInputChanged);
    }
  }

  @override
  void dispose() {
    for (final ctrl in _reactiveControllers) {
      ctrl.removeListener(_onInputChanged);
      ctrl.dispose();
    }
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  int get _maxPersonCount => _category == VisitCategory.reguler
      ? VisitValidator.maxRegulerPersonCount
      : 500;

  int get _maxSelectableCards => _category == VisitCategory.reguler
      ? VisitValidator.maxRegulerPersonCount
      : 50;

  int get _draftPersonCount {
    if (!_enablePersonCount) return 1;
    return int.tryParse(_personCountCtrl.text.trim()) ?? 0;
  }

  int get _effectivePersonCount => _draftPersonCount.clamp(1, _maxPersonCount);

  String get _effectiveEscortName {
    if (_category == VisitCategory.instansi) {
      return _escortNameCtrl.text.trim();
    }
    return _enableEscort ? _escortNameCtrl.text.trim() : '';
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
      _showFieldErrors = false;
      _selectedCardIds.clear();

      switch (next) {
        case VisitCategory.reguler:
          _enablePersonCount = false;
          _personCountCtrl.text = '1';
          _enableEscort = false;
          _isCollectiveCard = false;
          if (!_regulerIdTypes.contains(_idType)) {
            _idType = IdentityType.ktp;
          }
        case VisitCategory.instansi:
          _enablePersonCount = true;
          final current = int.tryParse(_personCountCtrl.text.trim()) ?? 1;
          if (current <= 1) {
            _personCountCtrl.text = '2';
          }
          _enableEscort = true;
          _isCollectiveCard = true;
          if (!_instansiIdTypes.contains(_idType)) {
            _idType = IdentityType.ktp;
          }
        case VisitCategory.darurat:
          _enablePersonCount = false;
          _personCountCtrl.text = '1';
          _enableEscort = false;
          _isCollectiveCard = false;
          _isSuspiciousReview = false;
      }
    });
  }

  void _togglePersonCount(bool enabled) {
    setState(() {
      _enablePersonCount = enabled;
      if (!enabled) {
        _personCountCtrl.text = '1';
        if (_needsExactCardCount && _selectedCardIds.length > 1) {
          _selectedCardIds.removeRange(1, _selectedCardIds.length);
        }
      } else {
        final current = int.tryParse(_personCountCtrl.text.trim()) ?? 1;
        if (current <= 1) {
          _personCountCtrl.text = '2';
        } else if (current > _maxPersonCount) {
          _personCountCtrl.text = '$_maxPersonCount';
        }
      }
    });
  }

  void _setPersonCount(int next) {
    final clamped = next.clamp(1, _maxPersonCount);
    setState(() {
      _personCountCtrl.text = '$clamped';
      if (_needsExactCardCount && _selectedCardIds.length > clamped) {
        _selectedCardIds.removeRange(clamped, _selectedCardIds.length);
      }
    });
  }

  void _selectSingleCardFromDropdown(String? cardId) {
    setState(() {
      _selectedCardIds.clear();
      if (cardId != null && cardId.isNotEmpty) {
        _selectedCardIds.add(cardId);
      }
    });
  }

  void _addCardFromDropdown(String? cardId) {
    if (cardId == null || cardId.isEmpty) return;
    setState(() {
      if (!_selectedCardIds.contains(cardId) &&
          _selectedCardIds.length < _maxSelectableCards) {
        _selectedCardIds.add(cardId);
        if (_needsExactCardCount &&
            _selectedCardIds.length > _effectivePersonCount) {
          _enablePersonCount = true;
          _personCountCtrl.text = '${_selectedCardIds.length}';
        }
      }
    });
  }

  void _removeSelectedCard(String cardId) {
    setState(() {
      _selectedCardIds.remove(cardId);
    });
  }

  void _autoPickCards() {
    final target = _effectivePersonCount.clamp(1, _maxSelectableCards);
    final picked = _availableCards.take(target).map((c) => c.id).toList();
    setState(() {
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

  Future<void> _captureLiveSelfie({required bool preferCamera}) async {
    try {
      Uint8List? bytes;
      if (preferCamera) {
        bytes = await LiveCameraDialog.capturePhoto(
          context,
          title: _facePhotoBytes == null
              ? 'Ambil Foto Wajah (Live Kamera)'
              : 'Ambil Ulang Foto Wajah',
          subtitle:
              'Pastikan wajah pengunjung terlihat jelas lalu tekan Ambil Foto.',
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
      setState(() => _facePhotoBytes = bytes);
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
      var isPdf = false;
      String? fileName;

      if (fromCamera) {
        bytes = await LiveCameraDialog.capturePhoto(
          context,
          title: 'Foto Surat Tugas / Undangan',
          subtitle:
              'Arahkan kamera ke dokumen surat tugas/undangan lalu tekan Ambil Foto.',
          preferFrontCamera: false,
        );
        fileName = 'surat_tugas.jpg';
      } else {
        final picked = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        );
        if (picked != null) {
          bytes = await picked.readAsBytes();
          fileName = picked.name;
          final ext = (picked.extension ?? '').toLowerCase();
          isPdf = ext == 'pdf' ||
              picked.name.toLowerCase().endsWith('.pdf') ||
              (bytes.length >= 4 &&
                  bytes[0] == 0x25 &&
                  bytes[1] == 0x50 &&
                  bytes[2] == 0x44 &&
                  bytes[3] == 0x46);
        }
      }
      if (bytes == null || !mounted) return;
      if (bytes.length > 10 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran file maksimal 10 MB. Pilih file yang lebih kecil.'),
          ),
        );
        return;
      }
      setState(() {
        _assignmentLetterBytes = bytes;
        _assignmentLetterIsPdf = isPdf;
        _assignmentLetterFileName = fileName;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil file surat tugas: $e')),
        );
      }
    }
  }

  String _currentIdLabel() {
    return _idType == IdentityType.idCard
        ? 'ID Card Pegawai'
        : _idType.displayLabel(_idTypeOtherCtrl.text);
  }

  String _buildSuspiciousSummary() {
    return SuspiciousReport.buildCopiedSummary(
      categoryLabel: _category.label,
      visitorName: _visitorNameCtrl.text,
      companyName: _companyNameCtrl.text,
      phoneNumber: _phoneCtrl.text,
      personCount: _effectivePersonCount,
      vehicleType: _vehicleType,
      vehiclePlate: _vehiclePlateCtrl.text,
      hostTarget: _hostTargetCtrl.text,
      visitPurpose: _purposeCtrl.text,
      idLabel: _currentIdLabel(),
      suspicionReason: _suspicionReasonCtrl.text,
      officerName: widget.currentUser.name,
    );
  }

  Future<void> _copySuspiciousSummary({bool silent = false}) async {
    final text = _buildSuspiciousSummary();
    await Clipboard.setData(ClipboardData(text: text));
    if (!silent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data tamu disalin otomatis ke clipboard'),
        ),
      );
    }
  }

  void _selectValidationPhoto() {
    setState(() {
      _isSuspiciousReview = false;
      final next = !(_idVerifiedVisually && _privacyConsent);
      _idVerifiedVisually = next;
      _privacyConsent = next;
    });
  }

  Future<void> _selectTinjauTamu() async {
    setState(() {
      _isSuspiciousReview = true;
      _idVerifiedVisually = false;
      _privacyConsent = false;
    });
    await _copySuspiciousSummary(silent: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mode Tinjau Tamu aktif — data tamu otomatis disalin. Ambil foto identitas untuk Laporan Curiga.',
          ),
        ),
      );
    }
  }

  Future<void> _captureSuspiciousIdPhoto({required bool preferCamera}) async {
    try {
      Uint8List? bytes;
      final label = _currentIdLabel();
      if (preferCamera) {
        bytes = await LiveCameraDialog.capturePhoto(
          context,
          title: 'Foto $label (Laporan Curiga)',
          subtitle:
              'Ambil foto kartu identitas ($label) sebagai bukti Laporan Curiga.',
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
      setState(() => _suspiciousIdPhotoBytes = bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto identitas: $e')),
        );
      }
    }
  }

  Future<void> _submitSuspiciousReport() async {
    if (_suspiciousIdPhotoBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Foto ${_currentIdLabel()} wajib diambil sebagai bukti Laporan Curiga',
          ),
        ),
      );
      return;
    }
    if (_suspicionReasonCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi alasan tinjau tamu / kecurigaan terlebih dahulu'),
        ),
      );
      return;
    }

    setState(() => _submittingSuspicious = true);
    try {
      final reportId =
          widget.services.suspiciousReportRepository.newReportId();
      String? facePath;
      if (_facePhotoBytes != null) {
        facePath = await widget.services.imageStorageRepository
            .uploadSuspiciousPhoto(
          reportId: reportId,
          fileName: 'foto_wajah',
          rawBytes: _facePhotoBytes!,
        );
      }
      final idCardPath = await widget.services.imageStorageRepository
          .uploadSuspiciousPhoto(
        reportId: reportId,
        fileName: 'foto_identitas',
        rawBytes: _suspiciousIdPhotoBytes!,
      );

      final summary = _buildSuspiciousSummary();
      final createdReport =
          await widget.services.suspiciousReportRepository.createReport(
        forcedId: reportId,
        visitCategory: _category.value,
        visitorName: _visitorNameCtrl.text,
        companyName: _companyNameCtrl.text,
        phoneNumber: _phoneCtrl.text,
        personCount: _effectivePersonCount,
        vehicleType: _vehicleType,
        vehiclePlate: _vehiclePlateCtrl.text,
        hostTarget: _hostTargetCtrl.text,
        visitPurpose: _purposeCtrl.text,
        idType: _idType,
        idTypeOther: _idTypeOtherCtrl.text,
        suspicionReason: _suspicionReasonCtrl.text,
        copiedSummary: summary,
        facePhotoPath: facePath,
        idCardPhotoPath: idCardPath,
        officer: widget.currentUser,
      );

      await Clipboard.setData(ClipboardData(text: summary));

      if (!mounted) return;
      _resetForm();

      final openPolriNow = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Laporan Curiga Tersimpan'),
          content: Text(
            'Data tamu mencurigakan "${createdReport.visitorName}" dan bukti foto telah tersimpan (No. Ref: ${createdReport.polriReferenceNumber}).\n\nApakah ingin langsung membuka Laporan Resmi Siap Kirim ke POLRI (PDF + WhatsApp/Email)?',
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Nanti Saja'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: context.palette.danger,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(LucideIcons.shieldAlert, size: 15),
              label: const Text('Buka Laporan POLRI'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      if (openPolriNow == true) {
        await PolriReportDialog.show(
          context,
          report: createdReport,
          currentUser: widget.currentUser,
          services: widget.services,
          settings: widget.settings,
        );
      }
      if (!mounted) return;
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submittingSuspicious = false);
    }
  }

  VisitDraft _buildCurrentDraft({
    String? facePhotoPath,
    String? assignmentLetterPhotoPath,
  }) {
    final isDarurat = _category == VisitCategory.darurat;
    final chosenCards = isDarurat ? const <VisitorCard>[] : _selectedCards;
    final chosenIds = chosenCards.map((c) => c.id).toList();
    final chosenNums = chosenCards.map((c) => c.cardNumber).toList();

    final emergencyLocationReason = _hostTargetCtrl.text.trim();
    final emergencyCategoryResolved = _emergencyCategory.trim().isNotEmpty
        ? _emergencyCategory.trim()
        : 'Darurat';

    return VisitDraft(
      visitCategory: _category,
      emergencyCategory: isDarurat ? emergencyCategoryResolved : '',
      visitorName: _visitorNameCtrl.text,
      companyName: _companyNameCtrl.text,
      positionTitle:
          _category == VisitCategory.instansi ? _positionTitleCtrl.text : '',
      phoneNumber: isDarurat ? '' : _phoneCtrl.text,
      personCount: _draftPersonCount,
      vehicleType: isDarurat && _vehiclePlateCtrl.text.trim().isEmpty
          ? ''
          : _vehicleType,
      vehiclePlate: _vehiclePlateCtrl.text,
      hostTarget:
          isDarurat ? emergencyLocationReason : _hostTargetCtrl.text,
      visitPurpose: isDarurat
          ? emergencyLocationReason
          : _purposeCtrl.text,
      escortName: _effectiveEscortName,
      participantList:
          _category == VisitCategory.instansi ? _participantListCtrl.text : '',
      guaranteedIdType: _idType,
      guaranteedIdTypeOther: _idTypeOtherCtrl.text,
      idVerifiedVisually: isDarurat ? false : _idVerifiedVisually,
      privacyConsent: isDarurat ? false : _privacyConsent,
      isCollectiveCard:
          _category == VisitCategory.instansi && _isCollectiveCard,
      bypassCard: isDarurat,
      visitorCardId: chosenIds.isEmpty ? '' : chosenIds.first,
      visitorCardNumber:
          isDarurat ? 'DARURAT' : (chosenNums.isEmpty ? '' : chosenNums.first),
      visitorCardIds: chosenIds,
      visitorCardNumbers: chosenNums,
      facePhotoPath: facePhotoPath,
      assignmentLetterPhotoPath: assignmentLetterPhotoPath,
      assignmentLetterNumber:
          _category == VisitCategory.instansi ? _letterNumberCtrl.text : '',
      hasFacePhoto: !isDarurat && _facePhotoBytes != null,
      hasAssignmentLetterPhoto: _category == VisitCategory.instansi &&
          _assignmentLetterBytes != null,
      notes: _notesCtrl.text,
    );
  }

  Future<void> _submit() async {
    final preDraft = _buildCurrentDraft();
    final result = VisitValidator.validateDraft(preDraft);
    if (!result.isValid) {
      setState(() => _showFieldErrors = true);
      return;
    }

    setState(() {
      _submitting = true;
      _showFieldErrors = false;
    });

    try {
      final visitId = DateTime.now().millisecondsSinceEpoch.toString();
      String? facePath;
      String? letterPath;

      if (_category != VisitCategory.darurat && _facePhotoBytes != null) {
        facePath = await widget.services.imageStorageRepository.uploadEvidence(
          visitId: visitId,
          type: EvidenceType.fotoWajah,
          rawBytes: _facePhotoBytes!,
        );
      }
      if (_category == VisitCategory.instansi &&
          _assignmentLetterBytes != null) {
        letterPath =
            await widget.services.imageStorageRepository.uploadEvidence(
          visitId: visitId,
          type: EvidenceType.fotoSuratTugas,
          rawBytes: _assignmentLetterBytes!,
          isPdf: _assignmentLetterIsPdf,
        );
      }

      final finalDraft = _buildCurrentDraft(
        facePhotoPath: facePath,
        assignmentLetterPhotoPath: letterPath,
      );

      final savedVisit = await widget.services.visitRepository.checkIn(
        draft: finalDraft,
        officer: widget.currentUser,
        forcedVisitId: visitId,
      );

      if (!mounted) return;
      _resetForm();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedVisit.hasVisitorCard
                ? 'Check-In ${savedVisit.visitCategory.label} berhasil · Kartu ${savedVisit.allCardsSummary} aktif'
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
    _personCountCtrl.text = _category == VisitCategory.instansi ? '2' : '1';
    _vehiclePlateCtrl.clear();
    _hostTargetCtrl.clear();
    _purposeCtrl.clear();
    _escortNameCtrl.clear();
    _letterNumberCtrl.clear();
    _participantListCtrl.clear();
    _idTypeOtherCtrl.clear();
    _notesCtrl.clear();
    _suspicionReasonCtrl.clear();
    setState(() {
      _emergencyCategory = '';
      _vehicleType = 'Motor';
      _idType = IdentityType.ktp;
      _idVerifiedVisually = false;
      _privacyConsent = false;
      _isSuspiciousReview = false;
      _enablePersonCount = _category == VisitCategory.instansi;
      _enableEscort = _category == VisitCategory.instansi;
      _isCollectiveCard = _category == VisitCategory.instansi;
      _selectedCardIds.clear();
      _facePhotoBytes = null;
      _assignmentLetterBytes = null;
      _assignmentLetterIsPdf = false;
      _assignmentLetterFileName = null;
      _suspiciousIdPhotoBytes = null;
      _showFieldErrors = false;
    });
  }

  List<String> _missingFieldLabels(Map<String, String> fieldErrors) {
    const labelMap = <String, String>{
      'companyName': 'Instansi / Unit Asal',
      'visitorName': 'Nama',
      'phoneNumber': 'No. HP',
      'vehiclePlate': 'Nopol',
      'hostTarget': 'Tujuan / Lokasi',
      'visitPurpose': 'Keperluan',
      'escortName': 'Pendamping / LO',
      'assignmentLetter': 'Surat Tugas / Undangan',
      'guaranteedIdTypeOther': 'Jenis Identitas Lainnya',
      'idVerifiedVisually': 'Validasi Foto / Identitas',
      'privacyConsent': 'Validasi Foto / Persetujuan',
      'facePhoto': 'Foto Wajah',
      'visitorCard': 'Nomor Kartu Visitor',
      'personCount': 'Jumlah Orang',
    };
    final labels = <String>[];
    for (final key in fieldErrors.keys) {
      final label = labelMap[key];
      if (label != null && !labels.contains(label)) {
        labels.add(label);
      }
    }
    return labels;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final liveValidation = VisitValidator.validateDraft(_buildCurrentDraft());
    final displayedErrors =
        _showFieldErrors ? liveValidation.fieldErrors : const <String, String>{};
    final canSubmit = !_submitting && liveValidation.isValid;
    final missingLabels = _missingFieldLabels(liveValidation.fieldErrors);

    return PosPageLayout(
      title: 'Check-In Tamu Digital',
      subtitle:
          'Pilih kategori kunjungan (Reguler, Instansi, atau Darurat) — form dan validasi menyesuaikan otomatis.',
      children: [
        // 3 Dynamic Mode Selector
        _buildModeSelector(context),
        const SizedBox(height: 16),

        // Render mode-specific form body
        if (_category == VisitCategory.reguler)
          ..._buildRegulerForm(context, displayedErrors)
        else if (_category == VisitCategory.instansi)
          ..._buildInstansiForm(context, displayedErrors)
        else
          ..._buildDaruratForm(context, displayedErrors),

        const SizedBox(height: 20),

        // Submit bar with real-time required-field gating
        if (!_isSuspiciousReview) ...[
          if (!liveValidation.isValid && missingLabels.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                border: Border.all(color: p.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.info, size: 16, color: p.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lengkapi dulu untuk mengaktifkan tombol simpan: ${missingLabels.join(', ')}',
                      style: textTheme.bodySmall?.copyWith(
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 520;
              final resetBtn = OutlinedButton(
                onPressed: _submitting ? null : _resetForm,
                child: const Text('Reset form'),
              );
              final submitBtn = FilledButton.icon(
                onPressed: canSubmit ? _submit : null,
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
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    submitBtn,
                    const SizedBox(height: 10),
                    resetBtn,
                  ],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  resetBtn,
                  const SizedBox(width: 12),
                  submitBtn,
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  String get _submitLabel {
    if (_category == VisitCategory.darurat) {
      return 'Catat Check-In Darurat (Bypass)';
    }
    if (_category == VisitCategory.instansi) {
      return _selectedCards.length > 1
          ? 'Simpan Instansi & ${_selectedCards.length} Kartu'
          : 'Simpan Check-In Instansi';
    }
    return _selectedCards.length > 1
        ? 'Check-In & Pinjamkan ${_selectedCards.length} Kartu'
        : 'Simpan Check-In Reguler';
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
  // MODE 1: REGULER (DEFAULT)
  // ===========================================================================
  List<Widget> _buildRegulerForm(
    BuildContext context,
    Map<String, String> errors,
  ) {
    final p = context.palette;

    return [
      _FormSection(
        title: 'Identitas & kendaraan tamu',
        subtitle: 'Tamu umum, kurir, vendor, atau pelamar kerja',
        child: Column(
          children: [
            _ResponsivePair(
              left: TextField(
                controller: _visitorNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama lengkap *',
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
                  labelText: 'Nomor HP *',
                  hintText: '081234567890',
                  errorText: errors['phoneNumber'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Jenis kendaraan',
                ),
                items: _vehicleTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _vehicleType = v;
                    if (v == 'Tanpa Kendaraan' &&
                        _vehiclePlateCtrl.text.trim().isEmpty) {
                      _vehiclePlateCtrl.text = '-';
                    }
                  });
                },
              ),
              right: TextField(
                controller: _vehiclePlateCtrl,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Nomor Polisi (Nopol) *',
                  hintText: 'B 1234 XYZ (isi - jika tanpa kendaraan)',
                  errorText: errors['vehiclePlate'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _companyNameCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Asal perusahaan / instansi (opsional)',
                hintText: 'Contoh: PT Karya Mandiri / Pribadi',
              ),
            ),
            const SizedBox(height: 12),
            _buildPersonCountToggleBlock(
              context,
              title: 'Lebih dari 1 orang? (Maks. ${VisitValidator.maxRegulerPersonCount} orang)',
              subtitleOff:
                  'Nonaktif — otomatis tercatat 1 orang (Reguler maks. ${VisitValidator.maxRegulerPersonCount} orang)',
              subtitleOn:
                  'Aktif — maksimal ${VisitValidator.maxRegulerPersonCount} orang (lebih dari ${VisitValidator.maxRegulerPersonCount} orang gunakan mode Instansi)',
              errorText: errors['personCount'],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Tujuan, keperluan & pendamping',
        subtitle: 'Orang atau divisi yang dituju dan keperluan kunjungan',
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
                  hintText: 'Contoh: Bpk. Andi (HRD)',
                  errorText: errors['hostTarget'],
                ),
              ),
              right: TextField(
                controller: _purposeCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Keperluan *',
                  hintText: 'Interview, Meeting proyek, Pengantaran paket',
                  errorText: errors['visitPurpose'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildOptionalEscortToggleBlock(
              context,
              title: 'Ada pendamping? (opsional)',
              subtitleOff: 'Default mati — aktifkan jika didampingi staf internal',
              labelText: 'Nama pendamping internal',
              hintText: 'Nama staf pendamping',
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _buildVisualIdAndSelfieSection(
        context,
        allowedTypes: _regulerIdTypes,
        selfieTitle: 'Foto wajah (Live Selfie) *',
        selfieHint: 'Wajib ambil foto wajah langsung dengan kamera',
        photoRequired: true,
        errors: errors,
      ),
      const SizedBox(height: 16),

      _buildMultiCardSection(
        context,
        title: _effectivePersonCount == 1
            ? 'Nomor Kartu Visitor *'
            : 'Nomor Kartu Visitor (wajib tepat $_effectivePersonCount kartu) *',
        subtitle: _effectivePersonCount == 1
            ? 'Pilih nomor kartu VISITOR melalui dropdown'
            : 'Pilih nomor kartu VISITOR sejumlah $_effectivePersonCount orang',
        showCollectiveToggle: false,
        errors: errors,
      ),
    ];
  }

  // ===========================================================================
  // MODE 2: INSTANSI
  // ===========================================================================
  List<Widget> _buildInstansiForm(
    BuildContext context,
    Map<String, String> errors,
  ) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return [
      _FormSection(
        title: 'Data instansi, perwakilan & surat tugas',
        subtitle: 'Pejabat, tamu dinas, audit, atau rombongan kunjungan resmi',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ResponsivePair(
              left: TextField(
                controller: _companyNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama instansi / lembaga asal *',
                  hintText: 'Contoh: Dinas Tenaga Kerja / Kementerian / BPK',
                  errorText: errors['companyName'],
                ),
              ),
              right: TextField(
                controller: _visitorNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama perwakilan / ketua rombongan *',
                  hintText: 'Nama lengkap ketua / perwakilan resmi',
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
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Nomor HP perwakilan *',
                  hintText: '081234567890',
                  errorText: errors['phoneNumber'],
                ),
              ),
              right: TextField(
                controller: _positionTitleCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Jabatan perwakilan (opsional)',
                  hintText: 'Contoh: Kepala Seksi / Ketua Tim Audit',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ResponsivePair(
              left: DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Jenis kendaraan',
                ),
                items: _vehicleTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _vehicleType = v;
                    if (v == 'Tanpa Kendaraan' &&
                        _vehiclePlateCtrl.text.trim().isEmpty) {
                      _vehiclePlateCtrl.text = '-';
                    }
                  });
                },
              ),
              right: TextField(
                controller: _vehiclePlateCtrl,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Nomor Polisi (Nopol) *',
                  hintText: 'B 1029 PQA (isi - jika tanpa kendaraan)',
                  errorText: errors['vehiclePlate'],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Surat Tugas / Undangan (Wajib: Nomor dan/atau Foto)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: errors['assignmentLetter'] != null
                      ? p.danger
                      : p.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Surat Tugas / Undangan Resmi *',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Wajib isi nomor surat dan/atau unggah foto atau file PDF surat tugas / undangan (maks. 10 MB)',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _letterNumberCtrl,
                    textInputAction: TextInputAction.next,
                    style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'Nomor Surat Tugas / Undangan',
                      hintText: 'Contoh: ST/042/DISNAKER/2026',
                      errorText: errors['assignmentLetter'],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            _pickAssignmentLetter(fromCamera: true),
                        icon: const Icon(LucideIcons.camera, size: 15),
                        label: const Text('Foto Surat Tugas'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _pickAssignmentLetter(fromCamera: false),
                        icon: const Icon(LucideIcons.upload, size: 15),
                        label: const Text('Unggah Foto / PDF'),
                      ),
                      if (_assignmentLetterBytes != null)
                        Text(
                          _assignmentLetterIsPdf
                              ? 'PDF terlampir'
                              : 'Dokumen terlampir',
                          style: textTheme.labelSmall?.copyWith(
                            color: p.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  if (_assignmentLetterBytes != null) ...[
                    const SizedBox(height: 10),
                    if (_assignmentLetterIsPdf)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.borderStrong),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: p.dangerTint,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                LucideIcons.fileText,
                                size: 20,
                                color: p.danger,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _assignmentLetterFileName ??
                                        'surat_tugas.pdf',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Dokumen PDF · ${(_assignmentLetterBytes!.length / 1024).toStringAsFixed(0)} KB',
                                    style: textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() {
                                _assignmentLetterBytes = null;
                                _assignmentLetterIsPdf = false;
                                _assignmentLetterFileName = null;
                              }),
                              icon: const Icon(LucideIcons.x, size: 16),
                              tooltip: 'Hapus file',
                            ),
                          ],
                        ),
                      )
                    else
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _assignmentLetterBytes!,
                              height: 120,
                              width: 200,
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
                                onTap: () => setState(() {
                                  _assignmentLetterBytes = null;
                                  _assignmentLetterIsPdf = false;
                                  _assignmentLetterFileName = null;
                                }),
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
            const SizedBox(height: 12),

            // Toggle Jumlah Orang otomatis aktif di Mode Instansi
            _buildPersonCountToggleBlock(
              context,
              title: 'Jumlah Peserta Rombongan (otomatis aktif)',
              subtitleOff: '1 orang (perwakilan tunggal)',
              subtitleOn:
                  'Aktif — $_effectivePersonCount peserta rombongan tercatat',
              errorText: errors['personCount'],
            ),
            if (_enablePersonCount && _effectivePersonCount > 1) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _participantListCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Daftar nama peserta rombongan (opsional)',
                  hintText:
                      'Tulis atau paste daftar nama peserta (1 nama per baris)',
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Tujuan, keperluan & Liaison Officer (LO)',
        subtitle:
            'Pendamping / Liaison Officer wajib diisi untuk tamu dinas & instansi',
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
                  hintText: 'Contoh: Divisi Legal / Direksi',
                  errorText: errors['hostTarget'],
                ),
              ),
              right: TextField(
                controller: _escortNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Pendamping / Liaison Officer (LO) *',
                  hintText: 'Nama staf pendamping resmi (wajib)',
                  errorText: errors['escortName'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _purposeCtrl,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Keperluan dinas / kunjungan resmi *',
                hintText: 'Contoh: Audit K3, Kunjungan kerja, Koordinasi',
                errorText: errors['visitPurpose'],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _buildVisualIdAndSelfieSection(
        context,
        allowedTypes: _instansiIdTypes,
        selfieTitle: 'Foto wajah perwakilan / ketua (Disarankan)',
        selfieHint:
            'Verifikasi identitas cukup untuk perwakilan/ketua rombongan; foto wajah tetap disarankan',
        photoRequired: false,
        errors: errors,
      ),
      const SizedBox(height: 16),

      _buildMultiCardSection(
        context,
        title: 'Nomor Kartu Visitor Khusus *',
        subtitle: _isCollectiveCard
            ? 'Pilih minimal 1 Nomor Kartu Visitor Khusus untuk perwakilan rombongan'
            : 'Pilih tepat $_effectivePersonCount Nomor Kartu Visitor Khusus sesuai jumlah peserta',
        showCollectiveToggle: true,
        errors: errors,
      ),
    ];
  }

  // ===========================================================================
  // MODE 3: DARURAT (MINIMALIS & CEPAT — BYPASS VERIFIKASI)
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
                'Mode Darurat Cepat: Cek KTP, foto wajah, dan kartu visitor dilewati otomatis — status kartu diisi DARURAT (BYPASS) di database.',
                style: textTheme.bodySmall?.copyWith(color: p.danger),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Pencatatan cepat darurat (3 field wajib)',
        subtitle:
            'Fokus kecepatan akses untuk medis, pemadam kebakaran, polisi, atau teknisi darurat',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Jenis unit darurat (opsional)', style: textTheme.labelMedium),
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
                    _emergencyCategory = selected ? '' : cat;
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            _ResponsivePair(
              left: TextField(
                controller: _visitorNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama petugas / unit darurat *',
                  hintText: 'Contoh: Bpk. Agus / Regu Ambulans 01',
                  errorText: errors['visitorName'],
                ),
              ),
              right: TextField(
                controller: _companyNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Asal unit / instansi darurat *',
                  hintText: 'Contoh: RSUD / Damkar Sektor 2 / Polres / PLN',
                  errorText: errors['companyName'],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _hostTargetCtrl,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Alasan / lokasi darurat *',
                hintText:
                    'Contoh: Kebakaran panel listrik — Gedung B Lt. 3 / Medis Ruang Produksi',
                errorText: errors['hostTarget'],
              ),
            ),
            const SizedBox(height: 14),

            // Auto-filled DARURAT / BYPASS badge
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  const VisitorCardBadge(
                    cardNumber: 'DARURAT',
                    tone: BadgeTone.overstay,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Identitas, foto wajah, & kartu visitor dilewati (otomatis tersimpan sebagai DARURAT / BYPASS).',
                      style: textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      _FormSection(
        title: 'Informasi tambahan (opsional)',
        subtitle: 'Boleh langsung dilewati bila kondisi mendesak',
        child: Column(
          children: [
            TextField(
              controller: _vehiclePlateCtrl,
              textCapitalization: TextCapitalization.characters,
              style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Nomor Polisi / Nopol (opsional)',
                hintText: 'B 9001 PMK',
              ),
            ),
            const SizedBox(height: 12),
            _buildPersonCountToggleBlock(
              context,
              title: 'Jumlah personel darurat (opsional)',
              subtitleOff: 'Default: 1 personel',
              subtitleOn: 'Aktif: $_effectivePersonCount personel',
              errorText: errors['personCount'],
            ),
            const SizedBox(height: 12),
            _buildOptionalEscortToggleBlock(
              context,
              title: 'Pendamping / sekuriti pengawal (opsional)',
              subtitleOff: 'Default mati — aktifkan bila perlu catat pengawal',
              labelText: 'Nama sekuriti / pengawal',
              hintText: 'Contoh: Satpam Pos Utama',
            ),
          ],
        ),
      ),
    ];
  }

  // ===========================================================================
  // SHARED DYNAMIC BUILDING BLOCKS
  // ===========================================================================
  Widget _buildPersonCountToggleBlock(
    BuildContext context, {
    required String title,
    required String subtitleOff,
    required String subtitleOn,
    String? errorText,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          SwitchListTile(
            value: _enablePersonCount,
            onChanged: _togglePersonCount,
            title: Text(
              title,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              _enablePersonCount ? subtitleOn : subtitleOff,
              style: textTheme.bodySmall,
            ),
          ),
          if (_enablePersonCount)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: _buildPersonStepperField(
                context,
                label: 'Jumlah orang *',
                errorText: errorText,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOptionalEscortToggleBlock(
    BuildContext context, {
    required String title,
    required String subtitleOff,
    required String labelText,
    required String hintText,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          SwitchListTile(
            value: _enableEscort,
            onChanged: (val) => setState(() {
              _enableEscort = val;
              if (!val) _escortNameCtrl.clear();
            }),
            title: Text(
              title,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              _enableEscort ? 'Aktif — isi nama pendamping di bawah' : subtitleOff,
              style: textTheme.bodySmall,
            ),
          ),
          if (_enableEscort)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: TextField(
                controller: _escortNameCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: labelText,
                  hintText: hintText,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPersonStepperField(
    BuildContext context, {
    required String label,
    String? errorText,
  }) {
    final p = context.palette;
    final maxCount = _maxPersonCount;
    final rawCount = _draftPersonCount;
    final count = _effectivePersonCount;
    final liveLimitError = _enablePersonCount && rawCount > maxCount
        ? (_category == VisitCategory.reguler
            ? 'Mode Reguler maksimal $maxCount orang (gunakan mode Instansi jika lebih dari $maxCount orang)'
            : 'Jumlah orang maksimal $maxCount')
        : null;
    final displayedError = liveLimitError ?? errorText;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _personCountCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTheme.mono(color: p.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              labelText: label,
              helperText: _category == VisitCategory.reguler
                  ? 'Maksimal $maxCount orang untuk mode Reguler'
                  : null,
              errorText: displayedError,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: count > 1 ? () => _setPersonCount(count - 1) : null,
                icon: const Icon(LucideIcons.minus, size: 15),
                tooltip: 'Kurangi',
              ),
              IconButton(
                onPressed:
                    count < maxCount ? () => _setPersonCount(count + 1) : null,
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
    required bool photoRequired,
    required Map<String, String> errors,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final shownIdLabel = _currentIdLabel();
    final combinedCheckError =
        errors['idVerifiedVisually'] ?? errors['privacyConsent'];

    return _FormSection(
      title: 'Verifikasi identitas, foto wajah & validasi',
      subtitle:
          'Cocokkan identitas fisik (tanpa menyimpan foto KTP — UU PDP) sekaligus persetujuan pencatatan keamanan',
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
                onSelected: (_) => setState(() => _idType = type),
              );
            }).toList(),
          ),
          if (_idType == IdentityType.lainnya) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _idTypeOtherCtrl,
              decoration: InputDecoration(
                labelText: 'Sebutkan jenis identitas *',
                hintText: 'Contoh: KTA, Kartu Anggota, dll.',
                errorText: errors['guaranteedIdTypeOther'],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Text(selfieTitle, style: textTheme.labelMedium)),
              if (!photoRequired)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: p.accentTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Disarankan',
                    style: textTheme.labelSmall?.copyWith(
                      color: p.accentInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(selfieHint, style: textTheme.bodySmall),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 500;
              final preview = Container(
                width: compact ? 96 : 112,
                height: compact ? 96 : 112,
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
              );

              final controls = Column(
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
                        onPressed: () =>
                            _captureLiveSelfie(preferCamera: false),
                        icon: const Icon(LucideIcons.image, size: 15),
                        label: const Text('Dari File'),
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
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    preview,
                    const SizedBox(height: 12),
                    controls,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  preview,
                  const SizedBox(width: 16),
                  Expanded(child: controls),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text('Validasi Foto & Tinjau Tamu *', style: textTheme.labelMedium),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 560;
              final validSelected = !_isSuspiciousReview &&
                  _idVerifiedVisually &&
                  _privacyConsent;
              final reviewSelected = _isSuspiciousReview;

              final validCard = InkWell(
                onTap: _selectValidationPhoto,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: validSelected ? p.accentTint : p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: combinedCheckError != null && !reviewSelected
                          ? p.danger
                          : (validSelected ? p.accent : p.border),
                      width: validSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.shieldCheck,
                        size: 18,
                        color: validSelected ? p.accentInk : p.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Validasi Foto',
                              style: textTheme.bodyMedium?.copyWith(
                                color:
                                    validSelected ? p.accentInk : p.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Identitas $shownIdLabel asli cocok & disetujui untuk pencatatan keamanan (UU PDP, tanpa simpan foto KTP).',
                              style: textTheme.bodySmall?.copyWith(
                                color: combinedCheckError != null &&
                                        !reviewSelected
                                    ? p.danger
                                    : (validSelected
                                        ? p.accentInk
                                        : p.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final reviewCard = InkWell(
                onTap: _selectTinjauTamu,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: reviewSelected ? p.dangerTint : p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: reviewSelected ? p.danger : p.border,
                      width: reviewSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.triangleAlert,
                        size: 18,
                        color: reviewSelected ? p.danger : p.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tinjau Tamu',
                              style: textTheme.bodyMedium?.copyWith(
                                color:
                                    reviewSelected ? p.danger : p.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Foto tidak cocok / mencurigakan — otomatis salin data & foto $shownIdLabel sebagai Laporan Curiga.',
                              style: textTheme.bodySmall?.copyWith(
                                color: reviewSelected
                                    ? p.danger
                                    : p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    validCard,
                    const SizedBox(height: 10),
                    reviewCard,
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: validCard),
                    const SizedBox(width: 12),
                    Expanded(child: reviewCard),
                  ],
                ),
              );
            },
          ),
          if (combinedCheckError != null && !_isSuspiciousReview) ...[
            const SizedBox(height: 6),
            Text(
              combinedCheckError,
              style: textTheme.bodySmall?.copyWith(color: p.danger),
            ),
          ],
          if (_isSuspiciousReview) ...[
            const SizedBox(height: 16),
            _buildSuspiciousReviewPanel(context, shownIdLabel),
          ],
        ],
      ),
    );
  }

  Widget _buildSuspiciousReviewPanel(
    BuildContext context,
    String shownIdLabel,
  ) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final copiedText = _buildSuspiciousSummary();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.dangerTint,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.danger.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.shieldAlert, size: 18, color: p.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Laporan Curiga — Tinjau Tamu',
                  style: textTheme.titleSmall?.copyWith(
                    color: p.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: _selectValidationPhoto,
                child: const Text('Batal'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Data tamu di atas otomatis disalin. Ambil foto $shownIdLabel sebagai bukti Laporan Curiga untuk ditinjau Supervisor / Admin.',
            style: textTheme.bodySmall?.copyWith(color: p.textPrimary),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.borderStrong),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.copyCheck, size: 15, color: p.accentInk),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Data Tersalin Otomatis',
                        style: textTheme.labelMedium?.copyWith(
                          color: p.accentInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _copySuspiciousSummary(silent: false),
                      icon: const Icon(LucideIcons.copy, size: 14),
                      label: const Text('Salin Data'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  copiedText,
                  style: AppTheme.mono(color: p.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Foto $shownIdLabel (Bukti Laporan Curiga) *',
            style: textTheme.labelMedium?.copyWith(color: p.textPrimary),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 480;
              final idPreview = Container(
                width: compact ? 120 : 140,
                height: 88,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _suspiciousIdPhotoBytes == null
                        ? p.danger
                        : p.borderStrong,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _suspiciousIdPhotoBytes != null
                    ? Image.memory(_suspiciousIdPhotoBytes!, fit: BoxFit.cover)
                    : Center(
                        child: Icon(
                          LucideIcons.idCard,
                          size: 26,
                          color: p.danger,
                        ),
                      ),
              );
              final idButtons = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        _captureSuspiciousIdPhoto(preferCamera: true),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.danger,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(LucideIcons.camera, size: 15),
                    label: Text(
                      _suspiciousIdPhotoBytes == null
                          ? 'Ambil Foto $shownIdLabel'
                          : 'Foto Ulang $shownIdLabel',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _captureSuspiciousIdPhoto(preferCamera: false),
                    icon: const Icon(LucideIcons.image, size: 15),
                    label: const Text('Dari File'),
                  ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    idPreview,
                    const SizedBox(height: 10),
                    idButtons,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  idPreview,
                  const SizedBox(width: 14),
                  Expanded(child: idButtons),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Alasan Tinjau Tamu / Kecurigaan *',
            style: textTheme.labelMedium?.copyWith(color: p.textPrimary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _suspicionPresets.map((preset) {
              return ActionChip(
                label: Text(preset),
                onPressed: () =>
                    setState(() => _suspicionReasonCtrl.text = preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _suspicionReasonCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Jelaskan temuan / kecurigaan petugas *',
              hintText:
                  'Contoh: Wajah di foto KTP berbeda jauh dengan tamu yang datang',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  _submittingSuspicious ? null : _submitSuspiciousReport,
              style: FilledButton.styleFrom(
                backgroundColor: p.danger,
                foregroundColor: Colors.white,
              ),
              icon: _submittingSuspicious
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(LucideIcons.shieldAlert, size: 16),
              label: const Text('Kirim Laporan Curiga & Salin Data'),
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
    required Map<String, String> errors,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final personCount = _effectivePersonCount;
    final useSingleDropdown = personCount == 1 && !_isCollectiveCard;

    return _FormSection(
      title: title,
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showCollectiveToggle && personCount > 1) ...[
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
                  if (val && _selectedCardIds.length > 1) {
                    _selectedCardIds.removeRange(1, _selectedCardIds.length);
                  }
                }),
                title: Text(
                  'Kartu Kolektif Perwakilan (min. 1 Kartu Khusus)',
                  style: textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  _isCollectiveCard
                      ? 'Aktif — pilih minimal 1 Nomor Kartu Visitor Khusus untuk ketua/perwakilan'
                      : 'Nonaktif — pilih tepat $personCount Kartu Visitor Khusus sesuai jumlah rombongan',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              VisitorCardBadge(
                cardNumber: _needsExactCardCount
                    ? '${_selectedCards.length} / $personCount KARTU'
                    : '${_selectedCards.length} KARTU KHUSUS',
                tone: _needsExactCardCount
                    ? (_selectedCards.length == personCount
                        ? BadgeTone.completed
                        : BadgeTone.active)
                    : (_selectedCards.isNotEmpty
                        ? BadgeTone.completed
                        : BadgeTone.active),
              ),
              if (personCount > 1 && !_isCollectiveCard)
                OutlinedButton.icon(
                  onPressed: _availableCards.isEmpty ? null : _autoPickCards,
                  icon: const Icon(LucideIcons.layers, size: 15),
                  label: Text('Pilih otomatis $personCount kartu'),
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
          else if (useSingleDropdown) ...[
            DropdownButtonFormField<String>(
              key: ValueKey('single-card-${_selectedCardIds.join(',')}'),
              initialValue: _selectedCards.isNotEmpty
                  ? _selectedCards.first.id
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _category == VisitCategory.instansi
                    ? 'Nomor Kartu Visitor Khusus *'
                    : 'Nomor Kartu Visitor *',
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
                final reachedMaxCards =
                    _selectedCardIds.length >= _maxSelectableCards;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'multi-card-${_selectedCardIds.length}-${remaining.length}-$reachedMaxCards',
                      ),
                      initialValue: null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _category == VisitCategory.instansi
                            ? 'Pilih / tambah Nomor Kartu Visitor Khusus *'
                            : 'Pilih / tambah Nomor Kartu Visitor *',
                        prefixIcon:
                            const Icon(LucideIcons.creditCard, size: 16),
                      ),
                      hint: Text(
                        reachedMaxCards
                            ? 'Batas maksimal $_maxSelectableCards kartu tercapai'
                            : (remaining.isEmpty
                                ? 'Semua kartu tersedia sudah dipilih'
                                : 'Pilih nomor kartu untuk ditambahkan'),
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
                      onChanged: (remaining.isEmpty || reachedMaxCards)
                          ? null
                          : _addCardFromDropdown,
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
                              color: p.accentTint,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: p.accent),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  card.cardNumber,
                                  style: AppTheme.mono(
                                    color: p.accentInk,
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
                                    color: p.accentInk,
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
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 16 : 20),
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
