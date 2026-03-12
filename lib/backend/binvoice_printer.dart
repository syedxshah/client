import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class InvoicePrinter {
  static final InvoicePrinter getInstance = InvoicePrinter._();
  InvoicePrinter._();

  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/name.txt');
  }

  /// Reads shop name from name.txt file in documents directory
  /// Returns 'Shop' if file not found or error occurs
  Future<String> _getShopName() async {
    try {
      final file = await _localFile;

      if (await file.exists()) {
        String contents = await file.readAsString();
        return contents.trim().isNotEmpty ? contents.trim() : 'Shop';
      } else {
        return 'Shop';
      }
    } catch (e) {
      print('Error reading shop name: $e');
      return 'Shop';
    }
  }

  /// Prints invoice for 58mm thermal printer
  Future<void> printBill({
    required String invoiceId,
    required String customerName,
    String customerPhone = '',
    required List<Map<String, dynamic>> items,
    required double grandTotal,
    required String paymentMethod,
    required DateTime invoiceDate,
    String currency = 'PKR',
    double cashAmount = 0,
    double creditAmount = 0,
    double previousBalance = 0, // Positive = advance, Negative = due
    String remark = '',
    int totalThaan = 0,
    double totalMeter = 0,
  }) async {
    try {
      final shopName = await _getShopName();

      // 58mm thermal paper width (~165 points)
      const double paperWidth = 165;
      const pageFormat = PdfPageFormat(
        paperWidth,
        double.infinity,
        marginAll: 8,
      );

      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                // Shop Name with Orange styling
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 6),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.deepOrange,
                  ),
                  child: pw.Text(
                    shopName,
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.SizedBox(height: 6),

                // Invoice badge
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.deepOrange50,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'INVOICE',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.deepOrange,
                    ),
                  ),
                ),
                pw.SizedBox(height: 4),

                // Invoice number & date
                pw.Text(
                  '#$invoiceId',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _formatDate(invoiceDate),
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: PdfColors.grey600,
                  ),
                ),
                pw.SizedBox(height: 8),

                // Orange divider
                pw.Container(height: 1, color: PdfColors.deepOrange),
                pw.SizedBox(height: 6),

                // Customer section
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'BILL TO',
                        style: pw.TextStyle(
                          fontSize: 6,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.deepOrange,
                        ),
                      ),
                      pw.Text(
                        customerName,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      if (customerPhone.isNotEmpty)
                        pw.Text(
                          customerPhone,
                          style: const pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.grey700,
                          ),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 8),

                // Items header
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(
                    vertical: 3,
                    horizontal: 4,
                  ),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.deepOrange100,
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'ITEMS',
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.deepOrange900,
                        ),
                      ),
                      pw.Text(
                        'TOTAL',
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.deepOrange900,
                        ),
                      ),
                    ],
                  ),
                ),

                // Items list (grouped)
                ..._buildGroupedItems(items, currency),

                // Grand Thaan & Meter Summary
                if (totalThaan > 0 || totalMeter > 0)
                  pw.Container(
                    width: double.infinity,
                    margin: const pw.EdgeInsets.only(top: 4),
                    padding: const pw.EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 6,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.blue50,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text(
                          'Total: $totalThaan Thaan • ${totalMeter.toStringAsFixed(1)} Meter',
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blue800,
                          ),
                        ),
                      ],
                    ),
                  ),

                pw.SizedBox(height: 8),

                // Grand Total with orange box
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.deepOrange,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'GRAND TOTAL',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      pw.Text(
                        '$currency ${grandTotal.toStringAsFixed(0)}',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 6),

                // Payment breakdown
                _buildPaymentSection(
                  paymentMethod,
                  grandTotal,
                  cashAmount,
                  creditAmount,
                  currency,
                ),

                // Previous Balance Section
                if (previousBalance != 0)
                  pw.Container(
                    width: double.infinity,
                    margin: const pw.EdgeInsets.only(top: 6),
                    padding: const pw.EdgeInsets.all(6),
                    decoration: pw.BoxDecoration(
                      color: previousBalance > 0
                          ? PdfColors.green50
                          : PdfColors.red50,
                      borderRadius: pw.BorderRadius.circular(4),
                      border: pw.Border.all(
                        color: previousBalance > 0
                            ? PdfColors.green300
                            : PdfColors.red300,
                        width: 0.5,
                      ),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          previousBalance > 0
                              ? 'ADVANCE BALANCE'
                              : 'PREVIOUS DUE',
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                            color: previousBalance > 0
                                ? PdfColors.green800
                                : PdfColors.red800,
                          ),
                        ),
                        pw.Text(
                          previousBalance > 0
                              ? '+$currency ${previousBalance.toStringAsFixed(0)}'
                              : '-$currency ${previousBalance.abs().toStringAsFixed(0)}',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: previousBalance > 0
                                ? PdfColors.green700
                                : PdfColors.red700,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Remark Section
                if (remark.isNotEmpty)
                  pw.Container(
                    width: double.infinity,
                    margin: const pw.EdgeInsets.only(top: 6),
                    padding: const pw.EdgeInsets.all(6),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'REMARK',
                          style: pw.TextStyle(
                            fontSize: 6,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          remark,
                          style: const pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.grey800,
                          ),
                        ),
                      ],
                    ),
                  ),
                pw.SizedBox(height: 10),

                // Footer
                pw.Container(height: 0.5, color: PdfColors.grey300),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Thank you for your purchase!',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.deepOrange,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 15),
              ],
            );
          },
        ),
      );

      // Save to temp and auto-print
      final pdfBytes = await pdf.save();
      final tempDir = await Directory.systemTemp.createTemp('invoice_');
      final pdfFile = File('${tempDir.path}\\Invoice_$invoiceId.pdf');
      await pdfFile.writeAsBytes(pdfBytes);

      // Open PDF and trigger print dialog
      if (Platform.isWindows) {
        // Open file and send Ctrl+P via PowerShell
        await Process.run('powershell', [
          '-Command',
          '''
          Add-Type -AssemblyName System.Windows.Forms
          Start-Process "${pdfFile.path}"
          Start-Sleep -Milliseconds 1500
          [System.Windows.Forms.SendKeys]::SendWait("^p")
          ''',
        ]);
      } else {
        await Printing.layoutPdf(
          onLayout: (PdfPageFormat format) async => pdfBytes,
          name: 'Invoice_$invoiceId',
          format: pageFormat,
        );
      }
    } catch (e) {
      print('Error printing bill: $e');
      rethrow;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  /// Groups items by itemName + itemDescription
  Map<String, List<Map<String, dynamic>>> _groupItems(
    List<Map<String, dynamic>> items,
  ) {
    Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var item in items) {
      String itemName = item['itemName'] ?? '';
      String itemDesc = item['itemDescription'] ?? '';
      String key = '$itemName|$itemDesc';
      grouped.putIfAbsent(key, () => []);
      grouped[key]!.add(item);
    }
    return grouped;
  }

  /// Builds grouped items widgets for PDF
  List<pw.Widget> _buildGroupedItems(
    List<Map<String, dynamic>> items,
    String currency,
  ) {
    final grouped = _groupItems(items);
    List<pw.Widget> widgets = [];

    int groupIndex = 0;
    for (var entry in grouped.entries) {
      List<Map<String, dynamic>> subItems = entry.value;
      String itemName = subItems.first['itemName'] ?? '';
      String itemDesc = subItems.first['itemDescription'] ?? '';
      String displayName = itemDesc.isNotEmpty
          ? '$itemName ($itemDesc)'
          : itemName;

      // Calculate totals for this group
      int totalThaan = subItems.fold(
        0,
        (sum, i) => sum + ((i['thaan'] as num?)?.toInt() ?? 1),
      );
      double totalMeters = subItems.fold(0.0, (sum, i) {
        int thaan = (i['thaan'] as num?)?.toInt() ?? 1;
        double meter = (i['meter'] as num?)?.toDouble() ?? 0;
        return sum + (thaan * meter);
      });
      double totalPrice = subItems.fold(
        0.0,
        (sum, i) => sum + ((i['total'] as num?)?.toDouble() ?? 0),
      );
      double rate = (subItems.first['rate'] as num?)?.toDouble() ?? 0;

      widgets.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 4),
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(
            color: groupIndex % 2 == 0 ? PdfColors.grey50 : PdfColors.white,
            border: const pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5),
            ),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Main item header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      displayName,
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.Text(
                    '$currency ${totalPrice.toStringAsFixed(0)}',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.deepOrange,
                    ),
                  ),
                ],
              ),
              // Totals for main item
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '$totalThaan thaan ${totalMeters.toStringAsFixed(1)}m @ $currency${rate.toStringAsFixed(0)}',
                    style: const pw.TextStyle(
                      fontSize: 6,
                      color: PdfColors.grey600,
                    ),
                  ),
                ],
              ),
              // Sub-items (if more than 1)
              if (subItems.length > 1) ...[
                pw.SizedBox(height: 3),
                pw.Container(height: 0.3, color: PdfColors.grey300),
                pw.SizedBox(height: 3),
                ...subItems.asMap().entries.map((subEntry) {
                  int subIdx = subEntry.key;
                  var subItem = subEntry.value;
                  int thaan = (subItem['thaan'] as num?)?.toInt() ?? 1;
                  double meter = (subItem['meter'] as num?)?.toDouble() ?? 0;
                  double subTotal = (subItem['total'] as num?)?.toDouble() ?? 0;
                  double totalMeterForSub = thaan * meter;

                  return pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 2),
                    child: pw.Row(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 1,
                          ),
                          margin: const pw.EdgeInsets.only(right: 4),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.blue100,
                            borderRadius: pw.BorderRadius.circular(2),
                          ),
                          child: pw.Text(
                            '#${subIdx + 1}',
                            style: pw.TextStyle(
                              fontSize: 5,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.blue800,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            '$thaan × ${meter.toStringAsFixed(1)}m = ${totalMeterForSub.toStringAsFixed(1)}m',
                            style: const pw.TextStyle(
                              fontSize: 6,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Text(
                          '$currency ${subTotal.toStringAsFixed(0)}',
                          style: const pw.TextStyle(
                            fontSize: 6,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            ],
          ),
        ),
      );
      groupIndex++;
    }
    return widgets;
  }

  /// Builds payment section with cash/credit breakdown
  pw.Widget _buildPaymentSection(
    String paymentMethod,
    double grandTotal,
    double cashAmount,
    double creditAmount,
    String currency,
  ) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        color: paymentMethod == 'cash'
            ? PdfColors.green50
            : paymentMethod == 'credit'
            ? PdfColors.orange50
            : PdfColors.blue50,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(
          color: paymentMethod == 'cash'
              ? PdfColors.green200
              : paymentMethod == 'credit'
              ? PdfColors.orange200
              : PdfColors.blue200,
          width: 0.5,
        ),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            paymentMethod.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: paymentMethod == 'cash'
                  ? PdfColors.green800
                  : paymentMethod == 'credit'
                  ? PdfColors.orange800
                  : PdfColors.blue800,
            ),
          ),
          pw.SizedBox(height: 4),
          // Always show cash and credit amounts
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Cash:', style: const pw.TextStyle(fontSize: 7)),
              pw.Text(
                '$currency ${cashAmount.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green700,
                ),
              ),
            ],
          ),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Credit:', style: const pw.TextStyle(fontSize: 7)),
              pw.Text(
                '$currency ${creditAmount.toStringAsFixed(0)}',
                style: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.orange700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Generates invoice PDF and returns the file path for sharing
  Future<String> generatePdfFile({
    required String invoiceId,
    required String customerName,
    String customerPhone = '',
    required List<Map<String, dynamic>> items,
    required double grandTotal,
    required String paymentMethod,
    required DateTime invoiceDate,
    String currency = 'PKR',
    double cashAmount = 0,
    double creditAmount = 0,
    double previousBalance = 0, // Positive = advance, Negative = due
    String remark = '',
    int totalThaan = 0,
    double totalMeter = 0,
  }) async {
    final shopName = await _getShopName();

    // 58mm thermal paper width (~165 points)
    const double paperWidth = 165;
    const pageFormat = PdfPageFormat(paperWidth, double.infinity, marginAll: 8);

    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // Shop Name with Orange styling
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(vertical: 6),
                decoration: const pw.BoxDecoration(color: PdfColors.deepOrange),
                child: pw.Text(
                  shopName,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.SizedBox(height: 6),

              // Invoice badge
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.deepOrange50,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  'INVOICE',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.deepOrange,
                  ),
                ),
              ),
              pw.SizedBox(height: 4),

              // Invoice number & date
              pw.Text(
                '#$invoiceId',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                _formatDate(invoiceDate),
                style: const pw.TextStyle(
                  fontSize: 7,
                  color: PdfColors.grey600,
                ),
              ),
              pw.SizedBox(height: 8),

              // Orange divider
              pw.Container(height: 1, color: PdfColors.deepOrange),
              pw.SizedBox(height: 6),

              // Customer section
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'BILL TO',
                      style: pw.TextStyle(
                        fontSize: 6,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.deepOrange,
                      ),
                    ),
                    pw.Text(
                      customerName,
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (customerPhone.isNotEmpty)
                      pw.Text(
                        customerPhone,
                        style: const pw.TextStyle(
                          fontSize: 7,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),

              // Items header
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 3,
                  horizontal: 4,
                ),
                decoration: const pw.BoxDecoration(
                  color: PdfColors.deepOrange100,
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'ITEMS',
                      style: pw.TextStyle(
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.deepOrange900,
                      ),
                    ),
                    pw.Text(
                      'TOTAL',
                      style: pw.TextStyle(
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.deepOrange900,
                      ),
                    ),
                  ],
                ),
              ),

              // Items list (grouped)
              ..._buildGroupedItems(items, currency),

              // Grand Thaan & Meter Summary
              if (totalThaan > 0 || totalMeter > 0)
                pw.Container(
                  width: double.infinity,
                  margin: const pw.EdgeInsets.only(top: 4),
                  padding: const pw.EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 6,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.blue50,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      pw.Text(
                        'Total: $totalThaan Thaan • ${totalMeter.toStringAsFixed(1)} Meter',
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue800,
                        ),
                      ),
                    ],
                  ),
                ),

              pw.SizedBox(height: 8),

              // Grand Total
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.deepOrange,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'GRAND TOTAL',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.Text(
                      '$currency ${grandTotal.toStringAsFixed(0)}',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 6),

              // Payment section
              _buildPaymentSection(
                paymentMethod,
                grandTotal,
                cashAmount,
                creditAmount,
                currency,
              ),

              // Previous Balance Section
              if (previousBalance != 0)
                pw.Container(
                  width: double.infinity,
                  margin: const pw.EdgeInsets.only(top: 6),
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: previousBalance > 0
                        ? PdfColors.green50
                        : PdfColors.red50,
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(
                      color: previousBalance > 0
                          ? PdfColors.green300
                          : PdfColors.red300,
                      width: 0.5,
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        previousBalance > 0
                            ? 'ADVANCE BALANCE'
                            : 'PREVIOUS DUE',
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: previousBalance > 0
                              ? PdfColors.green800
                              : PdfColors.red800,
                        ),
                      ),
                      pw.Text(
                        previousBalance > 0
                            ? '+$currency ${previousBalance.toStringAsFixed(0)}'
                            : '-$currency ${previousBalance.abs().toStringAsFixed(0)}',
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                          color: previousBalance > 0
                              ? PdfColors.green700
                              : PdfColors.red700,
                        ),
                      ),
                    ],
                  ),
                ),

              // Remark Section
              if (remark.isNotEmpty)
                pw.Container(
                  width: double.infinity,
                  margin: const pw.EdgeInsets.only(top: 6),
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'REMARK',
                        style: pw.TextStyle(
                          fontSize: 6,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        remark,
                        style: const pw.TextStyle(
                          fontSize: 7,
                          color: PdfColors.grey800,
                        ),
                      ),
                    ],
                  ),
                ),
              pw.SizedBox(height: 10),

              // Footer
              pw.Container(height: 0.5, color: PdfColors.grey300),
              pw.SizedBox(height: 6),
              pw.Text(
                'Thank you for your purchase!',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.deepOrange,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 15),
            ],
          );
        },
      ),
    );

    // Save to temp folder and return path
    final pdfBytes = await pdf.save();
    final tempDir = await Directory.systemTemp.createTemp('invoice_');
    final pdfFile = File('${tempDir.path}\\Invoice_$invoiceId.pdf');
    await pdfFile.writeAsBytes(pdfBytes);
    return pdfFile.path;
  }

  /// Prints sale bill in table format matching AL-BADAR FABRICS style
  /// Items format: [{srNo, description, rem, nug, mtrs, rate, amount}]
  Future<void> printSaleBill({
    required String vno,
    required String partyInv,
    required String partyName,
    String partyUid = '',
    required DateTime date,
    required List<Map<String, dynamic>> items,
    required double preBalance,
    required double billAmt,
    String? lastDateAmtRec,
    double lastAmtRec = 0,
    String whatsappNumber = '',
    String partyCity = '',
    String remark = '',
  }) async {
    try {
      final shopName = await _getShopName();
      final balanceAmt = preBalance + billAmt;

      // Calculate totals
      int totalNug = 0;
      double totalMtrs = 0;
      double totalAmount = 0;
      for (var item in items) {
        totalNug += (item['nug'] as num?)?.toInt() ?? 0;
        totalMtrs += (item['mtrs'] as num?)?.toDouble() ?? 0;
        totalAmount += (item['amount'] as num?)?.toDouble() ?? 0;
      }

      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(16),
          build: (pw.Context context) {
            return pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 1.5),
              ),
              child: pw.Column(
                children: [
                  // Header - Shop Name and Sale Bill
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 10),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                      ),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text(
                          shopName,
                          style: pw.TextStyle(
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(color: PdfColors.black),
                          child: pw.Text(
                            'Sale Bill',
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Vno and Date Row
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                      ),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Vno: $vno',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          'Date: ${_formatDateSlash(date)}',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Party Inv and Party Name Row
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                      ),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Party Inv: $partyInv',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Row(
                              children: [
                                if (partyCity.isNotEmpty) ...[
                                  pw.Text(
                                    partyCity,
                                    style: const pw.TextStyle(fontSize: 10),
                                  ),
                                  pw.SizedBox(width: 10),
                                ],
                                pw.Text(
                                  partyName,
                                  style: pw.TextStyle(
                                    fontSize: 11,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                  textDirection: pw.TextDirection.rtl,
                                ),
                              ],
                            ),
                            if (partyUid.isNotEmpty)
                              pw.Text(
                                'ID: $partyUid',
                                style: const pw.TextStyle(
                                  fontSize: 8,
                                  color: PdfColors.grey700,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Table Header
                  _buildBillTableHeader(),

                  // Table Body
                  ...items.map((item) => _buildBillTableRow(item)),

                  // Empty rows to fill space
                  ...List.generate(
                    (12 - items.length).clamp(0, 12),
                    (index) => _buildBillEmptyRow(),
                  ),

                  // Total Row
                  _buildBillTotalRow(
                    items.length,
                    totalNug,
                    totalMtrs,
                    totalAmount,
                  ),

                  // Bottom Section - Balances on left
                  pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (remark.trim().isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 6),
                            child: pw.Text(
                              'Remark: $remark',
                              style: const pw.TextStyle(fontSize: 10),
                            ),
                          ),
                        _buildBalanceRow(
                          'Pre. Balance',
                          balanceAmt,
                          signed: true,
                        ),
                        pw.SizedBox(height: 4),
                        _buildBalanceRow('Bill Amt', billAmt),
                        pw.SizedBox(height: 4),
                        pw.Container(
                          width: 150,
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(
                              color: PdfColors.black,
                              width: 1.5,
                            ),
                          ),
                          child: pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                'Balance Amt',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.Text(
                                _formatSignedNumber(preBalance),
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Footer with WhatsApp
                  if (whatsappNumber.isNotEmpty)
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.symmetric(vertical: 6),
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(
                          top: pw.BorderSide(color: PdfColors.black, width: 1),
                        ),
                      ),
                      child: pw.Center(
                        child: pw.Text(
                          'بل کی درستگی کے لیے واٹس آپ نمبر $whatsappNumber پر رابطہ کریں',
                          style: const pw.TextStyle(fontSize: 9),
                          textDirection: pw.TextDirection.rtl,
                        ),
                      ),
                    ),
                  // Watermark
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Center(
                      child: pw.Text(
                        'iansar.codes ',
                        style: pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey400,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Save and print
      final pdfBytes = await pdf.save();
      final tempDir = await Directory.systemTemp.createTemp('sale_bill_');
      final pdfFile = File('${tempDir.path}\\SaleBill_$vno.pdf');
      await pdfFile.writeAsBytes(pdfBytes);

      if (Platform.isWindows) {
        await Process.run('powershell', [
          '-Command',
          '''
          Add-Type -AssemblyName System.Windows.Forms
          Start-Process "${pdfFile.path}"
          Start-Sleep -Milliseconds 1500
          [System.Windows.Forms.SendKeys]::SendWait("^p")
          ''',
        ]);
      } else {
        await Printing.layoutPdf(
          onLayout: (PdfPageFormat format) async => pdfBytes,
          name: 'SaleBill_$vno',
          format: PdfPageFormat.a5,
        );
      }
    } catch (e) {
      print('Error printing sale bill: $e');
      rethrow;
    }
  }

  /// Generates sale bill PDF and returns file path
  Future<String> generateSaleBillPdf({
    required String vno,
    required String partyInv,
    required String partyName,
    String partyUid = '',
    required DateTime date,
    required List<Map<String, dynamic>> items,
    required double preBalance,
    required double billAmt,
    String? lastDateAmtRec,
    double lastAmtRec = 0,
    String whatsappNumber = '',
    String partyCity = '',
    String remark = '',
  }) async {
    final shopName = await _getShopName();
    final balanceAmt = preBalance + billAmt;

    // Calculate totals
    int totalNug = 0;
    double totalMtrs = 0;
    double totalAmount = 0;
    for (var item in items) {
      totalNug += (item['nug'] as num?)?.toInt() ?? 0;
      totalMtrs += (item['mtrs'] as num?)?.toDouble() ?? 0;
      totalAmount += (item['amount'] as num?)?.toDouble() ?? 0;
    }

    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(16),
        build: (pw.Context context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 1.5),
            ),
            child: pw.Column(
              children: [
                // Header
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 10),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                    ),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text(
                        shopName,
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(color: PdfColors.black),
                        child: pw.Text(
                          'Sale Bill',
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Vno and Date
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Vno: $vno',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Date: ${_formatDateSlash(date)}',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                // Party Inv and Party Name
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Party Inv: $partyInv',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Row(
                            children: [
                              if (partyCity.isNotEmpty) ...[
                                pw.Text(
                                  partyCity,
                                  style: const pw.TextStyle(fontSize: 10),
                                ),
                                pw.SizedBox(width: 10),
                              ],
                              pw.Text(
                                partyName,
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                                textDirection: pw.TextDirection.rtl,
                              ),
                            ],
                          ),
                          if (partyUid.isNotEmpty)
                            pw.Text(
                              'ID: $partyUid',
                              style: const pw.TextStyle(
                                fontSize: 8,
                                color: PdfColors.grey700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Table
                _buildBillTableHeader(),
                ...items.map((item) => _buildBillTableRow(item)),
                ...List.generate(
                  (12 - items.length).clamp(0, 12),
                  (index) => _buildBillEmptyRow(),
                ),
                _buildBillTotalRow(
                  items.length,
                  totalNug,
                  totalMtrs,
                  totalAmount,
                ),

                // Bottom Section
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (remark.trim().isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 6),
                          child: pw.Text(
                            'Remark: $remark',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                        ),
                      _buildBalanceRow(
                        'Pre. Balance',
                        balanceAmt,
                        signed: true,
                      ),
                      pw.SizedBox(height: 4),
                      _buildBalanceRow('Bill Amt', billAmt),
                      pw.SizedBox(height: 4),
                      pw.Container(
                        width: 150,
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(
                            color: PdfColors.black,
                            width: 1.5,
                          ),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              'Balance Amt',
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Text(
                              _formatSignedNumber(preBalance),
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Footer
                if (whatsappNumber.isNotEmpty)
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 6),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        top: pw.BorderSide(color: PdfColors.black, width: 1),
                      ),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        'بل کی درستگی کے لیے واٹس آپ نمبر $whatsappNumber پر رابطہ کریں',
                        style: const pw.TextStyle(fontSize: 9),
                        textDirection: pw.TextDirection.rtl,
                      ),
                    ),
                  ),
                // Watermark
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: pw.Center(
                    child: pw.Text(
                      'iansar.codes',
                      style: pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey400,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    final pdfBytes = await pdf.save();
    final tempDir = await Directory.systemTemp.createTemp('sale_bill_');
    final pdfFile = File('${tempDir.path}\\SaleBill_$vno.pdf');
    await pdfFile.writeAsBytes(pdfBytes);
    return pdfFile.path;
  }

  String _formatDateSlash(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatNumber(double num) {
    // Format with commas for thousands
    String str = num.abs().toStringAsFixed(0);
    String result = '';
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      count++;
      result = str[i] + result;
      if (count == 3 && i > 0) {
        result = ',$result';
        count = 0;
      }
    }
    return result;
  }

  /// Format number with +/- sign for balance display
  /// Positive = customer owes us (due), Negative = we owe customer (advance paid)
  String _formatSignedNumber(double num) {
    String formatted = _formatNumber(num);
    if (num > 0) {
      return '+$formatted';
    } else if (num < 0) {
      return '-$formatted';
    }
    return formatted;
  }

  pw.Widget _buildBillTableHeader() {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.black, width: 1),
        ),
      ),
      child: pw.Row(
        children: [
          _billHeaderCell('Sr.No', 1),
          _billHeaderCell('Description', 4),
          _billHeaderCell('Tan', 2),
          _billHeaderCell('Mtr', 1),
          _billHeaderCell('T.Mtr', 2),
          _billHeaderCell('Rate', 2),
          _billHeaderCell('Amount', 2),
        ],
      ),
    );
  }

  pw.Widget _billHeaderCell(String text, int flex) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            right: pw.BorderSide(color: PdfColors.black, width: 0.5),
          ),
        ),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          textAlign: pw.TextAlign.center,
        ),
      ),
    );
  }

  pw.Widget _buildBillTableRow(Map<String, dynamic> item) {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
        ),
      ),
      child: pw.Row(
        children: [
          _billDataCell('${item['srNo'] ?? ''}', 1),
          _billDataCell('${item['description'] ?? ''}', 4, isUrdu: true),
          _billDataCell('${item['rem'] ?? ''}', 2),
          _billDataCell('${item['nug'] ?? ''}', 1),
          _billDataCell(
            item['mtrs'] != null
                ? (item['mtrs'] as num).toStringAsFixed(2)
                : '',
            2,
          ),
          _billDataCell(
            item['rate'] != null
                ? (item['rate'] as num).toStringAsFixed(2)
                : '',
            2,
          ),
          _billDataCell(
            item['amount'] != null
                ? _formatNumber((item['amount'] as num).toDouble())
                : '',
            2,
          ),
        ],
      ),
    );
  }

  pw.Widget _buildBillEmptyRow() {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
        ),
      ),
      child: pw.Row(
        children: [
          _billDataCell('', 1),
          _billDataCell('', 4),
          _billDataCell('', 2),
          _billDataCell('', 1),
          _billDataCell('', 2),
          _billDataCell('', 2),
          _billDataCell('', 2),
        ],
      ),
    );
  }

  pw.Widget _billDataCell(String text, int flex, {bool isUrdu = false}) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            right: pw.BorderSide(color: PdfColors.black, width: 0.5),
          ),
        ),
        child: pw.Text(
          text,
          style: const pw.TextStyle(fontSize: 10),
          textAlign: pw.TextAlign.center,
          textDirection: isUrdu ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        ),
      ),
    );
  }

  pw.Widget _buildBillTotalRow(
    int totalItems,
    int totalNug,
    double totalMtrs,
    double totalAmount,
  ) {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.black, width: 1),
          bottom: pw.BorderSide(color: PdfColors.black, width: 1),
        ),
      ),
      child: pw.Row(
        children: [
          _billTotalCell('$totalItems', 1),
          _billTotalCell('', 4),
          _billTotalCell('Total', 2),
          _billTotalCell('$totalNug', 1),
          _billTotalCell(totalMtrs.toStringAsFixed(2), 2),
          _billTotalCell('', 2),
          _billTotalCell(_formatNumber(totalAmount), 2),
        ],
      ),
    );
  }

  pw.Widget _billTotalCell(String text, int flex) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            right: pw.BorderSide(color: PdfColors.black, width: 0.5),
          ),
        ),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          textAlign: pw.TextAlign.center,
        ),
      ),
    );
  }

  pw.Widget _buildBalanceRow(
    String label,
    double amount, {
    bool signed = false,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            signed ? _formatSignedNumber(amount) : _formatNumber(amount),
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }

  String _formatDateShort(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
  }

  pw.Widget _pdfTableHeaderCell(String text, {required int flex}) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        decoration: const pw.BoxDecoration(
          border: pw.Border(right: pw.BorderSide(color: PdfColors.grey400)),
        ),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          textAlign: pw.TextAlign.center,
        ),
      ),
    );
  }

  pw.Widget _buildPdfTableRow(Map<String, dynamic> item, String currency) {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300)),
      ),
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      child: pw.Row(
        children: [
          _pdfDataCell('${item['srNo'] ?? ''}', flex: 1),
          _pdfDataCell('${item['description'] ?? ''}', flex: 3, isUrdu: true),
          _pdfDataCell('${item['rem'] ?? ''}', flex: 1, isUrdu: true),
          _pdfDataCell('${item['nug'] ?? ''}', flex: 1),
          _pdfDataCell(
            item['mtrs'] != null
                ? (item['mtrs'] as num).toStringAsFixed(2)
                : '',
            flex: 1,
          ),
          _pdfDataCell(
            item['rate'] != null
                ? (item['rate'] as num).toStringAsFixed(0)
                : '',
            flex: 1,
          ),
          _pdfDataCell(
            item['amount'] != null
                ? (item['amount'] as num).toStringAsFixed(0)
                : '',
            flex: 2,
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfEmptyRow() {
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300)),
      ),
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      child: pw.Row(
        children: [
          _pdfDataCell('', flex: 1),
          _pdfDataCell('', flex: 3),
          _pdfDataCell('', flex: 1),
          _pdfDataCell('', flex: 1),
          _pdfDataCell('', flex: 1),
          _pdfDataCell('', flex: 1),
          _pdfDataCell('', flex: 2),
        ],
      ),
    );
  }

  pw.Widget _pdfDataCell(
    String text, {
    required int flex,
    bool isUrdu = false,
  }) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        decoration: const pw.BoxDecoration(
          border: pw.Border(right: pw.BorderSide(color: PdfColors.grey400)),
        ),
        child: pw.Text(
          text,
          style: const pw.TextStyle(fontSize: 10),
          textAlign: pw.TextAlign.center,
          textDirection: isUrdu ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        ),
      ),
    );
  }

  pw.Widget _pdfTotalRow(String label, double amount, String currency) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black),
          ),
          child: pw.Text(
            '$currency ${amount.toStringAsFixed(0)}',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
        ),
      ],
    );
  }

  pw.Widget _pdfBalanceRow(
    double balanceAmt,
    String balanceLabel,
    bool isCredit,
    String currency,
  ) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Row(
          children: [
            pw.Text(
              'Balance Amt',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(width: 8),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 2,
              ),
              decoration: pw.BoxDecoration(
                color: isCredit ? PdfColors.green100 : PdfColors.blue100,
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(
                  color: isCredit ? PdfColors.green : PdfColors.blue,
                ),
              ),
              child: pw.Text(
                balanceLabel,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: isCredit ? PdfColors.green800 : PdfColors.blue800,
                ),
              ),
            ),
          ],
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 2),
            color: PdfColors.grey100,
          ),
          child: pw.Text(
            '$currency ${balanceAmt.abs().toStringAsFixed(0)}',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
