import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';

class InvoicePrinter {
  static final InvoicePrinter getInstance = InvoicePrinter._();
  InvoicePrinter._();

  /// Reads shop name from name.txt file in documents directory
  /// Returns 'My Shop' if file not found or error occurs
  Future<String> _getShopName() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/name.txt');

      if (await file.exists()) {
        String contents = await file.readAsString();
        return contents.trim().isNotEmpty ? contents.trim() : 'My Shop';
      } else {
        return 'My Shop';
      }
    } catch (e) {
      print('Error reading shop name: $e');
      return 'My Shop';
    }
  }

  /// Generates and prints invoice PDF
  /// [invoiceId] - Invoice number
  /// [customerName] - Customer name
  /// [customerPhone] - Customer phone number (optional)
  /// [items] - List of items with itemName, itemDescription, thaan, meter, rate, total
  /// [grandTotal] - Total amount
  /// [paymentMethod] - cash/credit/split
  /// [invoiceDate] - Date of invoice
  Future<void> printInvoice({
    required String invoiceId,
    required String customerName,
    String customerPhone = '',
    required List<Map<String, dynamic>> items,
    required double grandTotal,
    required String paymentMethod,
    required DateTime invoiceDate,
    String currency = 'PKR',
  }) async {
    try {
      final shopName = await _getShopName();

      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                _buildHeader(shopName, invoiceId, invoiceDate),
                pw.SizedBox(height: 20),

                // Customer Info
                _buildCustomerInfo(customerName, customerPhone, paymentMethod),
                pw.SizedBox(height: 20),

                // Divider
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 10),

                // Items Table
                _buildItemsTable(items, currency),
                pw.SizedBox(height: 20),

                // Divider
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 10),

                // Totals
                _buildTotals(items, grandTotal, currency),
                pw.SizedBox(height: 30),

                // Footer
                _buildFooter(),
              ],
            );
          },
        ),
      );

      // Trigger native print dialog
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'Invoice_$invoiceId',
      );
    } catch (e) {
      print('Error printing invoice: $e');
      rethrow;
    }
  }

  /// Prints invoice for thermal printer (58mm or 80mm)
  Future<void> printThermalInvoice({
    required String invoiceId,
    required String customerName,
    String customerPhone = '',
    required List<Map<String, dynamic>> items,
    required double grandTotal,
    required String paymentMethod,
    required DateTime invoiceDate,
    String currency = 'PKR',
    bool is80mm = false,
  }) async {
    try {
      final shopName = await _getShopName();

      // Thermal paper width: 58mm (~165 points) or 80mm (~226 points)
      final double paperWidth = is80mm ? 226 : 165;
      final pageFormat = PdfPageFormat(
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
                // Shop Name
                pw.Text(
                  shopName,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 4),

                // Invoice number & date
                pw.Text(
                  'Invoice: $invoiceId',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  _formatDate(invoiceDate),
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.SizedBox(height: 8),

                // Dashed line
                pw.Container(
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
                  ),
                ),
                pw.SizedBox(height: 4),

                // Customer
                pw.Text(
                  'Customer: $customerName',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                if (customerPhone.isNotEmpty)
                  pw.Text(
                    'Phone: $customerPhone',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                pw.SizedBox(height: 8),

                // Items
                ...items.map((item) {
                  String itemName = item['itemName'] ?? '';
                  String itemDesc = item['itemDescription'] ?? '';
                  String displayName = itemDesc.isNotEmpty
                      ? '$itemName ($itemDesc)'
                      : itemName;
                  int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
                  double meter = (item['meter'] as num?)?.toDouble() ?? 0;
                  double rate = (item['rate'] as num?)?.toDouble() ?? 0;
                  double total = (item['total'] as num?)?.toDouble() ?? 0;

                  return pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        displayName,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '$thaan x ${meter.toStringAsFixed(1)}m x $rate',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                          pw.Text(
                            '$currency ${total.toStringAsFixed(0)}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 4),
                    ],
                  );
                }).toList(),

                pw.SizedBox(height: 4),
                pw.Container(
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
                  ),
                ),
                pw.SizedBox(height: 8),

                // Grand Total
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'GRAND TOTAL',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      '$currency ${grandTotal.toStringAsFixed(0)}',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),

                // Payment method
                pw.Text(
                  'Payment: ${paymentMethod.toUpperCase()}',
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.SizedBox(height: 12),

                // Thank you
                pw.Text(
                  'Thank you for your purchase!',
                  style: const pw.TextStyle(fontSize: 8),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 20),
              ],
            );
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: 'Invoice_$invoiceId',
      );
    } catch (e) {
      print('Error printing thermal invoice: $e');
      rethrow;
    }
  }

  // Build header section
  pw.Widget _buildHeader(String shopName, String invoiceId, DateTime date) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              shopName,
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.deepOrange,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Tax Invoice',
              style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
            ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: pw.BoxDecoration(
                color: PdfColors.deepOrange50,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                'INVOICE',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.deepOrange,
                ),
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              '#$invoiceId',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              _formatDate(date),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
            ),
          ],
        ),
      ],
    );
  }

  // Build customer info section
  pw.Widget _buildCustomerInfo(
    String name,
    String phone,
    String paymentMethod,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'BILL TO',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey600,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                name,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (phone.isNotEmpty)
                pw.Text(
                  phone,
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: pw.BoxDecoration(
              color: paymentMethod == 'cash'
                  ? PdfColors.green100
                  : paymentMethod == 'credit'
                  ? PdfColors.orange100
                  : PdfColors.blue100,
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Text(
              paymentMethod.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: paymentMethod == 'cash'
                    ? PdfColors.green800
                    : paymentMethod == 'credit'
                    ? PdfColors.orange800
                    : PdfColors.blue800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Build items table
  pw.Widget _buildItemsTable(
    List<Map<String, dynamic>> items,
    String currency,
  ) {
    return pw.Table(
      border: null,
      columnWidths: {
        0: const pw.FlexColumnWidth(3),
        1: const pw.FlexColumnWidth(1),
        2: const pw.FlexColumnWidth(1),
        3: const pw.FlexColumnWidth(1.2),
        4: const pw.FlexColumnWidth(1.5),
      },
      children: [
        // Header row
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
            ),
          ),
          children: [
            _tableHeader('Item'),
            _tableHeader('Thaan'),
            _tableHeader('Meter'),
            _tableHeader('Rate'),
            _tableHeader('Total', align: pw.TextAlign.right),
          ],
        ),
        // Data rows
        ...items.map((item) {
          String itemName = item['itemName'] ?? '';
          String itemDesc = item['itemDescription'] ?? '';
          String displayName = itemDesc.isNotEmpty
              ? '$itemName ($itemDesc)'
              : itemName;
          int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
          double meter = (item['meter'] as num?)?.toDouble() ?? 0;
          double rate = (item['rate'] as num?)?.toDouble() ?? 0;
          double total = (item['total'] as num?)?.toDouble() ?? 0;

          return pw.TableRow(
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5),
              ),
            ),
            children: [
              _tableCell(displayName),
              _tableCell('$thaan'),
              _tableCell('${meter.toStringAsFixed(1)}m'),
              _tableCell('$currency ${rate.toStringAsFixed(0)}'),
              _tableCell(
                '$currency ${total.toStringAsFixed(0)}',
                align: pw.TextAlign.right,
                bold: true,
              ),
            ],
          );
        }).toList(),
      ],
    );
  }

  pw.Widget _tableHeader(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.grey700,
        ),
        textAlign: align,
      ),
    );
  }

  pw.Widget _tableCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 10),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textAlign: align,
      ),
    );
  }

  // Build totals section
  pw.Widget _buildTotals(
    List<Map<String, dynamic>> items,
    double grandTotal,
    String currency,
  ) {
    int totalThaan = items.fold(
      0,
      (sum, item) => sum + ((item['thaan'] as num?)?.toInt() ?? 0),
    );
    double totalMeters = items.fold(0, (sum, item) {
      int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
      double meter = (item['meter'] as num?)?.toDouble() ?? 0;
      return sum + (thaan * meter);
    });

    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.Container(
              width: 200,
              child: pw.Column(
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Total Items:',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey600,
                        ),
                      ),
                      pw.Text(
                        '${items.length}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Total Thaan:',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey600,
                        ),
                      ),
                      pw.Text(
                        '$totalThaan',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Total Meters:',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey600,
                        ),
                      ),
                      pw.Text(
                        '${totalMeters.toStringAsFixed(1)}m',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  pw.Divider(thickness: 1),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'GRAND TOTAL',
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        '$currency ${grandTotal.toStringAsFixed(0)}',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.deepOrange,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Build footer
  pw.Widget _buildFooter() {
    return pw.Center(
      child: pw.Column(
        children: [
          pw.Divider(thickness: 0.5, color: PdfColors.grey300),
          pw.SizedBox(height: 10),
          pw.Text(
            'Thank you for your business!',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey600,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'This is a computer generated invoice.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
