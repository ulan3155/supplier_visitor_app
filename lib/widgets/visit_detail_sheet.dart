import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/di/app_services.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../models/app_user.dart';
import '../models/identity_type.dart';
import '../models/visit.dart';
import 'checkout_confirm_dialog.dart';
import 'visitor_card_badge.dart';

class VisitDetailSheet extends StatelessWidget {
  const VisitDetailSheet({
    super.key,
    required this.visit,
    required this.currentUser,
    required this.services,
    required this.overstayHours,
  });

  final Visit visit;
  final AppUser currentUser;
  final AppServices services;
  final int overstayHours;

  static Future<void> show(
    BuildContext context, {
    required Visit visit,
    required AppUser currentUser,
    required AppServices services,
    required int overstayHours,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => VisitDetailSheet(
        visit: visit,
        currentUser: currentUser,
        services: services,
        overstayHours: overstayHours,
      ),
    );
  }

  Future<void> _handleCheckOut(BuildContext context) async {
    final result = await CheckOutConfirmDialog.show(
      context,
      visit: visit,
      overstayHours: overstayHours,
    );
    if (!result.confirmed || !context.mounted) return;
    try {
      await services.visitRepository.checkOut(
        visit: visit,
        officer: currentUser,
        checkOutNotes: result.notes,
      );
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              visit.hasVisitorCard
                  ? 'Check-Out selesai · Kartu ${visit.allCardsSummary} kembali tersedia'
                  : 'Check-Out ${visit.displayPrimaryTitle} selesai',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyelesaikan kunjungan: $e')),
        );
      }
    }
  }

  static const List<String> _vehicleTypes = [
    '',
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

  static const List<IdentityType> _editableIdTypes = [
    IdentityType.ktp,
    IdentityType.sim,
    IdentityType.paspor,
    IdentityType.idCard,
    IdentityType.kartuPelajar,
    IdentityType.lainnya,
  ];

  Future<void> _handleEdit(BuildContext context) async {
    final visitorCtrl = TextEditingController(text: visit.visitorName);
    final companyCtrl = TextEditingController(text: visit.companyName);
    final positionCtrl = TextEditingController(text: visit.positionTitle);
    final phoneCtrl = TextEditingController(text: visit.phoneNumber);
    final personCountCtrl = TextEditingController(text: '${visit.personCount}');
    final purposeCtrl = TextEditingController(text: visit.visitPurpose);
    final hostCtrl = TextEditingController(text: visit.hostTarget);
    final escortCtrl = TextEditingController(text: visit.escortName);
    final plateCtrl = TextEditingController(text: visit.vehiclePlate);
    final participantListCtrl =
        TextEditingController(text: visit.participantList);
    final idTypeOtherCtrl =
        TextEditingController(text: visit.guaranteedIdTypeOther);
    final notesCtrl = TextEditingController(text: visit.notes);
    final checkOutNotesCtrl = TextEditingController(text: visit.checkOutNotes);

    var selectedVehicleType = visit.vehicleType.trim();
    final vehicleOptions = [
      ..._vehicleTypes,
      if (selectedVehicleType.isNotEmpty &&
          !_vehicleTypes.contains(selectedVehicleType))
        selectedVehicleType,
    ];
    var selectedEmergencyCategory = visit.emergencyCategory.trim();
    var selectedIdType = _editableIdTypes.contains(visit.guaranteedIdType)
        ? visit.guaranteedIdType
        : IdentityType.ktp;
    String? formError;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final p = ctx.palette;
          final textTheme = Theme.of(ctx).textTheme;
          final currentCount =
              (int.tryParse(personCountCtrl.text.trim()) ?? 1).clamp(1, 500);
          final isDarurat = visit.visitCategory == VisitCategory.darurat;
          final showParticipants =
              visit.visitCategory == VisitCategory.instansi ||
                  currentCount > 1 ||
                  participantListCtrl.text.trim().isNotEmpty;

          Widget pair(Widget left, Widget right) {
            return LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 460) {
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
                    const SizedBox(width: 10),
                    Expanded(child: right),
                  ],
                );
              },
            );
          }

          return Dialog(
            insetPadding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 14, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Koreksi data kunjungan (Admin)',
                                style: textTheme.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Mode ${visit.visitCategory.label} · ${visit.displayCardTag}',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (formError != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: p.dangerTint,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: p.danger.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                formError!,
                                style: textTheme.bodySmall
                                    ?.copyWith(color: p.danger),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (isDarurat) ...[
                            Text(
                              'Kategori darurat',
                              style: textTheme.labelMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: EmergencyCategories.all.map((cat) {
                                final selected =
                                    selectedEmergencyCategory == cat;
                                return ChoiceChip(
                                  showCheckmark: false,
                                  selected: selected,
                                  label: Text(cat),
                                  selectedColor: p.dangerTint,
                                  side: BorderSide(
                                    color: selected ? p.danger : p.border,
                                  ),
                                  labelStyle: textTheme.labelMedium?.copyWith(
                                    color:
                                        selected ? p.danger : p.textPrimary,
                                  ),
                                  onSelected: (_) => setDialogState(() {
                                    selectedEmergencyCategory =
                                        selected ? '' : cat;
                                  }),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 14),
                          ],
                          pair(
                            TextField(
                              controller: visitorCtrl,
                              decoration: InputDecoration(
                                labelText: isDarurat
                                    ? 'Nama petugas / unit darurat *'
                                    : (visit.visitCategory ==
                                            VisitCategory.instansi
                                        ? 'Nama perwakilan / ketua *'
                                        : 'Nama pengunjung *'),
                              ),
                            ),
                            TextField(
                              controller: companyCtrl,
                              decoration: InputDecoration(
                                labelText: isDarurat
                                    ? 'Asal unit / instansi darurat'
                                    : 'Instansi / perusahaan',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          pair(
                            TextField(
                              controller: phoneCtrl,
                              keyboardType: TextInputType.phone,
                              style: AppTheme.mono(
                                color: p.textPrimary,
                                fontSize: 13,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'No. HP',
                              ),
                            ),
                            TextField(
                              controller: positionCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Jabatan (opsional)',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: personCountCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setDialogState(() {}),
                                  style: AppTheme.mono(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Jumlah orang / personel *',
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
                                      onPressed: currentCount > 1
                                          ? () => setDialogState(() {
                                                personCountCtrl.text =
                                                    '${currentCount - 1}';
                                              })
                                          : null,
                                      icon: const Icon(
                                        LucideIcons.minus,
                                        size: 15,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: currentCount < 500
                                          ? () => setDialogState(() {
                                                personCountCtrl.text =
                                                    '${currentCount + 1}';
                                              })
                                          : null,
                                      icon: const Icon(
                                        LucideIcons.plus,
                                        size: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          pair(
                            DropdownButtonFormField<String>(
                              initialValue: selectedVehicleType,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Jenis kendaraan',
                              ),
                              items: vehicleOptions
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(
                                        t.isEmpty ? 'Tidak dicatat' : t,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setDialogState(
                                    () => selectedVehicleType = v,
                                  );
                                }
                              },
                            ),
                            TextField(
                              controller: plateCtrl,
                              textCapitalization: TextCapitalization.characters,
                              style: AppTheme.mono(
                                color: p.textPrimary,
                                fontSize: 13,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Nomor Polisi (Nopol)',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          pair(
                            TextField(
                              controller: hostCtrl,
                              decoration: InputDecoration(
                                labelText: isDarurat
                                    ? 'Lokasi / area darurat *'
                                    : 'Tujuan / PIC *',
                              ),
                            ),
                            TextField(
                              controller: escortCtrl,
                              decoration: InputDecoration(
                                labelText: visit.visitCategory ==
                                        VisitCategory.instansi
                                    ? 'Pendamping / Liaison Officer'
                                    : 'Pendamping / pengawal',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: purposeCtrl,
                            decoration: InputDecoration(
                              labelText: isDarurat
                                  ? 'Alasan / kejadian darurat *'
                                  : 'Keperluan kunjungan *',
                            ),
                          ),
                          if (!isDarurat) ...[
                            const SizedBox(height: 14),
                            Text(
                              'Jenis identitas yang diperlihatkan',
                              style: textTheme.labelMedium,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _editableIdTypes.map((type) {
                                final selected = selectedIdType == type;
                                return ChoiceChip(
                                  showCheckmark: false,
                                  selected: selected,
                                  label: Text(
                                    type == IdentityType.idCard
                                        ? 'ID Card Pegawai'
                                        : type.label,
                                  ),
                                  onSelected: (_) => setDialogState(
                                    () => selectedIdType = type,
                                  ),
                                );
                              }).toList(),
                            ),
                            if (selectedIdType == IdentityType.lainnya) ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: idTypeOtherCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Jenis identitas lainnya',
                                ),
                              ),
                            ],
                          ],
                          if (showParticipants) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: participantListCtrl,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Daftar peserta rombongan',
                                hintText: '1 nama per baris',
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: notesCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Catatan / No. Surat Tugas',
                            ),
                          ),
                          if (!visit.isActive) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: checkOutNotesCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Catatan Check-Out',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            final parsedCount =
                                int.tryParse(personCountCtrl.text.trim());
                            if (visitorCtrl.text.trim().isEmpty ||
                                hostCtrl.text.trim().isEmpty ||
                                purposeCtrl.text.trim().isEmpty) {
                              setDialogState(() {
                                formError =
                                    'Nama, Tujuan/Lokasi, dan Keperluan tidak boleh kosong.';
                              });
                              return;
                            }
                            if (parsedCount == null ||
                                parsedCount < 1 ||
                                parsedCount > 500) {
                              setDialogState(() {
                                formError =
                                    'Jumlah orang harus antara 1 sampai 500.';
                              });
                              return;
                            }
                            Navigator.of(ctx).pop(true);
                          },
                          child: const Text('Simpan koreksi'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (saved == true && context.mounted) {
      try {
        final parsedCount =
            (int.tryParse(personCountCtrl.text.trim()) ?? visit.personCount)
                .clamp(1, 500);
        await services.visitRepository.updateVisitByAdmin(
          original: visit,
          visitorName: visitorCtrl.text,
          companyName: companyCtrl.text,
          phoneNumber: phoneCtrl.text,
          visitPurpose: purposeCtrl.text,
          hostTarget: hostCtrl.text,
          vehiclePlate: plateCtrl.text,
          notes: notesCtrl.text,
          emergencyCategory: selectedEmergencyCategory,
          positionTitle: positionCtrl.text,
          personCount: parsedCount,
          vehicleType: selectedVehicleType,
          escortName: escortCtrl.text,
          participantList: participantListCtrl.text,
          guaranteedIdType: selectedIdType,
          guaranteedIdTypeOther: idTypeOtherCtrl.text,
          checkOutNotes: !visit.isActive ? checkOutNotesCtrl.text : null,
        );
        if (context.mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Data kunjungan diperbarui')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal memperbarui data: $e')),
          );
        }
      }
    }

    visitorCtrl.dispose();
    companyCtrl.dispose();
    positionCtrl.dispose();
    phoneCtrl.dispose();
    personCountCtrl.dispose();
    purposeCtrl.dispose();
    hostCtrl.dispose();
    escortCtrl.dispose();
    plateCtrl.dispose();
    participantListCtrl.dispose();
    idTypeOtherCtrl.dispose();
    notesCtrl.dispose();
    checkOutNotesCtrl.dispose();
  }

  Future<void> _handleDelete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus data kunjungan'),
        content: Text(
          visit.isActive
              ? 'Kunjungan ini masih berstatus Dipinjam. Menghapus akan mengembalikan kartu ${visit.visitorCardNumber} ke status Tersedia.'
              : 'Hapus log kunjungan dari ${visit.visitorName} (${visit.companyName}) secara permanen?',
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

    if (confirm == true && context.mounted) {
      try {
        await services.visitRepository.deleteVisitByAdmin(visit);
        if (context.mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Data kunjungan dihapus')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghapus kunjungan: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final overstay = visit.isOverstay(overstayHours);
    final isDarurat = visit.visitCategory == VisitCategory.darurat;
    final tone = !visit.isActive
        ? BadgeTone.completed
        : (overstay || isDarurat)
            ? BadgeTone.overstay
            : (visit.hasVisitorCard ? BadgeTone.active : BadgeTone.neutral);

    final evidencePaths = <(String, String)>[
      if (visit.facePhotoPath != null && visit.facePhotoPath!.isNotEmpty)
        ('Foto Wajah (Live Selfie)', visit.facePhotoPath!),
      if (visit.assignmentLetterPhotoPath != null &&
          visit.assignmentLetterPhotoPath!.isNotEmpty)
        ('Surat Tugas / SPK', visit.assignmentLetterPhotoPath!),
    ];

    final compact = MediaQuery.sizeOf(context).width < 480;

    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 12 : 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                compact ? 14 : 20,
                compact ? 10 : 16,
                compact ? 12 : 16,
              ),
              child: Row(
                children: [
                  VisitorCardBadge(
                    cardNumber: visit.displayCardTag,
                    tone: tone,
                    large: !compact,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatusLabel(
                      label: overstay ? 'Overstay' : visit.activeStatusLabel,
                      tone: tone,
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
                padding: EdgeInsets.all(compact ? 16 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(visit.displayPrimaryTitle, style: textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      visit.displaySecondarySubtitle,
                      style: textTheme.bodyMedium?.copyWith(
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _infoGrid(context, [
                      ('Mode Check-In', visit.visitCategory.label),
                      if (visit.emergencyCategory.isNotEmpty)
                        ('Kategori darurat', visit.emergencyCategory),
                      ('Jumlah orang', '${visit.personCount} orang'),
                      ('Kartu VISITOR', visit.allCardsSummary),
                      ('Tujuan / PIC', visit.hostTarget),
                      ('Keperluan', visit.visitPurpose),
                      if (visit.escortName.isNotEmpty)
                        ('Pendamping / Pengawal', visit.escortName),
                      if (visit.vehicleType.isNotEmpty ||
                          visit.vehiclePlate.isNotEmpty)
                        (
                          'Kendaraan',
                          [
                            if (visit.vehicleType.isNotEmpty) visit.vehicleType,
                            if (visit.vehiclePlate.isNotEmpty)
                              visit.vehiclePlate,
                          ].join(' · '),
                        ),
                      (
                        'Identitas (UU PDP)',
                        visit.idVerifiedVisually
                            ? '${visit.guaranteedIdLabel} (Verifikasi visual, tanpa simpan foto ID)'
                            : 'Fast-Track Darurat',
                      ),
                      ('Durasi', DateFormatters.duration(visit.elapsedDuration())),
                      ('Check-in', DateFormatters.dateTime(visit.checkInAt)),
                      (
                        'Check-out',
                        visit.checkOutAt != null
                            ? DateFormatters.dateTime(visit.checkOutAt!)
                            : 'Belum keluar',
                      ),
                      ('Petugas masuk', visit.checkInOfficerName),
                      (
                        'Petugas keluar',
                        visit.checkOutOfficerName ?? '-',
                      ),
                    ]),
                    if (visit.participantList.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Daftar peserta rombongan', style: textTheme.labelMedium),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          visit.participantList,
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if (visit.checkOutNotes.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Catatan Check-Out', style: textTheme.labelMedium),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(visit.checkOutNotes, style: textTheme.bodyMedium),
                      ),
                    ],
                    if (visit.notes.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Catatan', style: textTheme.labelMedium),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(visit.notes, style: textTheme.bodyMedium),
                      ),
                    ],
                    if (evidencePaths.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('Lampiran foto bukti', style: textTheme.labelMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: evidencePaths
                            .map((item) => _EvidenceTile(
                                  label: item.$1,
                                  path: item.$2,
                                  services: services,
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 20,
                vertical: 14,
              ),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (currentUser.isAdmin)
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _handleEdit(context),
                            icon: const Icon(LucideIcons.pencil, size: 15),
                            label: const Text('Edit'),
                          ),
                          IconButton(
                            onPressed: () => _handleDelete(context),
                            icon: Icon(
                              LucideIcons.trash2,
                              size: 18,
                              color: p.danger,
                            ),
                            tooltip: 'Hapus kunjungan',
                          ),
                        ],
                      )
                    else
                      const SizedBox.shrink(),
                    if (visit.isActive)
                      FilledButton.icon(
                        onPressed: () => _handleCheckOut(context),
                        icon: const Icon(LucideIcons.logOut, size: 16),
                        label: const Text('Check-Out'),
                      )
                    else
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Tutup'),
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

  Widget _infoGrid(BuildContext context, List<(String, String)> rows) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final compact = MediaQuery.sizeOf(context).width < 440;
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: List.generate(rows.length, (i) {
          final item = rows[i];
          return Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: compact ? 100 : 124,
                  child: Text(
                    item.$1,
                    style: textTheme.bodySmall?.copyWith(color: p.textMuted),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.$2,
                    style: textTheme.bodySmall?.copyWith(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({
    required this.label,
    required this.path,
    required this.services,
  });

  final String label;
  final String path;
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final localBytes = services.imageStorageRepository.getLocalPreviewBytes(path);

    return Container(
      width: 112,
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 76,
            width: double.infinity,
            child: localBytes != null
                ? Image.memory(localBytes, fit: BoxFit.cover)
                : FutureBuilder<String?>(
                    future: services.imageStorageRepository.getSignedUrl(path),
                    builder: (context, snap) {
                      if (snap.hasData && snap.data != null) {
                        return Image.network(snap.data!, fit: BoxFit.cover);
                      }
                      return Center(
                        child: Icon(
                          LucideIcons.image,
                          size: 20,
                          color: p.textMuted,
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
