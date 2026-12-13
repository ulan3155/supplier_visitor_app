import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/di/app_services.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../models/app_user.dart';
import '../models/suspicious_report.dart';
import 'visitor_card_badge.dart';

class SuspiciousReportSheet extends StatefulWidget {
  const SuspiciousReportSheet({
    super.key,
    required this.report,
    required this.currentUser,
    required this.services,
  });

  final SuspiciousReport report;
  final AppUser currentUser;
  final AppServices services;

  static Future<void> show(
    BuildContext context, {
    required SuspiciousReport report,
    required AppUser currentUser,
    required AppServices services,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => SuspiciousReportSheet(
        report: report,
        currentUser: currentUser,
        services: services,
      ),
    );
  }

  @override
  State<SuspiciousReportSheet> createState() => _SuspiciousReportSheetState();
}

class _SuspiciousReportSheetState extends State<SuspiciousReportSheet> {
  late TextEditingController _reviewNotesCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reviewNotesCtrl = TextEditingController(text: widget.report.reviewNotes);
  }

  @override
  void dispose() {
    _reviewNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _copySummary() async {
    final r = widget.report;
    final text = r.copiedSummary.isNotEmpty
        ? r.copiedSummary
        : SuspiciousReport.buildCopiedSummary(
            categoryLabel: r.visitCategory,
            visitorName: r.visitorName,
            companyName: r.companyName,
            phoneNumber: r.phoneNumber,
            personCount: r.personCount,
            vehicleType: r.vehicleType,
            vehiclePlate: r.vehiclePlate,
            hostTarget: r.hostTarget,
            visitPurpose: r.visitPurpose,
            idLabel: r.idLabel,
            suspicionReason: r.suspicionReason,
            officerName: r.reportedByName,
          );
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data Laporan Curiga disalin')),
      );
    }
  }

  Future<void> _updateStatus(SuspiciousReportStatus status) async {
    setState(() => _saving = true);
    try {
      await widget.services.suspiciousReportRepository.updateStatusByAdmin(
        report: widget.report,
        status: status,
        admin: widget.currentUser,
        reviewNotes: _reviewNotesCtrl.text,
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status laporan diubah ke ${status.label}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui status: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteReport() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan Curiga'),
        content: Text(
          'Hapus laporan tinjau tamu untuk ${widget.report.visitorName}?',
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
    try {
      await widget.services.suspiciousReportRepository
          .deleteReportByAdmin(widget.report);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Laporan Curiga dihapus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus laporan: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final r = widget.report;
    final compact = MediaQuery.sizeOf(context).width < 480;
    final tone = switch (r.status) {
      SuspiciousReportStatus.terbuka => BadgeTone.overstay,
      SuspiciousReportStatus.ditinjau => BadgeTone.active,
      SuspiciousReportStatus.selesai => BadgeTone.completed,
    };

    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 12 : 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 580,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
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
                  const VisitorCardBadge(
                    cardNumber: 'LAPORAN CURIGA',
                    tone: BadgeTone.overstay,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatusLabel(label: r.status.label, tone: tone),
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
                    Text(r.visitorName, style: textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      '${r.companyName.isEmpty ? 'Perorangan' : r.companyName} · Dilaporkan ${DateFormatters.dateTime(r.createdAt)} oleh ${r.reportedByName}',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.dangerTint,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: p.danger.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alasan Kecurigaan',
                            style: textTheme.labelMedium?.copyWith(
                              color: p.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(r.suspicionReason, style: textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Photos: KTP / ID + Face
                    Text(
                      'Bukti Foto (${r.idLabel} & Wajah)',
                      style: textTheme.labelMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _PhotoCard(
                          label: 'Foto ${r.idLabel}',
                          path: r.idCardPhotoPath,
                          services: widget.services,
                        ),
                        if (r.facePhotoPath != null &&
                            r.facePhotoPath!.isNotEmpty)
                          _PhotoCard(
                            label: 'Foto Wajah Tamu',
                            path: r.facePhotoPath!,
                            services: widget.services,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Copied summary block
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Salinan Data Tamu',
                                style: textTheme.labelMedium,
                              ),
                              const Spacer(),
                              OutlinedButton.icon(
                                onPressed: _copySummary,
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
                            r.copiedSummary,
                            style: AppTheme.mono(
                              color: p.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (widget.currentUser.isAdmin) ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: _reviewNotesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Catatan tinjauan Admin / Supervisor',
                          hintText: 'Contoh: Sudah diverifikasi / ditindaklanjuti',
                        ),
                      ),
                    ] else if (r.reviewNotes.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Catatan tinjauan (${r.reviewedByName ?? 'Admin'}): ${r.reviewNotes}',
                        style: textTheme.bodySmall,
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
                    if (widget.currentUser.isAdmin)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          IconButton(
                            onPressed: _saving ? null : _deleteReport,
                            icon: Icon(
                              LucideIcons.trash2,
                              size: 18,
                              color: p.danger,
                            ),
                            tooltip: 'Hapus laporan',
                          ),
                          OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _updateStatus(
                                      SuspiciousReportStatus.ditinjau,
                                    ),
                            child: const Text('Tandai Ditinjau'),
                          ),
                          FilledButton(
                            onPressed: _saving
                                ? null
                                : () => _updateStatus(
                                      SuspiciousReportStatus.selesai,
                                    ),
                            child: const Text('Selesaikan'),
                          ),
                        ],
                      )
                    else
                      const SizedBox.shrink(),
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
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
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
      width: 148,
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
            height: 100,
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
                          size: 22,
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
