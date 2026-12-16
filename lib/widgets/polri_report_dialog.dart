import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../core/di/app_services.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../core/utils/file_downloader.dart';
import '../models/app_user.dart';
import '../models/pos_settings.dart';
import '../models/suspicious_report.dart';
import '../services/pdf_report_service.dart';
import 'visitor_card_badge.dart';

/// Dialog that prepares a formal, ready-to-send Police Incident Report
/// (Laporan Kejadian Orang Mencurigakan untuk POLRI / SPKT) in both:
/// 1) Official A4 PDF with embedded ID Card & Face evidence photos
/// 2) Structured text ready for WhatsApp Bhabinkamtibmas, Email SPKT, or Clipboard.
class PolriReportDialog extends StatefulWidget {
  const PolriReportDialog({
    super.key,
    required this.report,
    required this.currentUser,
    required this.services,
    this.settings = PosSettings.defaults,
  });

  final SuspiciousReport report;
  final AppUser currentUser;
  final AppServices services;
  final PosSettings settings;

  static Future<void> show(
    BuildContext context, {
    required SuspiciousReport report,
    required AppUser currentUser,
    required AppServices services,
    PosSettings settings = PosSettings.defaults,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => PolriReportDialog(
        report: report,
        currentUser: currentUser,
        services: services,
        settings: settings,
      ),
    );
  }

  @override
  State<PolriReportDialog> createState() => _PolriReportDialogState();
}

class _PolriReportDialogState extends State<PolriReportDialog> {
  late final TextEditingController _unitCtrl;
  late final TextEditingController _policeWaCtrl;
  late final TextEditingController _reporterPhoneCtrl;
  late final TextEditingController _chronologyCtrl;
  late final TextEditingController _initialActionCtrl;

  bool _generatingPdf = false;
  bool _showCustomize = false;

  @override
  void initState() {
    super.initState();
    _unitCtrl = TextEditingController(
      text: 'Kepolisian Sektor / Resor Setempat (Cq. SPKT POLRI)',
    );
    _policeWaCtrl = TextEditingController();
    _reporterPhoneCtrl = TextEditingController();
    _chronologyCtrl = TextEditingController(
      text: widget.report.defaultPolriChronology,
    );
    _initialActionCtrl = TextEditingController(
      text: SuspiciousReport.defaultPolriInitialAction,
    );
    for (final ctrl in [
      _unitCtrl,
      _policeWaCtrl,
      _reporterPhoneCtrl,
      _chronologyCtrl,
      _initialActionCtrl,
    ]) {
      ctrl.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _unitCtrl,
      _policeWaCtrl,
      _reporterPhoneCtrl,
      _chronologyCtrl,
      _initialActionCtrl,
    ]) {
      ctrl
        ..removeListener(_onChanged)
        ..dispose();
    }
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  String get _formattedText => widget.report.buildPolriTextReport(
        settings: widget.settings,
        targetPolriUnit: _unitCtrl.text,
        chronology: _chronologyCtrl.text,
        initialAction: _initialActionCtrl.text,
        reporterPhone: _reporterPhoneCtrl.text,
      );

