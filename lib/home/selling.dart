import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

class Selling extends StatefulWidget {
  const Selling({super.key});

  @override
  State<Selling> createState() => _SellingState();
}

class _SellingState extends State<Selling> {
  final ScreenshotController _screenshotController = ScreenshotController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  List<Map<String, dynamic>> billItems = [];
  final String currency = "PKR";

  double get totalAmount =>
      billItems.fold(0, (sum, item) => sum + item['totalPrice']);

  // --- 1. PDF GENERATION & NATIVE PRINT MENU ---
  Future<void> _generateAndPrintPdf() async {
    if (billItems.isEmpty) return;

    final pdf = pw.Document();
    final dateStr = DateFormat('dd-MMM-yyyy').format(DateTime.now());

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    "IANSAR CLOTH HOUSE",
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.indigo900,
                    ),
                  ),
                  pw.Text("Date: $dateStr"),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                "Customer: ${_nameController.text.isEmpty ? 'Walk-in Customer' : _nameController.text}",
              ),
              pw.Text("Phone: ${_phoneController.text}"),
              pw.SizedBox(height: 20),
              pw.TableHelper.fromTextArray(
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.indigo50,
                ),
                headers: ['Item', 'Than', 'Total Meters', 'Amount'],
                data: billItems
                    .map(
                      (item) => [
                        item['name'],
                        item['thanCount'].toString(),
                        "${item['totalMeters']}m",
                        "$currency ${item['totalPrice'].toStringAsFixed(2)}",
                      ],
                    )
                    .toList(),
              ),
              pw.SizedBox(height: 20),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  "Grand Total: $currency ${totalAmount.toStringAsFixed(2)}",
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      name: 'Invoice_${_nameController.text}',
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  // --- 2. IMAGE CAPTURE & SHARE ---
  Future<void> _sendBillAsImage() async {
    if (billItems.isEmpty) return;

    final Uint8List? image = await _screenshotController.captureFromWidget(
      _buildInvoiceDesign(),
      delay: const Duration(milliseconds: 10),
    );

    if (image != null) {
      final directory = await getTemporaryDirectory();
      final path =
          '${directory.path}/bill_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = await File(path).create();
      await file.writeAsBytes(image);

      await Share.shareXFiles([
        XFile(path),
      ], text: 'Bill for ${_nameController.text}');
    }
  }

  // --- 3. INVOICE DESIGN FOR IMAGE ---
  Widget _buildInvoiceDesign() {
    return Container(
      width: 400,
      padding: const EdgeInsets.all(30),
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              "IANSAR CLOTH HOUSE",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.indigo[900],
              ),
            ),
          ),
          const Divider(thickness: 2),
          Text("Customer: ${_nameController.text}"),
          Text("Date: ${DateFormat('dd-MM-yyyy').format(DateTime.now())}"),
          const SizedBox(height: 20),
          Table(
            border: TableBorder.all(color: Colors.grey[300]!),
            children: [
              const TableRow(
                children: [
                  Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      "Item",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      "Than",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      "Total",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              ...billItems.map(
                (item) => TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(item['name']),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text("${item['thanCount']}"),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text("$currency${item['totalPrice']}"),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              "Total: $currency${totalAmount.toStringAsFixed(2)}",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // --- 4. ADD ITEM DIALOG ---
  void _showAddItemDialog() {
    final nameCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    final pieceCtrl = TextEditingController();
    List<double> pieces = [];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Item to Invoice'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Item Name'),
                ),
                TextField(
                  controller: rateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Rate per Meter',
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: pieceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Add Piece (m)',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: Colors.indigo),
                      onPressed: () {
                        if (pieceCtrl.text.isNotEmpty) {
                          setDialogState(() {
                            pieces.add(double.parse(pieceCtrl.text));
                            pieceCtrl.clear();
                          });
                        }
                      },
                    ),
                  ],
                ),
                Wrap(
                  spacing: 5,
                  children: pieces
                      .map(
                        (p) => Chip(
                          label: Text("${p}m"),
                          onDeleted: () =>
                              setDialogState(() => pieces.remove(p)),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.isNotEmpty && pieces.isNotEmpty) {
                  double totalM = pieces.reduce((a, b) => a + b);
                  setState(() {
                    billItems.add({
                      'name': nameCtrl.text,
                      'thanCount': pieces.length,
                      'totalMeters': totalM,
                      'rate': double.parse(rateCtrl.text),
                      'totalPrice': totalM * double.parse(rateCtrl.text),
                    });
                  });
                  Navigator.pop(context);
                }
              },
              child: const Text('Add to Bill'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Selling Dashboard'),
        backgroundColor: Colors.indigo[900],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => setState(() => billItems.clear()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Customer Form Section
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.indigo[900],
            child: Column(
              children: [
                TextField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: "Customer Name",
                    hintStyle: const TextStyle(color: Colors.white60),
                    prefixIcon: const Icon(Icons.person, color: Colors.white70),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: "WhatsApp Number",
                    hintStyle: const TextStyle(color: Colors.white60),
                    prefixIcon: const Icon(Icons.phone, color: Colors.white70),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // List Section
          Expanded(
            child: billItems.isEmpty
                ? const Center(
                    child: Text(
                      "No items added yet",
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: billItems.length,
                    itemBuilder: (context, index) {
                      final item = billItems[index];
                      return Card(
                        child: ListTile(
                          title: Text(
                            item['name'],
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            "${item['thanCount']} Than | ${item['totalMeters']} meters total",
                          ),
                          trailing: Text("$currency${item['totalPrice']}"),
                        ),
                      );
                    },
                  ),
          ),

          // Total & Actions Section
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Grand Total",
                      style: TextStyle(fontSize: 18, color: Colors.grey),
                    ),
                    Text(
                      "$currency ${totalAmount.toStringAsFixed(2)}",
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _sendBillAsImage,
                        icon: const Icon(Icons.image),
                        label: const Text("Share Image"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _generateAndPrintPdf,
                        icon: const Icon(Icons.print),
                        label: const Text("Print Bill"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo[900],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddItemDialog,
        backgroundColor: Colors.indigo[900],
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
