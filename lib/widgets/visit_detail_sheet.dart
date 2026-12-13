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
    final confirmed = await CheckOutConfirmDialog.show(
      context,
      visit: visit,
      overstayHours: overstayHours,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await services.visitRepository.checkOut(
        visit: visit,
        officer: currentUser,
      );
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Kunjungan ${visit.visitorCardNumber} selesai dan kartu kembali tersedia',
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
    final supplierCtrl = TextEditingController(text: visit.supplierName);
    final companyCtrl = TextEditingController(text: visit.companyName);
    final phoneCtrl = TextEditingController(text: visit.phoneNumber);
    final itemCtrl = TextEditingController(text: visit.itemName);
    final plateCtrl = TextEditingController(text: visit.vehiclePlate);
    final doCtrl = TextEditingController(text: visit.deliveryOrderNumber);
    final qtyCtrl = TextEditingController(
      text: visit.itemQuantity?.toString() ?? '',
    );
    final unitCtrl = TextEditingController(text: visit.itemUnit);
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
                  controller: supplierCtrl,
                  decoration: const InputDecoration(labelText: 'Nama supplier'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: companyCtrl,
                  decoration: const InputDecoration(labelText: 'Nama PT / perusahaan'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'No. HP'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: itemCtrl,
                  decoration: const InputDecoration(labelText: 'Nama / jenis barang'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Jumlah'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(labelText: 'Satuan'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: plateCtrl,
                        decoration: const InputDecoration(labelText: 'Plat kendaraan'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: doCtrl,
                        decoration: const InputDecoration(labelText: 'No. Surat Jalan'),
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
          supplierName: supplierCtrl.text,
          companyName: companyCtrl.text,
          phoneNumber: phoneCtrl.text,
          itemName: itemCtrl.text,
          vehiclePlate: plateCtrl.text,
          deliveryOrderNumber: doCtrl.text,
          itemQuantity: double.tryParse(qtyCtrl.text.trim()),
          itemUnit: unitCtrl.text,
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

    supplierCtrl.dispose();
    companyCtrl.dispose();
    phoneCtrl.dispose();
    itemCtrl.dispose();
    plateCtrl.dispose();
    doCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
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
              : 'Hapus log kunjungan dari ${visit.supplierName} (${visit.companyName}) secara permanen?',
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
    final tone = !visit.isActive
        ? BadgeTone.completed
        : overstay
            ? BadgeTone.overstay
            : BadgeTone.active;

    final evidencePaths = <(String, String)>[
      if (visit.ktpPhotoPath != null && visit.ktpPhotoPath!.isNotEmpty)
        ('KTP Jaminan', visit.ktpPhotoPath!),
      if (visit.itemPhotoPath != null && visit.itemPhotoPath!.isNotEmpty)
        ('Barang', visit.itemPhotoPath!),
      if (visit.deliveryOrderPhotoPath != null &&
          visit.deliveryOrderPhotoPath!.isNotEmpty)
        ('Surat Jalan', visit.deliveryOrderPhotoPath!),
      if (visit.vehiclePhotoPath != null && visit.vehiclePhotoPath!.isNotEmpty)
        ('Plat Kendaraan', visit.vehiclePhotoPath!),
    ];

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
              child: Row(
                children: [
                  VisitorCardBadge(
                    cardNumber: visit.visitorCardNumber,
                    tone: tone,
                    large: true,
                  ),
                  const SizedBox(width: 12),
                  StatusLabel(
                    label: overstay ? 'Overstay' : visit.status.label,
                    tone: tone,
                  ),
                  const Spacer(),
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
                    Text(visit.companyName, style: textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      '${visit.supplierName} · ${visit.phoneNumber}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _infoGrid(context, [
                      ('Barang', visit.itemName),
                      ('Jumlah', visit.quantitySummary),
                      (
                        'Plat kendaraan',
                        visit.vehiclePlate.isEmpty ? '-' : visit.vehiclePlate,
                      ),
                      (
                        'No. Surat Jalan',
                        visit.deliveryOrderNumber.isEmpty
                            ? '-'
                            : visit.deliveryOrderNumber,
                      ),
                      (
                        'Jaminan KTP',
                        visit.ktpReturned
                            ? 'Sudah dikembalikan'
                            : 'Ditahan di pos',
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  if (currentUser.isAdmin) ...[
                    OutlinedButton.icon(
                      onPressed: () => _handleEdit(context),
                      icon: const Icon(LucideIcons.pencil, size: 15),
                      label: const Text('Edit'),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => _handleDelete(context),
                      icon: Icon(LucideIcons.trash2, size: 18, color: p.danger),
                      tooltip: 'Hapus kunjungan',
                    ),
                  ],
                  const Spacer(),
                  if (visit.isActive)
                    FilledButton.icon(
                      onPressed: () => _handleCheckOut(context),
                      icon: const Icon(LucideIcons.check, size: 16),
                      label: const Text('Selesai (Kartu Kembali)'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Tutup'),
                    ),
                ],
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
    return Container(
      padding: const EdgeInsets.all(16),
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
                  width: 124,
                  child: Text(
                    item.$1,
                    style: textTheme.bodySmall?.copyWith(color: p.textMuted),
                  ),
                ),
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