  Future<Uint8List?> _loadEvidenceBytes(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    final storage = widget.services.imageStorageRepository;
    final local = storage.getLocalPreviewBytes(path);
    if (local != null && local.isNotEmpty) return local;
    try {
      final signedUrl = await storage.getSignedUrl(path);
      if (signedUrl == null || signedUrl.trim().isEmpty) return null;
      return await FileDownloader.fetchBytes(signedUrl);
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> _buildPdfBytes() async {
    final results = await Future.wait<Uint8List?>([
      _loadEvidenceBytes(widget.report.idCardPhotoPath),
      _loadEvidenceBytes(widget.report.facePhotoPath),
    ]);

    return PdfReportService.buildPolriSuspiciousReport(
      report: widget.report,
      settings: widget.settings,
      generatedBy: widget.currentUser.name,
      targetPolriUnit: _unitCtrl.text,
      chronology: _chronologyCtrl.text,
      initialAction: _initialActionCtrl.text,
      reporterPhone: _reporterPhoneCtrl.text,
      idCardPhotoBytes: results[0],
      facePhotoBytes: results[1],
    );
  }

  String get _pdfFileName {
    final dateTag =
        DateFormatters.dateShort(widget.report.createdAt).replaceAll('/', '-');
    return FileDownloader.sanitizeFileName(
      'laporan_polri_${widget.report.visitorName}_$dateTag.pdf',
      defaultExtension: '.pdf',
    );
  }

  Future<void> _downloadPdf() async {
    if (_generatingPdf) return;
    setState(() => _generatingPdf = true);
    try {
      final bytes = await _buildPdfBytes();
      await FileDownloader.downloadImage(
        fileName: _pdfFileName,
        bytes: bytes,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF Laporan POLRI siap diunduh ($_pdfFileName)'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat PDF Laporan POLRI: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  Future<void> _printOrPreviewPdf() async {
    if (_generatingPdf) return;
    setState(() => _generatingPdf = true);
    try {
      final bytes = await _buildPdfBytes();
      await Printing.layoutPdf(
        name: _pdfFileName,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuka preview PDF POLRI: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: _formattedText));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teks Laporan POLRI disalin ke clipboard'),
        ),
      );
    }
  }

  Future<void> _sendViaWhatsApp() async {
    final url = widget.report.buildPolriWhatsAppUrl(
      settings: widget.settings,
      targetPolriUnit: _unitCtrl.text,
      chronology: _chronologyCtrl.text,
      initialAction: _initialActionCtrl.text,
      reporterPhone: _reporterPhoneCtrl.text,
      policeWhatsAppNumber: _policeWaCtrl.text,
    );
    await Clipboard.setData(ClipboardData(text: _formattedText));
    final opened = await FileDownloader.openExternalUrl(url);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          opened
              ? 'WhatsApp dibuka dengan teks Laporan POLRI (jangan lupa lampirkan PDF bukti foto).'
              : 'Teks Laporan POLRI sudah disalin ke clipboard — tempel langsung ke WhatsApp Polsek/Bhabinkamtibmas.',
        ),
      ),
    );
  }

  Future<void> _sendViaEmail() async {
    final url = widget.report.buildPolriEmailUrl(
      settings: widget.settings,
      targetPolriUnit: _unitCtrl.text,
      chronology: _chronologyCtrl.text,
      initialAction: _initialActionCtrl.text,
      reporterPhone: _reporterPhoneCtrl.text,
    );
    await Clipboard.setData(ClipboardData(text: _formattedText));
    final opened = await FileDownloader.openExternalUrl(url);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          opened
              ? 'Aplikasi Email dibuka dengan format Laporan POLRI (lampirkan PDF bukti foto sebelum mengirim).'
              : 'Teks Laporan POLRI disalin ke clipboard — tempel ke email tujuan SPKT POLRI.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final r = widget.report;
    final compact = MediaQuery.sizeOf(context).width < 520;

    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 12 : 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 660,
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 16 : 24,
                compact ? 14 : 20,
                compact ? 10 : 16,
                compact ? 12 : 16,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const VisitorCardBadge(
                          cardNumber: 'LAPORAN POLRI',
                          tone: BadgeTone.overstay,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Laporan Siap Kirim ke POLRI / SPKT',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'No. Ref: ${r.polriReferenceNumber}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.mono(
                            color: p.textMuted,
                            fontSize: 11.5,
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
            const Divider(height: 1),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(compact ? 16 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Emergency 110 strip
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.dangerTint,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: p.danger.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            LucideIcons.shieldAlert,
                            size: 18,
                            color: p.danger,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Dokumen PDF resmi sudah menyertakan identitas pelapor, TKP, data terlapor, alasan kecurigaan, serta bukti foto ${r.idLabel} & foto wajah. Untuk keadaan darurat mendesak, hubungi Call Center POLRI 110 (bebas pulsa 24 jam).',
                              style: textTheme.bodySmall?.copyWith(
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Primary quick actions: PDF + WhatsApp + Email + Copy
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _generatingPdf ? null : _downloadPdf,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.danger,
                            foregroundColor: Colors.white,
                          ),
                          icon: _generatingPdf
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(LucideIcons.fileDown, size: 16),
                          label: Text(
                            _generatingPdf
                                ? 'Menyusun PDF...'
                                : 'Unduh PDF POLRI',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              _generatingPdf ? null : _printOrPreviewPdf,
                          icon: const Icon(LucideIcons.printer, size: 15),
                          label: const Text('Cetak / Preview PDF'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _sendViaWhatsApp,
                          icon: const Icon(LucideIcons.messageCircle, size: 15),
                          label: const Text('Kirim WhatsApp'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _sendViaEmail,
                          icon: const Icon(LucideIcons.mail, size: 15),
                          label: const Text('Kirim Email'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _copyText,
                          icon: const Icon(LucideIcons.copy, size: 15),
                          label: const Text('Salin Teks'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Optional customization accordion
                    Container(
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          InkWell(
                            onTap: () => setState(
                              () => _showCustomize = !_showCustomize,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.slidersHorizontal,
                                    size: 16,
                                    color: p.accentInk,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Sesuaikan Tujuan Polsek/Polres, No. WA Polisi & Kronologi (opsional)',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _showCustomize
                                        ? LucideIcons.chevronUp
                                        : LucideIcons.chevronDown,
                                    size: 16,
                                    color: p.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showCustomize) ...[
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _unitCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Unit POLRI Tujuan',
                                      hintText:
                                          'Contoh: Polsek Cikarang Utara / SPKT Polres Bekasi',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  if (compact) ...[
                                    TextField(
                                      controller: _policeWaCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'No. WA Polsek / Bhabinkamtibmas (opsional)',
                                        hintText: 'Contoh: 0812xxxxxxxx',
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      controller: _reporterPhoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'No. HP Pelapor / Pos (opsional)',
                                        hintText: 'Contoh: 0813xxxxxxxx',
                                      ),
                                    ),
                                  ] else
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: _policeWaCtrl,
                                            keyboardType: TextInputType.phone,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'No. WA Polsek / Bhabinkamtibmas',
                                              hintText: '0812xxxxxxxx (opsional)',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextField(
                                            controller: _reporterPhoneCtrl,
                                            keyboardType: TextInputType.phone,
                                            decoration: const InputDecoration(
                                              labelText: 'No. HP Pelapor / Pos',
                                              hintText: '0813xxxxxxxx (opsional)',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _chronologyCtrl,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                      labelText: 'Kronologi Singkat Kejadian',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _initialActionCtrl,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Tindakan Awal Pos Security',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Live formatted POLRI report preview
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Pratinjau Format Laporan Resmi POLRI',
                            style: textTheme.labelMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Siap kirim',
                          style: textTheme.labelSmall?.copyWith(
                            color: p.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: SelectableText(
                        _formattedText,
                        style: AppTheme.mono(
                          color: p.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 1),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 16 : 20,
                vertical: 12,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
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
}
