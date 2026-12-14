import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/utils/date_formatters.dart';
import '../models/pos_settings.dart';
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
