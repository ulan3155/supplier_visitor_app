import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/di/app_services.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/file_downloader.dart';
import '../repositories/image_storage_repository.dart';

/// Shared fullscreen photo / PDF preview modal with zoom and direct Download.
class EvidencePhotoViewer extends StatefulWidget {
  const EvidencePhotoViewer({
    super.key,
    required this.label,
    required this.path,
    required this.fileName,
    required this.services,
    this.subtitle,
  });

  final String label;
  final String path;
  final String fileName;
  final AppServices services;
  final String? subtitle;

  static Future<void> show(
    BuildContext context, {
    required String label,
    required String path,
    required String fileName,
    required AppServices services,
    String? subtitle,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.82),
      builder: (_) => EvidencePhotoViewer(
        label: label,
        path: path,
        fileName: fileName,
        services: services,
        subtitle: subtitle,
      ),
    );
  }

  /// Helper to trigger direct download of any stored evidence image or PDF.
  static Future<void> downloadPath(
    BuildContext context, {
    required String path,
    required String fileName,
    required AppServices services,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final isPdf = ImageStorageRepository.isPdfPath(path);
    final resolvedFileName = FileDownloader.sanitizeFileName(
      fileName,
      defaultExtension: isPdf ? '.pdf' : '.jpg',
    );
    try {
      final localBytes =
          services.imageStorageRepository.getLocalPreviewBytes(path);
      final signedUrl = localBytes == null
          ? await services.imageStorageRepository.getSignedUrl(path)
          : null;
      await FileDownloader.downloadImage(
        fileName: resolvedFileName,
        bytes: localBytes,
        url: signedUrl,
      );
      messenger?.showSnackBar(
        SnackBar(content: Text('Mengunduh $resolvedFileName')),
      );
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengunduh file: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  /// Helper to open a stored PDF directly in browser tab (Web) or viewer (Android).
  static Future<void> openPdfPath(
    BuildContext context, {
    required String path,
    required String fileName,
    required AppServices services,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final localBytes =
          services.imageStorageRepository.getLocalPreviewBytes(path);
      final signedUrl = localBytes == null
          ? await services.imageStorageRepository.getSignedUrl(path)
          : null;
      await FileDownloader.openPdfDocument(
        fileName: fileName,
        bytes: localBytes,
        url: signedUrl,
      );
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Gagal membuka PDF: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  @override
  State<EvidencePhotoViewer> createState() => _EvidencePhotoViewerState();
}

class _EvidencePhotoViewerState extends State<EvidencePhotoViewer> {
  late final Future<String?> _signedUrlFuture;
  late final bool _isPdf;
  Uint8List? _localBytes;
  bool _downloading = false;
  bool _openingPdf = false;

  @override
  void initState() {
    super.initState();
    _isPdf = ImageStorageRepository.isPdfPath(widget.path);
    _localBytes = widget.services.imageStorageRepository
        .getLocalPreviewBytes(widget.path);
    _signedUrlFuture = _localBytes != null
        ? Future.value(null)
        : widget.services.imageStorageRepository.getSignedUrl(widget.path);
  }

  String get _resolvedFileName => FileDownloader.sanitizeFileName(
        widget.fileName,
        defaultExtension: _isPdf ? '.pdf' : '.jpg',
      );

  Future<void> _handleDownload() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final url = _localBytes == null ? await _signedUrlFuture : null;
      await FileDownloader.downloadImage(
        fileName: _resolvedFileName,
        bytes: _localBytes,
        url: url,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mengunduh $_resolvedFileName')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal mengunduh: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _handleOpenPdf() async {
    if (_openingPdf) return;
    setState(() => _openingPdf = true);
    try {
      final url = _localBytes == null ? await _signedUrlFuture : null;
      await FileDownloader.openPdfDocument(
        fileName: _resolvedFileName,
        bytes: _localBytes,
        url: url,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal membuka PDF: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _openingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 520;

    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 10 : 24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _isPdf ? 560 : 880,
          maxHeight: size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header toolbar
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 14 : 20,
                12,
                compact ? 8 : 14,
                12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.subtitle != null &&
                            widget.subtitle!.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _downloading ? null : _handleDownload,
                    icon: _downloading
                        ? SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accentOn,
                            ),
                          )
                        : const Icon(LucideIcons.download, size: 15),
                    label: Text(compact ? 'Unduh' : 'Download'),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Content area: PDF card or zoomable image
            if (_isPdf)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: p.dangerTint,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: p.danger.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(
                        LucideIcons.fileText,
                        size: 34,
                        color: p.danger,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _resolvedFileName,
                      textAlign: TextAlign.center,
                      style: AppTheme.mono(
                        color: p.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Dokumen PDF tersimpan aman di Supabase Storage. Buka di viewer atau unduh langsung.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _openingPdf ? null : _handleOpenPdf,
                          icon: _openingPdf
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(LucideIcons.externalLink, size: 15),
                          label: const Text('Buka PDF'),
                        ),
                        FilledButton.icon(
                          onPressed: _downloading ? null : _handleDownload,
                          icon: const Icon(LucideIcons.download, size: 15),
                          label: const Text('Download PDF'),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else ...[
              Flexible(
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(
                    minHeight: compact ? 260 : 360,
                    maxHeight: size.height * 0.72,
                  ),
                  color: p.surfaceSubtle,
                  child: _localBytes != null
                      ? InteractiveViewer(
                          minScale: 0.8,
                          maxScale: 4.0,
                          child: Center(
                            child: Image.memory(
                              _localBytes!,
                              fit: BoxFit.contain,
                            ),
                          ),
                        )
                      : FutureBuilder<String?>(
                          future: _signedUrlFuture,
                          builder: (context, snap) {
                            if (snap.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            final url = snap.data;
                            if (url == null || url.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.imageOff,
                                        size: 32,
                                        color: p.textMuted,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Foto tidak dapat dimuat',
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: p.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            return InteractiveViewer(
                              minScale: 0.8,
                              maxScale: 4.0,
                              child: Center(
                                child: Image.network(
                                  url,
                                  fit: BoxFit.contain,
                                  loadingBuilder: (ctx, child, progress) {
                                    if (progress == null) return child;
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  },
                                  errorBuilder: (ctx, err, stack) => Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.imageOff,
                                          size: 32,
                                          color: p.textMuted,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Gagal memuat gambar',
                                          style: textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(LucideIcons.zoomIn, size: 14, color: p.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Cubitan / scroll untuk memperbesar gambar',
                        style: textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Interactive thumbnail card for both Images and PDF documents,
/// with click-to-preview and quick Download icon.
class EvidenceThumbnailCard extends StatelessWidget {
  const EvidenceThumbnailCard({
    super.key,
    required this.label,
    required this.path,
    required this.fileName,
    required this.services,
    this.subtitle,
    this.width = 148,
    this.imageHeight = 96,
  });

  final String label;
  final String path;
  final String fileName;
  final AppServices services;
  final String? subtitle;
  final double width;
  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isPdf = ImageStorageRepository.isPdfPath(path);
    final localBytes =
        services.imageStorageRepository.getLocalPreviewBytes(path);

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => EvidencePhotoViewer.show(
              context,
              label: label,
              path: path,
              fileName: fileName,
              services: services,
              subtitle: subtitle,
            ),
            child: Stack(
              children: [
                SizedBox(
                  height: imageHeight,
                  width: double.infinity,
                  child: isPdf
                      ? Container(
                          color: p.dangerTint,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.fileText,
                                size: 28,
                                color: p.danger,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'PDF',
                                style: AppTheme.mono(
                                  color: p.danger,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        )
                      : (localBytes != null
                          ? Image.memory(localBytes, fit: BoxFit.cover)
                          : FutureBuilder<String?>(
                              future: services.imageStorageRepository
                                  .getSignedUrl(path),
                              builder: (context, snap) {
                                if (snap.hasData && snap.data != null) {
                                  return Image.network(
                                    snap.data!,
                                    fit: BoxFit.cover,
                                  );
                                }
                                return Center(
                                  child: Icon(
                                    LucideIcons.image,
                                    size: 22,
                                    color: p.textMuted,
                                  ),
                                );
                              },
                            )),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.58),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      isPdf ? LucideIcons.externalLink : LucideIcons.maximize2,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                IconButton(
                  onPressed: () => EvidencePhotoViewer.downloadPath(
                    context,
                    path: path,
                    fileName: fileName,
                    services: services,
                  ),
                  icon: Icon(
                    LucideIcons.download,
                    size: 14,
                    color: p.accentInk,
                  ),
                  tooltip: 'Download $label',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
