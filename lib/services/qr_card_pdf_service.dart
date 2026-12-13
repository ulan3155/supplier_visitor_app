import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/pos_settings.dart';
import '../models/visitor_card.dart';

/// Generates a printable A4 sheet of physical VISITOR cards complete with
/// high-contrast QR codes (`VISITOR_CARD:VIS-01`) ready for lanyard printing.
class QrCardPdfService {
  const QrCardPdfService._();

  static Future<Uint8List> buildCardsPdf({
    required List<VisitorCard> cards,
    required PosSettings settings,
  }) async {
    final doc = pw.Document(title: 'Kartu VISITOR QR — ${settings.companyDisplayName}');
    const perPage = 6; // 2 columns x 3 rows

    for (var offset = 0; offset < cards.length; offset += perPage) {
      final slice = cards.skip(offset).take(perPage).toList();
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(20),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Lembar Cetak Kartu VISITOR QR — ${settings.companyDisplayName}',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF111315),
                      ),
                    ),
                    pw.Text(
                      'Gunting sesuai garis tepi',
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        color: PdfColor.fromInt(0xFF4B525A),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 12),
                pw.Expanded(
                  child: pw.GridView(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.92,
                    children: slice.map((c) => _buildSingleCard(c, settings)).toList(),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _buildSingleCard(VisitorCard card, PosSettings settings) {
    const darkBg = PdfColor.fromInt(0xFF15181C);
    const accentAmber = PdfColor.fromInt(0xFFD97706);
    const borderCol = PdfColor.fromInt(0xFFCBD2D9);
    const textPrimary = PdfColor.fromInt(0xFF111315);
    const textMuted = PdfColor.fromInt(0xFF52606D);

    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: borderCol, width: 1),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: const pw.BoxDecoration(
              color: darkBg,
              borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(7)),
            ),
            child: pw.Column(
              children: [
                // Lanyard slot guide
                pw.Container(
                  width: 34,
                  height: 5,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  settings.companyDisplayName,
                  maxLines: 1,
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColor.fromInt(0xFFA3ABB5),
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'KARTU VISITOR',
                  style: pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          pw.Container(height: 3, color: accentAmber),
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(10),
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    card.cardNumber,
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: textPrimary,
                      font: pw.Font.courierBold(),
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: borderCol, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: card.qrCode,
                      width: 92,
                      height: 92,
                      drawText: false,
                    ),
                  ),
                  pw.Text(
                    'Scan QR di Pos Security saat pengembalian kartu untuk mengambil tanda pengenal jaminan',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 7.5, color: textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
