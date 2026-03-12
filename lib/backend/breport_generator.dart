import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'dart:io';

class ReportGenerator {
  static final ReportGenerator getInstance = ReportGenerator._();
  ReportGenerator._();

  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/name.txt');
  }

  Future<String> _getShopName() async {
    try {
      final file = await _localFile;
      if (await file.exists()) {
        String contents = await file.readAsString();
        return contents.trim().isNotEmpty ? contents.trim() : 'Shop';
      }
      return 'Shop';
    } catch (e) {
      return 'Shop';
    }
  }

  /// Generate and print/download Transaction Report PDF
  Future<void> generateTransactionReport({
    required List<Map<String, dynamic>> transactions,
    required DateTime startDate,
    required DateTime endDate,
    required double totalIncome,
    required double totalExpense,
    required double balance,
    String currency = 'PKR',
  }) async {
    final shopName = await _getShopName();
    final pdf = pw.Document();

    final dateFormat = DateFormat('dd MMM yyyy');
    final dateRange =
        '${dateFormat.format(startDate)} - ${dateFormat.format(endDate)}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildReportHeader(
          shopName: shopName,
          reportTitle: 'Transaction Report',
          dateRange: dateRange,
        ),
        footer: (context) => _buildReportFooter(context),
        build: (context) => [
          // Summary Section
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  'Total Income',
                  '$currency ${totalIncome.toStringAsFixed(2)}',
                  PdfColors.green700,
                ),
                _buildSummaryItem(
                  'Total Expense',
                  '$currency ${totalExpense.toStringAsFixed(2)}',
                  PdfColors.red700,
                ),
                _buildSummaryItem(
                  'Net Balance',
                  '$currency ${balance.toStringAsFixed(2)}',
                  balance >= 0 ? PdfColors.blue700 : PdfColors.red700,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Transactions Table
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2),
              3: const pw.FlexColumnWidth(1),
              4: const pw.FlexColumnWidth(1.5),
            },
            children: [
              // Header Row
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.blue700),
                children: [
                  _buildTableHeader('Date'),
                  _buildTableHeader('Customer'),
                  _buildTableHeader('Description'),
                  _buildTableHeader('Type'),
                  _buildTableHeader('Amount'),
                ],
              ),
              // Data Rows
              ...transactions.map((txn) {
                DateTime date = txn['date'] is DateTime
                    ? txn['date']
                    : DateTime.tryParse(txn['date'].toString()) ??
                          DateTime.now();
                String type = txn['type']?.toString() ?? 'income';
                bool isIncome = type == 'income';
                double amount = (txn['amount'] as num?)?.toDouble() ?? 0;

                return pw.TableRow(
                  children: [
                    _buildTableCell(DateFormat('dd/MM/yy').format(date)),
                    _buildTableCell(txn['customerName'] ?? '-'),
                    _buildTableCell(txn['description'] ?? '-'),
                    _buildTableCell(
                      isIncome ? 'IN' : 'OUT',
                      color: isIncome ? PdfColors.green700 : PdfColors.red700,
                    ),
                    _buildTableCell(
                      '$currency ${amount.toStringAsFixed(2)}',
                      color: isIncome ? PdfColors.green700 : PdfColors.red700,
                    ),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Total Records: ${transactions.length}',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name:
          'Transaction_Report_${DateFormat('yyyyMMdd').format(startDate)}_${DateFormat('yyyyMMdd').format(endDate)}.pdf',
    );
  }

  /// Generate and print/download Credit Report PDF
  Future<void> generateCreditReport({
    required List<Map<String, dynamic>> credits,
    required DateTime startDate,
    required DateTime endDate,
    required double totalCredit,
    required double receivedAmount,
    required int pendingCount,
    String currency = 'PKR',
  }) async {
    final shopName = await _getShopName();
    final pdf = pw.Document();

    final dateFormat = DateFormat('dd MMM yyyy');
    final dateRange =
        '${dateFormat.format(startDate)} - ${dateFormat.format(endDate)}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildReportHeader(
          shopName: shopName,
          reportTitle: 'Credit Report',
          dateRange: dateRange,
        ),
        footer: (context) => _buildReportFooter(context),
        build: (context) => [
          // Summary Section
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  'Total Credit',
                  '$currency ${totalCredit.toStringAsFixed(2)}',
                  PdfColors.teal700,
                ),
                _buildSummaryItem(
                  'Received',
                  '$currency ${receivedAmount.toStringAsFixed(2)}',
                  PdfColors.green700,
                ),
                _buildSummaryItem(
                  'Pending',
                  '$pendingCount entries',
                  PdfColors.orange700,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Credits Table
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2),
              3: const pw.FlexColumnWidth(1.2),
              4: const pw.FlexColumnWidth(1.2),
              5: const pw.FlexColumnWidth(1),
            },
            children: [
              // Header Row
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.teal700),
                children: [
                  _buildTableHeader('Date'),
                  _buildTableHeader('Customer'),
                  _buildTableHeader('Description'),
                  _buildTableHeader('Amount'),
                  _buildTableHeader('Paid'),
                  _buildTableHeader('Status'),
                ],
              ),
              // Data Rows
              ...credits.map((credit) {
                DateTime date = credit['date'] is DateTime
                    ? credit['date']
                    : DateTime.tryParse(credit['date'].toString()) ??
                          DateTime.now();
                double amount = (credit['amount'] as num?)?.toDouble() ?? 0;
                double paid = (credit['paidAmount'] as num?)?.toDouble() ?? 0;
                String status = credit['status']?.toString() ?? 'pending';
                bool isReceivable = credit['type'] == 'receivable';

                return pw.TableRow(
                  children: [
                    _buildTableCell(DateFormat('dd/MM/yy').format(date)),
                    _buildTableCell(credit['customerName'] ?? '-'),
                    _buildTableCell(credit['description'] ?? '-'),
                    _buildTableCell(
                      '$currency ${amount.toStringAsFixed(2)}',
                      color: isReceivable
                          ? PdfColors.green700
                          : PdfColors.red700,
                    ),
                    _buildTableCell('$currency ${paid.toStringAsFixed(2)}'),
                    _buildTableCell(
                      status.toUpperCase(),
                      color: status == 'paid'
                          ? PdfColors.green700
                          : PdfColors.orange700,
                    ),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Total Records: ${credits.length}',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name:
          'Credit_Report_${DateFormat('yyyyMMdd').format(startDate)}_${DateFormat('yyyyMMdd').format(endDate)}.pdf',
    );
  }

  /// Generate and print/download Cash Report PDF
  Future<void> generateCashReport({
    required List<Map<String, dynamic>> cashEntries,
    required DateTime startDate,
    required DateTime endDate,
    required double totalIncome,
    required double totalExpense,
    required double balance,
    String currency = 'PKR',
  }) async {
    final shopName = await _getShopName();
    final pdf = pw.Document();

    final dateFormat = DateFormat('dd MMM yyyy');
    final dateRange =
        '${dateFormat.format(startDate)} - ${dateFormat.format(endDate)}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildReportHeader(
          shopName: shopName,
          reportTitle: 'Cash Report',
          dateRange: dateRange,
        ),
        footer: (context) => _buildReportFooter(context),
        build: (context) => [
          // Summary Section
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  'Total Income',
                  '$currency ${totalIncome.toStringAsFixed(2)}',
                  PdfColors.green700,
                ),
                _buildSummaryItem(
                  'Total Expense',
                  '$currency ${totalExpense.toStringAsFixed(2)}',
                  PdfColors.red700,
                ),
                _buildSummaryItem(
                  'Net Balance',
                  '$currency ${balance.toStringAsFixed(2)}',
                  balance >= 0 ? PdfColors.blue700 : PdfColors.red700,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Cash Entries Table
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2.5),
              3: const pw.FlexColumnWidth(1),
              4: const pw.FlexColumnWidth(1.5),
            },
            children: [
              // Header Row
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.green700),
                children: [
                  _buildTableHeader('Date'),
                  _buildTableHeader('Customer/Party'),
                  _buildTableHeader('Description'),
                  _buildTableHeader('Type'),
                  _buildTableHeader('Amount'),
                ],
              ),
              // Data Rows
              ...cashEntries.map((cash) {
                DateTime date = cash['date'] is DateTime
                    ? cash['date']
                    : DateTime.tryParse(cash['date'].toString()) ??
                          DateTime.now();
                String type = cash['type']?.toString() ?? 'income';
                bool isIncome = type == 'income';
                double amount = (cash['amount'] as num?)?.toDouble() ?? 0;

                return pw.TableRow(
                  children: [
                    _buildTableCell(DateFormat('dd/MM/yy').format(date)),
                    _buildTableCell(cash['customerName'] ?? '-'),
                    _buildTableCell(cash['description'] ?? '-'),
                    _buildTableCell(
                      isIncome ? 'IN' : 'OUT',
                      color: isIncome ? PdfColors.green700 : PdfColors.red700,
                    ),
                    _buildTableCell(
                      '$currency ${amount.toStringAsFixed(2)}',
                      color: isIncome ? PdfColors.green700 : PdfColors.red700,
                    ),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Total Records: ${cashEntries.length}',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name:
          'Cash_Report_${DateFormat('yyyyMMdd').format(startDate)}_${DateFormat('yyyyMMdd').format(endDate)}.pdf',
    );
  }

  // Helper widgets
  pw.Widget _buildReportHeader({
    required String shopName,
    required String reportTitle,
    required String dateRange,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  shopName,
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue800,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  reportTitle,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: pw.BoxDecoration(
                color: PdfColors.blue50,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Date Range',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey600,
                    ),
                  ),
                  pw.Text(
                    dateRange,
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blue800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: PdfColors.grey300),
        pw.SizedBox(height: 16),
      ],
    );
  }

  pw.Widget _buildReportFooter(pw.Context context) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Text(
        'Page ${context.pageNumber} of ${context.pagesCount}',
        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
      ),
    );
  }

  pw.Widget _buildSummaryItem(String label, String value, PdfColor color) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildTableHeader(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
  }

  pw.Widget _buildTableCell(String text, {PdfColor? color}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(6),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        style: pw.TextStyle(fontSize: 9, color: color ?? PdfColors.black),
        textAlign: pw.TextAlign.center,
        maxLines: 2,
      ),
    );
  }
}
