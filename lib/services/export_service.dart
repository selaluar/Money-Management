import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/utils/formatters.dart';
import '../core/utils/period.dart';
import '../core/utils/wib_time.dart';
import '../data/models/transaction.dart';
import 'finance_calculator.dart';

class ExportService {
  ExportService._();

  /// Menghasilkan isi CSV dengan UTF-8 BOM agar rapi saat dibuka di Excel.
  static String buildCsv(List<TransactionModel> transactions) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln('Tanggal (WIB),Waktu,Jenis,Kategori,Nominal (Rp),Metode,Catatan');
    for (final tx in transactions) {
      final w = tx.wallTime;
      final date =
          '${w.year.toString().padLeft(4, '0')}-${w.month.toString().padLeft(2, '0')}-${w.day.toString().padLeft(2, '0')}';
      final time =
          '${w.hour.toString().padLeft(2, '0')}:${w.minute.toString().padLeft(2, '0')}';
      buf.writeln([
        date,
        time,
        tx.type.label,
        _csvCell(tx.categoryName ?? 'Lainnya'),
        tx.amount.toString(),
        _csvCell(tx.method),
        _csvCell(tx.note),
      ].join(','));
    }
    return buf.toString();
  }

  static String _csvCell(String raw) {
    final clean = raw.replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  static Future<File> writeCsvFile(
    List<TransactionModel> transactions, {
    required String label,
  }) async {
    final dir = await getTemporaryDirectory();
    final safe = label.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File(p.join(
      dir.path,
      'MoneyDaily_${safe}_${DateFmt.fileStamp(WibTime.now())}.csv',
    ));
    await file.writeAsString(buildCsv(transactions), flush: true);
    return file;
  }

  /// Menghasilkan laporan PDF profesional untuk periode terpilih.
  static Future<File> writePdfReport({
    required List<TransactionModel> transactions,
    required DateRange range,
    required int currentBalance,
    required int initialBalance,
  }) async {
    final summary = FinanceCalculator.summarize(transactions);
    final avgNet = FinanceCalculator.averageNetPerDay(summary, range.dayCount);
    final expenseByCat =
        FinanceCalculator.categoryTotals(transactions, TxType.expense);

    const navy = PdfColor.fromInt(0xFF14284B);
    const incomeGreen = PdfColor.fromInt(0xFF128A4F);
    const expenseRed = PdfColor.fromInt(0xFFD23F3F);
    const muted = PdfColor.fromInt(0xFF6B7280);
    const line = PdfColor.fromInt(0xFFE6E8EC);
    const softBg = PdfColor.fromInt(0xFFF5F6F8);

    final doc = pw.Document(title: 'Laporan Keuangan MoneyDaily');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: line)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'MoneyDaily',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  pw.Text(
                    'Laporan Keuangan Pribadi (WIB)',
                    style: const pw.TextStyle(fontSize: 9, color: muted),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    DateFmt.range(range.start, range.end),
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  pw.Text(
                    'Dicetak: ${DateFmt.dateTime(WibTime.now())} WIB',
                    style: const pw.TextStyle(fontSize: 8, color: muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 8),
          child: pw.Text(
            'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: muted),
          ),
        ),
        build: (ctx) => [
          pw.SizedBox(height: 14),
          // Kartu ringkasan
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: softBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: line),
            ),
            child: pw.Column(
              children: [
                pw.Row(
                  children: [
                    _pdfMetric('Saldo Saat Ini', Rupiah.format(currentBalance),
                        navy),
                    _pdfMetric('Saldo Awal', Rupiah.format(initialBalance),
                        muted),
                    _pdfMetric(
                      'Rata-rata Bersih/Hari',
                      Rupiah.format(avgNet.round(), withSign: true),
                      avgNet >= 0 ? incomeGreen : expenseRed,
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),
                pw.Divider(color: line, height: 1),
                pw.SizedBox(height: 10),
                pw.Row(
                  children: [
                    _pdfMetric('Total Pemasukan',
                        Rupiah.format(summary.income), incomeGreen),
                    _pdfMetric('Total Pengeluaran',
                        Rupiah.format(summary.expense), expenseRed),
                    _pdfMetric(
                      'Pendapatan Bersih',
                      Rupiah.format(summary.net, withSign: true),
                      summary.net >= 0 ? incomeGreen : expenseRed,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (expenseByCat.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Ringkasan Pengeluaran per Kategori',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: navy,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: navy),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              border: pw.TableBorder.all(color: line, width: 0.5),
              headers: const ['Kategori', 'Transaksi', 'Total', 'Porsi'],
              data: [
                for (final c in expenseByCat)
                  [
                    c.name,
                    '${c.count}x',
                    Rupiah.format(c.total),
                    '${(c.share * 100).toStringAsFixed(1)}%',
                  ]
              ],
            ),
          ],
          pw.SizedBox(height: 18),
          pw.Text(
            'Daftar Transaksi (${transactions.length})',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: navy,
            ),
          ),
          pw.SizedBox(height: 6),
          if (transactions.isEmpty)
            pw.Text(
              'Tidak ada transaksi pada periode ini.',
              style: const pw.TextStyle(fontSize: 10, color: muted),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: navy),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              border: pw.TableBorder.all(color: line, width: 0.5),
              headers: const [
                'Tanggal',
                'Jenis',
                'Kategori',
                'Metode',
                'Nominal',
                'Catatan',
              ],
              data: [
                for (final tx in transactions)
                  [
                    DateFmt.dateTime(tx.wallTime),
                    tx.type.label,
                    tx.categoryName ?? 'Lainnya',
                    tx.method,
                    Rupiah.format(tx.signedAmount, withSign: true),
                    tx.note.isEmpty ? '-' : tx.note,
                  ]
              ],
            ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(p.join(
      dir.path,
      'MoneyDaily_Laporan_${DateFmt.fileStamp(WibTime.now())}.pdf',
    ));
    await file.writeAsBytes(await doc.save(), flush: true);
    return file;
  }

  static pw.Widget _pdfMetric(String label, String value, PdfColor color) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label,
              style: const pw.TextStyle(
                  fontSize: 8, color: PdfColor.fromInt(0xFF6B7280))),
          pw.SizedBox(height: 3),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
