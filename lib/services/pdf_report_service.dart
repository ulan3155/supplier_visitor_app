import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/utils/date_formatters.dart';
import '../models/pos_settings.dart';
import '../models/suspicious_report.dart';
import '../models/visit.dart';

class PdfReportService {
  const PdfReportService._();

  static Future<Uint8List> buildReceivingReport({
    required List<Visit> visits,
    required PosSettings settings,
    required DateTime startDate,
    required DateTime endDate,
    required String generatedBy,
  }) async {
    final doc = pw.Document(
      title: 'Laporan Kunjungan Pos Security',
      author: generatedBy,
    );

    final activeCount = visits.where((v) => v.isActive).length;
    final doneCount = visits.where((v) => !v.isActive).length;
    final overstayCount = visits
        .where((v) => v.isOverstay(settings.overstayHours))
        .length;

    const inkPrimary = PdfColor.fromInt(0xFF111315);
    const inkSecondary = PdfColor.fromInt(0xFF4B525A);
    const borderCol = PdfColor.fromInt(0xFFD5D9DF);
    const headerBg = PdfColor.fromInt(0xFFF2F4F7);
    const accentAmber = PdfColor.fromInt(0xFFB45309);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      settings.companyDisplayName,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: inkPrimary,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Laporan Keamanan Kunjungan Tamu & Visitor — ${settings.siteLocation}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: inkSecondary,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Periode: ${DateFormatters.date(startDate)} s/d ${DateFormatters.date(endDate)}',
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                        color: inkPrimary,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Dicetak: ${DateFormatters.dateTime(DateTime.now())} oleh $generatedBy',
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        color: inkSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Container(height: 2, color: accentAmber),
            pw.SizedBox(height: 10),
          ],
        ),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Visitor Management App — Log Keamanan Kunjungan Pos Security',
                style: const pw.TextStyle(fontSize: 8, color: inkSecondary),
              ),
              pw.Text(
                'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: inkSecondary),
              ),
            ],
          ),
        ),
        build: (context) => [
          pw.Row(
            children: [
              _summaryBox('Total Kunjungan', '${visits.length}', borderCol, inkPrimary, inkSecondary),
              pw.SizedBox(width: 8),
              _summaryBox('Kartu Dipinjam', '$activeCount', borderCol, accentAmber, inkSecondary),
              pw.SizedBox(width: 8),
              _summaryBox('Selesai', '$doneCount', borderCol, const PdfColor.fromInt(0xFF15803D), inkSecondary),
              pw.SizedBox(width: 8),
              _summaryBox('Overstay (>${settings.overstayHours}j)', '$overstayCount', borderCol, const PdfColor.fromInt(0xFFB91C1C), inkSecondary),
            ],
          ),
          pw.SizedBox(height: 12),
          if (visits.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderCol),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Center(
                child: pw.Text(
                  'Tidak ada data kunjungan pada periode yang dipilih.',
                  style: const pw.TextStyle(fontSize: 10, color: inkSecondary),
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderCol, width: 0.6),
              headerDecoration: const pw.BoxDecoration(color: headerBg),
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: inkPrimary,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8, color: inkPrimary),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(24),
                1: const pw.FixedColumnWidth(52),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.6),
                4: const pw.FixedColumnWidth(72),
                5: const pw.FixedColumnWidth(68),
                6: const pw.FixedColumnWidth(68),
                7: const pw.FixedColumnWidth(54),
                8: const pw.FlexColumnWidth(1.0),
              },
              headers: const [
                'No',
                'Kartu',
                'Pengunjung / Instansi',
                'Keperluan & Tujuan',
                'Plat Kendaraan',
                'Masuk',
                'Keluar',
                'Status',
                'Petugas',
              ],
              data: List.generate(visits.length, (index) {
                final v = visits[index];
                final overstay = v.isOverstay(settings.overstayHours);
                final statusText = overstay
                    ? 'Overstay'
                    : v.activeStatusLabel;
                final keperluan = [
                  v.visitPurpose,
                  if (v.hostTarget.isNotEmpty) 'PIC/Area: ${v.hostTarget}',
                  if (v.escortName.isNotEmpty) 'Pendamping: ${v.escortName}',
                ].join('\n');
                final pengunjung = [
                  '${v.displayPrimaryTitle}${v.personCount > 1 ? ' (${v.personCount} org)' : ''}',
                  if (v.visitCategory == VisitCategory.instansi)
                    'PJ: ${v.visitorName}${v.positionTitle.isNotEmpty ? ' (${v.positionTitle})' : ''}'
                  else if (v.companyName.isNotEmpty &&
                      v.visitCategory == VisitCategory.reguler)
                    v.companyName,
                  if (v.phoneNumber.isNotEmpty) v.phoneNumber,
                ].join('\n');
                final petugas = v.checkOutOfficerName != null &&
                        v.checkOutOfficerName!.isNotEmpty &&
                        v.checkOutOfficerName != v.checkInOfficerName
                    ? 'In: ${v.checkInOfficerName}\nOut: ${v.checkOutOfficerName}'
                    : v.checkInOfficerName;
                return [
                  '${index + 1}',
                  v.hasVisitorCard ? v.allCardsSummary : v.displayCardTag,
                  pengunjung,
                  keperluan,
                  v.vehiclePlate.isEmpty ? '-' : v.vehiclePlate,
                  '${DateFormatters.dateShort(v.checkInAt)}\n${DateFormatters.time(v.checkInAt)}',
                  v.checkOutAt != null
                      ? '${DateFormatters.dateShort(v.checkOutAt!)}\n${DateFormatters.time(v.checkOutAt!)}'
                      : '-',
                  statusText,
                  petugas,
                ];
              }),
            ),
          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _signatureBlock('Petugas Pos Security', generatedBy, inkPrimary, inkSecondary),
              _signatureBlock('Mengetahui, Supervisor / Admin', '____________________', inkPrimary, inkSecondary),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryBox(
    String label,
    String value,
    PdfColor borderCol,
    PdfColor valueCol,
    PdfColor labelCol,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: borderCol, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(fontSize: 8, color: labelCol),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: valueCol,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds an official A4 portrait Police Incident Report PDF ready to print,
  /// hand over to SPKT Polsek/Polres, or attach to POLRI WhatsApp / Email / Dumas.
  static Future<Uint8List> buildPolriSuspiciousReport({
    required SuspiciousReport report,
    required PosSettings settings,
    required String generatedBy,
    String targetPolriUnit = '',
    String chronology = '',
    String initialAction = '',
    String reporterPhone = '',
    Uint8List? idCardPhotoBytes,
    Uint8List? facePhotoBytes,
  }) async {
    final doc = pw.Document(
      title: 'Laporan POLRI - ${report.polriReferenceNumber}',
      author: generatedBy,
    );

    const inkPrimary = PdfColor.fromInt(0xFF111315);
    const inkSecondary = PdfColor.fromInt(0xFF4B525A);
    const borderCol = PdfColor.fromInt(0xFFD0D5DD);
    const headerBg = PdfColor.fromInt(0xFFF2F4F7);
    const dangerRed = PdfColor.fromInt(0xFFB91C1C);
    const dangerTint = PdfColor.fromInt(0xFFFEF2F2);

    final unitTujuan = targetPolriUnit.trim().isEmpty
        ? 'Kepolisian Sektor / Resor Setempat (Cq. SPKT POLRI)'
        : targetPolriUnit.trim();
    final resolvedChronology = chronology.trim().isEmpty
        ? report.defaultPolriChronology
        : chronology.trim();
    final resolvedAction = initialAction.trim().isEmpty
        ? SuspiciousReport.defaultPolriInitialAction
        : initialAction.trim();

    final idImage = _tryDecodePdfImage(idCardPhotoBytes);
    final faceImage = _tryDecodePdfImage(facePhotoBytes);

    pw.Widget sectionTitle(String text) {
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: const pw.BoxDecoration(
          color: headerBg,
          border: pw.Border(
            left: pw.BorderSide(color: dangerRed, width: 3),
          ),
        ),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: inkPrimary,
          ),
        ),
      );
    }

    pw.Widget kvTable(List<(String, String)> rows) {
      return pw.Table(
        border: pw.TableBorder.all(color: borderCol, width: 0.5),
        columnWidths: const {
          0: pw.FixedColumnWidth(155),
          1: pw.FlexColumnWidth(1),
        },
        children: rows.map((row) {
          return pw.TableRow(
            children: [
              pw.Container(
                color: const PdfColor.fromInt(0xFFFAFAFB),
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.Text(
                  row.$1,
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: inkSecondary,
                  ),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.Text(
                  row.$2.trim().isEmpty ? '-' : row.$2.trim(),
                  style: const pw.TextStyle(fontSize: 8.5, color: inkPrimary),
                ),
              ),
            ],
          );
        }).toList(),
      );
    }

    pw.Widget photoBox({
      required String title,
      required pw.MemoryImage? image,
      required String fallbackNote,
    }) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: borderCol, width: 0.8),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: inkPrimary,
                ),
              ),
              pw.SizedBox(height: 6),
              if (image != null)
                pw.Container(
                  height: 130,
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  color: const PdfColor.fromInt(0xFFF8FAFC),
                  child: pw.Image(image, fit: pw.BoxFit.contain),
                )
              else
                pw.Container(
                  height: 90,
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  padding: const pw.EdgeInsets.all(8),
                  color: const PdfColor.fromInt(0xFFF8FAFC),
                  child: pw.Text(
                    fallbackNote,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: inkSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        settings.companyDisplayName.toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: inkPrimary,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Unit Keamanan / Pos Security - ${settings.siteLocation}',
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: pw.BoxDecoration(
                        color: dangerTint,
                        border: pw.Border.all(color: dangerRed, width: 0.8),
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Text(
                        'SIAP KIRIM POLRI / SPKT',
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                          color: dangerRed,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'No. Ref: ${report.polriReferenceNumber}',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: inkPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Container(height: 2, color: dangerRed),
            pw.SizedBox(height: 10),
          ],
        ),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Dokumen Resmi Pos Keamanan | Darurat POLRI 24 Jam: Call Center 110',
                style: const pw.TextStyle(fontSize: 7.5, color: inkSecondary),
              ),
              pw.Text(
                'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 7.5, color: inkSecondary),
              ),
            ],
          ),
        ),
        build: (context) => [
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  'LAPORAN KEJADIAN ORANG / TAMU MENCURIGAKAN',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: inkPrimary,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Untuk Disampaikan Kepada Kepolisian Negara Republik Indonesia (POLRI)',
                  style: const pw.TextStyle(fontSize: 8.5, color: inkSecondary),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          kvTable([
            ('Kepada Yth.', unitTujuan),
            ('Perihal', 'Laporan Kejadian Orang / Tamu Mencurigakan'),
            ('Nomor Referensi', report.polriReferenceNumber),
            ('Waktu Kejadian', '${DateFormatters.dateTime(report.createdAt)} WIB'),
            ('Dicetak Pada', '${DateFormatters.dateTime(DateTime.now())} WIB oleh $generatedBy'),
          ]),
          pw.SizedBox(height: 12),

          sectionTitle('I. IDENTITAS PELAPOR & TEMPAT KEJADIAN PERKARA (TKP)'),
          pw.SizedBox(height: 6),
          kvTable([
            ('Instansi / Perusahaan', settings.companyDisplayName),
            ('Lokasi Pos / TKP', settings.siteLocation),
            ('Petugas Pelapor', report.reportedByName),
            if (reporterPhone.trim().isNotEmpty)
              ('Kontak Pelapor / Pos', reporterPhone.trim()),
            if (report.reviewedByName != null &&
                report.reviewedByName!.trim().isNotEmpty)
              ('Supervisor / Peninjau', report.reviewedByName!.trim()),
            ('Status Penanganan', report.status.label),
          ]),
          pw.SizedBox(height: 12),

          sectionTitle('II. DATA TERLAPOR / ORANG MENCURIGAKAN'),
          pw.SizedBox(height: 6),
          kvTable([
            ('Nama (Sesuai Pengakuan)', report.visitorName),
            (
              'Asal Perusahaan / Instansi',
              report.companyName.trim().isEmpty
                  ? 'Perorangan / Tidak disebutkan'
                  : report.companyName,
            ),
            ('Nomor Telepon / HP', report.phoneNumber),
            (
              'Kategori & Jumlah Orang',
              '${report.visitCategory.toUpperCase()} (${report.personCount} orang)',
            ),
            ('Identitas Diperlihatkan', report.idLabel),
            ('Kendaraan & Nomor Polisi', report.vehicleSummary.replaceAll('·', '-')),
            ('Tujuan / PIC Diklaim', report.hostTarget),
            ('Keperluan Diklaim', report.visitPurpose),
          ]),
          pw.SizedBox(height: 12),

          sectionTitle('III. ALASAN KECURIGAAN, KRONOLOGI & TINDAKAN AWAL'),
          pw.SizedBox(height: 6),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: dangerTint,
              border: pw.Border.all(color: dangerRed, width: 0.7),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Alasan Utama Kecurigaan:',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: dangerRed,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  report.suspicionReason.trim().isEmpty
                      ? '-'
                      : report.suspicionReason.trim(),
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: inkPrimary,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          kvTable([
            ('Kronologi Singkat', resolvedChronology),
            ('Tindakan Awal Pos', resolvedAction),
          ]),
          pw.SizedBox(height: 12),

          sectionTitle('IV. LAMPIRAN BUKTI VISUAL'),
          pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              photoBox(
                title: 'Lampiran 1: Foto ${report.idLabel}',
                image: idImage,
                fallbackNote: report.idCardPhotoPath.trim().isNotEmpty
                    ? 'Foto identitas tersimpan di arsip digital (${report.idCardPhotoPath}). Lampirkan file foto secara terpisah bila belum termuat.'
                    : 'Foto identitas belum dilampirkan.',
              ),
              pw.SizedBox(width: 10),
              photoBox(
                title: 'Lampiran 2: Foto Wajah Terlapor',
                image: faceImage,
                fallbackNote: (report.facePhotoPath != null &&
                        report.facePhotoPath!.trim().isNotEmpty)
                    ? 'Foto wajah tersimpan di arsip digital (${report.facePhotoPath}).'
                    : 'Foto wajah tidak diambil pada saat kejadian.',
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Catatan Kepatuhan UU PDP: Dokumentasi identitas dan foto wajah di atas dilampirkan secara terbatas hanya untuk kepentingan pelaporan keamanan dan penegakan hukum kepada Kepolisian Negara Republik Indonesia (POLRI).',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontStyle: pw.FontStyle.italic,
              color: inkSecondary,
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Demikian laporan kejadian ini dibuat dengan sebenar-benarnya untuk dapat dipergunakan sebagai dasar tindak lanjut oleh pihak Kepolisian (POLRI). Atas perhatian dan bantuannya kami ucapkan terima kasih.',
            style: const pw.TextStyle(fontSize: 8.5, color: inkPrimary),
          ),
          pw.SizedBox(height: 22),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _signatureBlock(
                'Pelapor (Petugas Pos)',
                report.reportedByName,
                inkPrimary,
                inkSecondary,
              ),
              _signatureBlock(
                'Mengetahui, Supervisor / Admin',
                (report.reviewedByName != null &&
                        report.reviewedByName!.trim().isNotEmpty)
                    ? report.reviewedByName!.trim()
                    : '____________________',
                inkPrimary,
                inkSecondary,
              ),
              _signatureBlock(
                'Diterima Oleh, Petugas SPKT POLRI',
                '____________________',
                inkPrimary,
                inkSecondary,
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.MemoryImage? _tryDecodePdfImage(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  static pw.Widget _signatureBlock(
    String title,
    String name,
    PdfColor primary,
    PdfColor secondary,
  ) {
    return pw.Column(
      children: [
        pw.Text(title, style: pw.TextStyle(fontSize: 9, color: secondary)),
        pw.SizedBox(height: 40),
        pw.Text(
          name,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: primary,
          ),
        ),
      ],
    );
  }
}
