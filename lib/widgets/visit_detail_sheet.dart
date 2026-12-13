import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/di/app_services.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../models/app_user.dart';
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

  Future<void> _handleEdit(BuildContext context) async {
    final visitorCtrl = TextEditingController(text: visit.visitorName);
    final companyCtrl = TextEditingController(text: visit.companyName);
    final phoneCtrl = TextEditingController(text: visit.phoneNumber);
    final purposeCtrl = TextEditingController(text: visit.visitPurpose);
    final hostCtrl = TextEditingController(text: visit.hostTarget);
    final plateCtrl = TextEditingController(text: visit.vehiclePlate);
    final notesCtrl = TextEditingController(text: visit.notes);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Koreksi data kunjungan (Admin)',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: visitorCtrl,
                  decoration: const InputDecoration(labelText: 'Nama pengunjung'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: companyCtrl,
                  decoration: const InputDecoration(labelText: 'Instansi / perusahaan'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'No. HP'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: purposeCtrl,
                  decoration: const InputDecoration(labelText: 'Keperluan kunjungan'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: hostCtrl,
                        decoration: const InputDecoration(labelText: 'Tujuan / menemui'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: plateCtrl,
                        decoration: const InputDecoration(labelText: 'Plat kendaraan'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Catatan'),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Batal'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Simpan koreksi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && context.mounted) {
      try {
        await services.visitRepository.updateVisitByAdmin(
          original: visit,
          visitorName: visitorCtrl.text,
          companyName: companyCtrl.text,
          phoneNumber: phoneCtrl.text,
          visitPurpose: purposeCtrl.text,
          hostTarget: hostCtrl.text,
          vehiclePlate: plateCtrl.text,
          notes: notesCtrl.text,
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
    phoneCtrl.dispose();
    purposeCtrl.dispose();
    hostCtrl.dispose();
    plateCtrl.dispose();
    notesCtrl.dispose();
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
                        icon: const Icon(LucideIcons.check, size: 16),
                        label: Text(
                          visit.hasVisitorCard
                              ? 'Selesai (Kartu Kembali)'
                              : 'Tandai Selesai / Keluar',
                        ),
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
