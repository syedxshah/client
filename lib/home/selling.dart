import 'package:client/backend/backvender.dart';
import 'package:client/backend/bcash.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/backend/bcustomer.dart';
import 'package:client/backend/bcustomer_balance.dart';
import 'package:client/backend/bdamage.dart';
import 'package:client/backend/binvoice_printer.dart';
import 'package:client/backend/bsales.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class Selling extends StatefulWidget {
  const Selling({super.key});

  @override
  State<Selling> createState() => _SellingState();
}

class _SellingState extends State<Selling> {
  final TextEditingController _searchController = TextEditingController();
  final String currency = "PKR";
  bool isLoading = false;

  CashDB cashDB = CashDB.getInstance;
  CreditDB creditDB = CreditDB.getInstance;
  Customer customerDB = Customer.getInstance;
  CustomerBalanceDB customerBalanceDB = CustomerBalanceDB.getInstance;
  DamageDB damageDB = DamageDB.getInstance;
  PurchasingVendorList vendorListDB = PurchasingVendorList.getInstance();
  SalesDB salesDB = SalesDB.getInstance;
  Vender venderDB = Vender.getInstance;

  List<Map<String, dynamic>> salesList = [];
  List<Map<String, dynamic>> filteredSales = [];
  List<Map<String, dynamic>> availableItems = []; // Finished goods (Thaan)
  List<Map<String, dynamic>> availableCutPieces = []; // Cut pieces
  List<Map<String, dynamic>> groupedInvoices = [];

  double todaySales = 0;
  double weekSales = 0;
  int pendingOrders = 0;

  @override
  void initState() {
    super.initState();
    _loadSalesData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Copy invoice path to clipboard and open WhatsApp Web
  /// User just presses Ctrl+V in WhatsApp to paste the file path
  Future<void> _sendToWhatsApp(
    BuildContext context,
    String filePath,
    String phone,
  ) async {
    // Copy file path to clipboard
    await Clipboard.setData(ClipboardData(text: filePath));

    // Clean phone number - remove spaces, dashes, parentheses
    phone = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');

    // Format phone for WhatsApp (needs international format without +)
    if (phone.isNotEmpty) {
      // Remove + if present
      phone = phone.replaceAll('+', '');

      // If starts with 0, remove it and add Pakistan country code
      if (phone.startsWith('0')) {
        phone = '92${phone.substring(1)}';
      }
      // If doesn't start with country code, add Pakistan code
      else if (!phone.startsWith('92') && phone.length == 10) {
        phone = '92$phone';
      }
    }

    // Open WhatsApp Web with phone number
    String whatsappUrl = 'https://web.whatsapp.com/send';
    if (phone.isNotEmpty) {
      whatsappUrl += '?phone=$phone';
    }

    final uri = Uri.parse(whatsappUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }

    // Show snackbar with instructions
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '📋 Path copied! Click Attach → Document → Press Ctrl+V → Enter',
          ),
          backgroundColor: Color(0xFF25D366),
          duration: Duration(seconds: 5),
        ),
      );
    }
  }

  Future<void> _loadSalesData() async {
    setState(() => isLoading = true);

    // Load available finished goods (Thaan)
    List<Map<String, dynamic>> items = await vendorListDB.getAllFinishedGoods();

    // Load available cut pieces
    List<Map<String, dynamic>> cutPieces = await vendorListDB
        .getAvailableCutPieces();

    // Load existing sales from database
    List<Map<String, dynamic>> sales = await salesDB.getAllSales();
    double todayTotal = await salesDB.getTodaySales();

    setState(() {
      // Create mutable copies of the items (Thaan)
      availableItems = items
          .where((item) {
            double meter = (item['totalMeter'] as num?)?.toDouble() ?? 0;
            return meter > 0;
          })
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      // Create mutable copies of cut pieces
      availableCutPieces = cutPieces
          .where((item) {
            double available =
                (item['availableMeter'] as num?)?.toDouble() ?? 0;
            return available > 0;
          })
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      salesList = sales
          .map(
            (s) => {
              'saleId': s['saleId'],
              'invoiceId': s['invoiceId'],
              'customerName': s['customerName'],
              'phone': s['phone'] ?? '',
              'itemName': s['itemName'],
              'itemDescription': s['itemDescription'] ?? '',
              'thaan': s['thaan'],
              'meter': s['meter'],
              'rate': s['rate'],
              'total': s['total'],
              'paymentMethod': s['paymentMethod'],
              'cashAmount': s['cashAmount'] ?? 0,
              'creditAmount': s['creditAmount'] ?? 0,
              'date': DateTime.parse(s['date']),
            },
          )
          .toList();
      filteredSales = List.from(salesList);
      _updateGroupedInvoices();
      todaySales = todayTotal;
      isLoading = false;
    });
  }

  void _updateGroupedInvoices() {
    // Group sales by invoiceId
    Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var sale in filteredSales) {
      String invoiceId = sale['invoiceId'] ?? 'Unknown';
      if (!grouped.containsKey(invoiceId)) {
        grouped[invoiceId] = [];
      }
      grouped[invoiceId]!.add(sale);
    }

    // Create summary for each invoice
    groupedInvoices = grouped.entries.map((entry) {
      List<Map<String, dynamic>> items = entry.value;
      double total = items.fold(
        0,
        (sum, item) => sum + ((item['total'] as num?)?.toDouble() ?? 0),
      );
      int totalThaan = items.fold(
        0,
        (sum, item) => sum + ((item['thaan'] as num?)?.toInt() ?? 0),
      );

      // Get first item for display info
      var firstItem = items.first;

      return {
        'invoiceId': entry.key,
        'customerName': firstItem['customerName'],
        'phone': firstItem['phone'],
        'paymentMethod': firstItem['paymentMethod'],
        'cashAmount': firstItem['cashAmount'] ?? 0,
        'creditAmount': firstItem['creditAmount'] ?? 0,
        'date': firstItem['date'],
        'itemCount': items.length,
        'totalThaan': totalThaan,
        'total': total,
        'items': items,
        'itemNames': items.map((i) => i['itemName']).toSet().join(', '),
      };
    }).toList();

    // Sort by date (newest first)
    groupedInvoices.sort((a, b) {
      DateTime dateA = a['date'] is DateTime
          ? a['date']
          : DateTime.parse(a['date'].toString());
      DateTime dateB = b['date'] is DateTime
          ? b['date']
          : DateTime.parse(b['date'].toString());
      return dateB.compareTo(dateA);
    });
  }

  void _filterSales(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredSales = List.from(salesList);
      } else {
        filteredSales = salesList
            .where(
              (s) =>
                  (s['customerName'] ?? '').toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  (s['itemName'] ?? '').toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  (s['invoiceId'] ?? '').toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList();
      }
      _updateGroupedInvoices();
    });
  }

  // --- PAYMENT METHOD DIALOG ---
  void _showPaymentMethodDialog({
    required String invoiceId,
    required String customerName,
    required String customerId,
    required String phone,
    required double totalAmount,
    required List<Map<String, dynamic>> items,
  }) async {
    String paymentMethod = 'cash'; // 'cash', 'credit', 'split'
    final cashAmountCtrl = TextEditingController();
    double cashAmount = totalAmount;
    double creditAmount = 0;
    double advanceAmount = 0; // Extra payment to save as customer balance
    bool autoRecordAdvance = true; // Auto-record excess as advance

    // Get customer balance
    double customerBalance = 0.0;
    if (customerId.isNotEmpty) {
      customerBalance = await customerBalanceDB.getCustomerBalance(customerId);
    }

    // Adjust effective total based on balance
    // If customer has positive balance (advance), reduce the bill
    // If customer has negative balance (owes), show it
    double effectiveTotal = totalAmount;
    double balanceApplied = 0.0;

    if (customerBalance > 0) {
      // Customer has advance payment
      if (customerBalance >= totalAmount) {
        balanceApplied = totalAmount;
        effectiveTotal = 0;
      } else {
        balanceApplied = customerBalance;
        effectiveTotal = totalAmount - customerBalance;
      }
      cashAmount = effectiveTotal;
    } else {
      cashAmount = totalAmount;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.payment, color: Colors.green),
                ),
                const SizedBox(width: 12),
                const Text('Payment Method'),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Total Amount Display
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.deepOrange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(fontSize: 16),
                          ),
                          Text(
                            '$currency ${totalAmount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Customer Balance Display
                    if (customerId.isNotEmpty && customerBalance != 0) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: customerBalance > 0
                              ? Colors.green.withOpacity(0.1)
                              : Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: customerBalance > 0
                                ? Colors.green
                                : Colors.red,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      customerBalance > 0
                                          ? Icons.account_balance_wallet
                                          : Icons.warning_amber_rounded,
                                      size: 18,
                                      color: customerBalance > 0
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      customerBalance > 0
                                          ? 'Customer Advance'
                                          : 'Customer Owes',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: customerBalance > 0
                                            ? Colors.green[700]
                                            : Colors.red[700],
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  customerBalance > 0
                                      ? '+$currency ${customerBalance.toStringAsFixed(0)}'
                                      : '-$currency ${customerBalance.abs().toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: customerBalance > 0
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                ),
                              ],
                            ),
                            if (balanceApplied > 0) ...[
                              const SizedBox(height: 8),
                              const Divider(height: 1),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Amount to Pay',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '$currency ${effectiveTotal.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                      color: Colors.deepOrange,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),

                    const Text(
                      'SELECT PAYMENT TYPE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Payment Options
                    _buildPaymentOption(
                      icon: Icons.payments,
                      label: 'Full Cash',
                      subtitle: 'Pay full amount in cash',
                      color: Colors.green,
                      isSelected: paymentMethod == 'cash',
                      onTap: () => setDialogState(() {
                        paymentMethod = 'cash';
                        cashAmount = totalAmount;
                        creditAmount = 0;
                      }),
                    ),
                    const SizedBox(height: 8),
                    _buildPaymentOption(
                      icon: Icons.credit_card,
                      label: 'Full Credit',
                      subtitle: 'Add to credit (udhaar)',
                      color: Colors.teal,
                      isSelected: paymentMethod == 'credit',
                      onTap: () => setDialogState(() {
                        paymentMethod = 'credit';
                        cashAmount = 0;
                        creditAmount = totalAmount;
                      }),
                    ),
                    const SizedBox(height: 8),
                    _buildPaymentOption(
                      icon: Icons.call_split,
                      label: 'Split Payment',
                      subtitle: 'Partial cash + credit',
                      color: Colors.orange,
                      isSelected: paymentMethod == 'split',
                      onTap: () => setDialogState(() {
                        paymentMethod = 'split';
                        cashAmount = totalAmount * 0.5;
                        creditAmount = totalAmount * 0.5;
                        cashAmountCtrl.text = cashAmount.toStringAsFixed(0);
                      }),
                    ),

                    // Split Amount Input
                    if (paymentMethod == 'split') ...[
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text(
                        'SPLIT DETAILS',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: cashAmountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Cash Amount ($currency)',
                          prefixIcon: const Icon(Icons.payments, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                        onChanged: (val) {
                          double cash = double.tryParse(val) ?? 0;
                          if (cash < 0) cash = 0;
                          setDialogState(() {
                            cashAmount = cash;
                            // Formula: creditAmount = totalAmount - cash - preBalance (balanceApplied)
                            double sendingAmount =
                                totalAmount - cash - balanceApplied;
                            if (sendingAmount > 0) {
                              // Customer still owes - create credit
                              creditAmount = sendingAmount;
                              advanceAmount = 0;
                            } else {
                              // Balance + cash covers total, no credit needed
                              creditAmount = 0;
                              // Excess becomes advance
                              advanceAmount =
                                  -sendingAmount; // Convert negative to positive
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.green[50],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'Cash',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  Text(
                                    '$currency ${cashAmount.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: advanceAmount > 0
                                    ? Colors.blue[50]
                                    : Colors.teal[50],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    advanceAmount > 0 ? 'Advance' : 'Credit',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  Text(
                                    advanceAmount > 0
                                        ? '+$currency ${advanceAmount.toStringAsFixed(0)}'
                                        : '$currency ${creditAmount.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: advanceAmount > 0
                                          ? Colors.blue
                                          : Colors.teal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      // Show auto-record option when advance amount exists
                      if (advanceAmount > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: autoRecordAdvance
                                ? Colors.green[50]
                                : Colors.orange[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: autoRecordAdvance
                                  ? Colors.green[300]!
                                  : Colors.orange[300]!,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    autoRecordAdvance
                                        ? Icons.check_circle
                                        : Icons.info_outline,
                                    size: 18,
                                    color: autoRecordAdvance
                                        ? Colors.green[700]
                                        : Colors.orange[700],
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Extra: $currency${advanceAmount.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: autoRecordAdvance
                                          ? Colors.green[700]
                                          : Colors.orange[700],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  SizedBox(
                                    height: 24,
                                    width: 24,
                                    child: Checkbox(
                                      value: autoRecordAdvance,
                                      onChanged: (val) {
                                        setDialogState(() {
                                          autoRecordAdvance = val ?? true;
                                        });
                                      },
                                      activeColor: Colors.green,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Auto-record as customer advance (affects balance, transactions)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  // Save to databases
                  String description =
                      'Sale: ${items.map((i) => i['name']).join(', ')}';

                  // Calculate actual payment amount (cash received - may include advance for next time)
                  double actualPaid = cashAmount;

                  // If customer had advance balance that was applied
                  if (balanceApplied > 0) {
                    actualPaid = cashAmount + balanceApplied;
                  }

                  // If auto-record advance is disabled, cap actualPaid to totalAmount
                  if (!autoRecordAdvance && advanceAmount > 0) {
                    actualPaid = totalAmount; // Only record up to bill amount
                  }

                  // Save cash portion (only if actual cash is received)
                  if (cashAmount > 0) {
                    await cashDB.addCashTransaction(
                      type: 'income',
                      source: 'sale',
                      referenceId: invoiceId,
                      customerName: customerName,
                      amount: cashAmount,
                      description: description,
                      category: 'Sales',
                    );
                  }

                  // Save credit portion
                  if (creditAmount > 0) {
                    await creditDB.addCreditEntry(
                      type: 'receivable',
                      source: 'sale',
                      referenceId: invoiceId,
                      customerId: customerId,
                      customerName: customerName,
                      phone: phone,
                      totalAmount: creditAmount,
                      description: description,
                    );
                  }

                  // Update customer balance
                  // billAmount = totalAmount, paidAmount = cashAmount (actual cash paid)
                  // If credit is taken, paid is less than bill, balance becomes negative
                  if (customerId.isNotEmpty) {
                    await customerBalanceDB.recordSaleTransaction(
                      customerId: customerId,
                      customerName: customerName,
                      billAmount: totalAmount,
                      paidAmount: actualPaid,
                      referenceId: invoiceId,
                      description: description,
                    );
                  }

                  // Auto-deduct from pending credits if advance is being recorded
                  double creditDeducted = 0;
                  if (autoRecordAdvance &&
                      advanceAmount > 0 &&
                      customerId.isNotEmpty) {
                    creditDeducted = await creditDB
                        .autoDeductFromPendingCredits(
                          customerId: customerId,
                          customerName: customerName,
                          amount: advanceAmount,
                        );
                    // Note: No separate cash transaction needed - the excess was already
                    // included in the original cashAmount. The credit records track
                    // the payments via recordPayment() internally.
                  }

                  // Update stock in database (finished goods or cut pieces)
                  for (var item in items) {
                    double soldMeter = (item['meters'] as num).toDouble();
                    bool isItemCutPiece = item['isCutPiece'] == true;

                    if (isItemCutPiece && item['cutPieceId'] != null) {
                      // Update cut piece sold meter
                      int cutPieceIdx = availableCutPieces.indexWhere(
                        (i) => i['id'] == item['cutPieceId'],
                      );
                      if (cutPieceIdx != -1) {
                        double currentAvailable =
                            (availableCutPieces[cutPieceIdx]['availableMeter']
                                    as num?)
                                ?.toDouble() ??
                            0;
                        double originalMeter =
                            (availableCutPieces[cutPieceIdx]['meter'] as num?)
                                ?.toDouble() ??
                            0;
                        // Calculate new sold meter (original - current available)
                        double newSoldMeter = originalMeter - currentAvailable;

                        await vendorListDB.updateCutPieceSoldMeter(
                          vendorUid: item['vendorUid'],
                          cutPieceId: item['cutPieceId'],
                          soldMeter: newSoldMeter,
                        );
                      }

                      // Save cut piece sale to sales table
                      await salesDB.addSaleEntry(
                        invoiceId: invoiceId,
                        customerId: customerId.isNotEmpty
                            ? customerId
                            : customerName,
                        customerName: customerName,
                        phone: phone,
                        itemName: '${item['name']} (Cut Piece)',
                        itemDescription: item['description'] ?? '',
                        itemId: item['cutPieceId'],
                        thaan: 1,
                        meter: soldMeter,
                        rate: (item['rate'] as num).toDouble(),
                        total: (item['total'] as num).toDouble(),
                        paymentMethod: paymentMethod,
                        cashAmount: cashAmount,
                        creditAmount: creditAmount,
                      );
                    } else if (item['itemId'] != null) {
                      // Update finished goods meter
                      int idx = availableItems.indexWhere(
                        (i) => i['id'] == item['itemId'],
                      );
                      double newMeter = 0;
                      if (idx != -1) {
                        newMeter =
                            (availableItems[idx]['totalMeter'] as num?)
                                ?.toDouble() ??
                            0;
                      }
                      // Update in database using id
                      await vendorListDB.updateFinishedGoodsById(
                        id: item['itemId'],
                        totalMeter: newMeter,
                      );

                      // Save sale item to sales table
                      await salesDB.addSaleEntry(
                        invoiceId: invoiceId,
                        customerId: customerId.isNotEmpty
                            ? customerId
                            : customerName,
                        customerName: customerName,
                        phone: phone,
                        itemName: item['name'],
                        itemDescription: item['description'] ?? '',
                        itemId: item['itemId'],
                        thaan: item['thaan'] ?? 1,
                        meter:
                            item['meterPerThaan'] ??
                            (soldMeter / (item['thaan'] ?? 1)),
                        rate: (item['rate'] as num).toDouble(),
                        total: (item['total'] as num).toDouble(),
                        paymentMethod: paymentMethod,
                        cashAmount: cashAmount,
                        creditAmount: creditAmount,
                      );
                    }
                  }

                  // Update local list - no longer needed as we reload from DB
                  // Reload available items and sales
                  await _loadSalesData();

                  Navigator.pop(context);

                  // Show appropriate message based on balance
                  String balanceMsg = '';
                  if (customerId.isNotEmpty) {
                    double newBalance = await customerBalanceDB
                        .getCustomerBalance(customerId);
                    if (newBalance > 0) {
                      balanceMsg =
                          ' | Advance: $currency${newBalance.toStringAsFixed(0)}';
                    } else if (newBalance < 0) {
                      balanceMsg =
                          ' | Due: $currency${newBalance.abs().toStringAsFixed(0)}';
                    }
                  }

                  // Add credit deducted info to message
                  String creditDeductedMsg = '';
                  if (creditDeducted > 0) {
                    creditDeductedMsg =
                        ' | Credit Cleared: $currency${creditDeducted.toStringAsFixed(0)}';
                  }

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Sale recorded - Cash: $currency${cashAmount.toStringAsFixed(0)}, Credit: $currency${creditAmount.toStringAsFixed(0)}$balanceMsg$creditDeductedMsg',
                      ),
                      backgroundColor: Colors.green[600],
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text('Confirm Sale'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPaymentOption({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.transparent,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? color.withOpacity(0.2) : Colors.grey[200],
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected ? color : Colors.grey[600],
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isSelected ? color : Colors.black,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle, color: color),
          ],
        ),
      ),
    );
  }

  // --- NEW SALE DIALOG ---
  void _showNewSaleDialog() async {
    final customerNameCtrl = TextEditingController();
    final customerPhoneCtrl = TextEditingController();
    final customerCityCtrl = TextEditingController();
    String selectedCustomerId = ''; // Track customer UID for balance
    final thanCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();
    final meterCtrl = TextEditingController(text: '21');
    final itemSearchCtrl = TextEditingController();
    final itemDescCtrl = TextEditingController(); // Custom description for item
    List<Map<String, dynamic>> items = [];
    Map<String, dynamic>? selectedItem;
    List<Map<String, dynamic>> filteredItems = List.from(availableItems);
    bool showItemsList = false;
    bool showCustomersList = false;
    String? validationError;

    // Toggle for Thaan vs Cut Piece
    bool isCutPieceMode = false;

    // Load customers for autocomplete
    List<Map<String, dynamic>> allCustomers = await customerDB.Showcustomer();
    List<Map<String, dynamic>> filteredCustomers = List.from(allCustomers);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          double totalAmount = items.fold(
            0,
            (sum, item) => sum + (item['total'] as double),
          );

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.receipt_long,
                    color: Colors.deepOrange,
                  ),
                ),
                const SizedBox(width: 12),
                const Text('New Sale'),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CUSTOMER INFO',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Customer Name with Autocomplete
                    TextField(
                      controller: customerNameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Customer Name (type to search)',
                        prefixIcon: const Icon(Icons.person_outline, size: 20),
                        suffixIcon: customerNameCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  setDialogState(() {
                                    customerNameCtrl.clear();
                                    customerPhoneCtrl.clear();
                                    customerCityCtrl.clear();
                                    selectedCustomerId = '';
                                    showCustomersList = false;
                                  });
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      onTap: () {
                        setDialogState(() {
                          showCustomersList = true;
                          filteredCustomers = List.from(allCustomers);
                        });
                      },
                      onChanged: (value) {
                        setDialogState(() {
                          showCustomersList = true;
                          if (value.isEmpty) {
                            filteredCustomers = List.from(allCustomers);
                          } else {
                            filteredCustomers = allCustomers.where((c) {
                              String name =
                                  c['name']?.toString().toLowerCase() ?? '';
                              String phone =
                                  c['phone']?.toString().toLowerCase() ?? '';
                              String search = value.toLowerCase();
                              return name.contains(search) ||
                                  phone.contains(search);
                            }).toList();
                          }
                        });
                      },
                    ),
                    // Customer suggestions dropdown
                    if (showCustomersList && filteredCustomers.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 150),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filteredCustomers.length,
                          itemBuilder: (context, index) {
                            final customer = filteredCustomers[index];
                            return ListTile(
                              dense: true,
                              title: Text(
                                customer['name'] ?? '',
                                style: const TextStyle(fontSize: 14),
                              ),
                              subtitle: Text(
                                '${customer['phone'] ?? ''} • ${customer['city'] ?? ''}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                              onTap: () {
                                setDialogState(() {
                                  customerNameCtrl.text =
                                      customer['name'] ?? '';
                                  customerPhoneCtrl.text =
                                      customer['phone'] ?? '';
                                  customerCityCtrl.text =
                                      customer['city'] ?? '';
                                  selectedCustomerId = customer['uid'] ?? '';
                                  showCustomersList = false;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: customerPhoneCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: 'Phone Number',
                              prefixIcon: const Icon(
                                Icons.phone_outlined,
                                size: 20,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: customerCityCtrl,
                            decoration: InputDecoration(
                              labelText: 'City',
                              prefixIcon: const Icon(
                                Icons.location_city,
                                size: 20,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Toggle between Thaan and Cut Piece
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (isCutPieceMode) {
                                  setDialogState(() {
                                    isCutPieceMode = false;
                                    selectedItem = null;
                                    itemSearchCtrl.clear();
                                    filteredItems = List.from(availableItems);
                                    showItemsList = false;
                                    thanCtrl.text = '1';
                                    meterCtrl.text = '21';
                                    rateCtrl.clear();
                                  });
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: !isCutPieceMode
                                      ? Colors.deepOrange
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.inventory_2,
                                      size: 18,
                                      color: !isCutPieceMode
                                          ? Colors.white
                                          : Colors.grey[600],
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Thaan',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: !isCutPieceMode
                                            ? Colors.white
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (!isCutPieceMode) {
                                  setDialogState(() {
                                    isCutPieceMode = true;
                                    selectedItem = null;
                                    itemSearchCtrl.clear();
                                    filteredItems = List.from(
                                      availableCutPieces,
                                    );
                                    showItemsList = false;
                                    meterCtrl.clear();
                                    rateCtrl.clear();
                                  });
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isCutPieceMode
                                      ? Colors.purple
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.content_cut,
                                      size: 18,
                                      color: isCutPieceMode
                                          ? Colors.white
                                          : Colors.grey[600],
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Cut Piece',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isCutPieceMode
                                            ? Colors.white
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'SELECT ITEM',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Searchable Item Selection
                    TextField(
                      controller: itemSearchCtrl,
                      decoration: InputDecoration(
                        labelText: selectedItem != null
                            ? '${selectedItem!['name']}${selectedItem!['description'] != null && selectedItem!['description'] != '' ? ' (${selectedItem!['description']})' : ''}'
                            : 'Search & Select Item',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: selectedItem != null
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  setDialogState(() {
                                    selectedItem = null;
                                    itemSearchCtrl.clear();
                                    filteredItems = List.from(availableItems);
                                    showItemsList = true;
                                  });
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      onTap: () {
                        setDialogState(() {
                          showItemsList = true;
                        });
                      },
                      onChanged: (value) {
                        setDialogState(() {
                          showItemsList = true;
                          List<Map<String, dynamic>> sourceList = isCutPieceMode
                              ? availableCutPieces
                              : availableItems;
                          if (value.isEmpty) {
                            filteredItems = List.from(sourceList);
                          } else {
                            filteredItems = sourceList.where((item) {
                              String name =
                                  item['name']?.toString().toLowerCase() ?? '';
                              String desc =
                                  item['description']
                                      ?.toString()
                                      .toLowerCase() ??
                                  '';
                              String search = value.toLowerCase();
                              return name.contains(search) ||
                                  desc.contains(search);
                            }).toList();
                          }
                        });
                      },
                    ),
                    if (showItemsList && selectedItem == null) ...[
                      const SizedBox(height: 4),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 180),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: filteredItems.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'No items found',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: filteredItems.length,
                                itemBuilder: (context, index) {
                                  final item = filteredItems[index];
                                  // For cut pieces use availableMeter, for thaan use totalMeter
                                  double availableMeter = isCutPieceMode
                                      ? (item['availableMeter'] as num?)
                                                ?.toDouble() ??
                                            0
                                      : (item['totalMeter'] as num?)
                                                ?.toDouble() ??
                                            0;
                                  String description =
                                      item['description']?.toString() ?? '';
                                  String displayName = description.isNotEmpty
                                      ? '${item['name']} ($description)'
                                      : '${item['name']}';
                                  return ListTile(
                                    dense: true,
                                    leading: isCutPieceMode
                                        ? Icon(
                                            Icons.content_cut,
                                            size: 16,
                                            color: Colors.purple[400],
                                          )
                                        : null,
                                    title: Text(
                                      displayName,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    subtitle: Text(
                                      '${availableMeter.toStringAsFixed(1)}m available',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    onTap: () {
                                      setDialogState(() {
                                        selectedItem = item;
                                        itemSearchCtrl.clear();
                                        showItemsList = false;
                                        rateCtrl.text =
                                            ((item['perMeter'] as num?)
                                                        ?.toDouble() ??
                                                    0)
                                                .toStringAsFixed(0);
                                        validationError = null;
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                    if (selectedItem != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isCutPieceMode
                              ? Colors.purple[50]
                              : Colors.blue[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isCutPieceMode
                                  ? Icons.content_cut
                                  : Icons.inventory_2,
                              size: 16,
                              color: isCutPieceMode
                                  ? Colors.purple
                                  : Colors.blue,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Available: ${(isCutPieceMode ? (selectedItem!['availableMeter'] as num?)?.toDouble() ?? 0 : (selectedItem!['totalMeter'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)} meters',
                              style: TextStyle(
                                color: isCutPieceMode
                                    ? Colors.purple
                                    : Colors.blue,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (isCutPieceMode) ...[
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.purple[100],
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'CUT PIECE',
                                  style: TextStyle(
                                    color: Colors.purple,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // Item Description Field
                    TextField(
                      controller: itemDescCtrl,
                      decoration: InputDecoration(
                        labelText: 'Item Description / Notes (optional)',
                        prefixIcon: const Icon(
                          Icons.description_outlined,
                          size: 20,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        hintText: 'e.g. Color, Pattern, Special notes...',
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'QUANTITY & RATE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        // Hide Thaan field for cut pieces
                        if (!isCutPieceMode) ...[
                          Expanded(
                            child: TextField(
                              controller: thanCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Thaan (Qty)',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: TextField(
                            controller: meterCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isCutPieceMode
                                  ? 'Meters to sell'
                                  : 'Meters',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: rateCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Rate',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Calculation preview
                    Builder(
                      builder: (context) {
                        int thaan = isCutPieceMode
                            ? 1
                            : (int.tryParse(thanCtrl.text) ?? 0);
                        double meter = double.tryParse(meterCtrl.text) ?? 0;
                        double rate = double.tryParse(rateCtrl.text) ?? 0;
                        double calcTotal = thaan * meter * rate;
                        if ((isCutPieceMode || thaan > 0) &&
                            meter > 0 &&
                            rate > 0) {
                          return Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.green[50],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  isCutPieceMode
                                      ? '${meter.toStringAsFixed(1)}m × $currency$rate = '
                                      : '$thaan × ${meter.toStringAsFixed(1)}m × $currency$rate = ',
                                  style: TextStyle(color: Colors.grey[700]),
                                ),
                                Text(
                                  '$currency${calcTotal.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    if (validationError != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 16,
                              color: Colors.red,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                validationError!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          if (selectedItem == null) {
                            setDialogState(
                              () => validationError = 'Please select an item',
                            );
                            return;
                          }
                          int thaan = isCutPieceMode
                              ? 1
                              : (int.tryParse(thanCtrl.text) ?? 0);
                          double meter = double.tryParse(meterCtrl.text) ?? 0;
                          double rate = double.tryParse(rateCtrl.text) ?? 0;

                          if ((!isCutPieceMode && thaan <= 0) ||
                              meter <= 0 ||
                              rate <= 0) {
                            setDialogState(
                              () => validationError = isCutPieceMode
                                  ? 'Please enter valid meter and rate'
                                  : 'Please enter valid thaan, meter and rate',
                            );
                            return;
                          }

                          double totalMeterNeeded = thaan * meter;
                          double availableMeter = isCutPieceMode
                              ? (selectedItem!['availableMeter'] as num?)
                                        ?.toDouble() ??
                                    0
                              : (selectedItem!['totalMeter'] as num?)
                                        ?.toDouble() ??
                                    0;

                          if (totalMeterNeeded > availableMeter) {
                            setDialogState(
                              () => validationError =
                                  'Not enough stock! Need ${totalMeterNeeded.toStringAsFixed(1)}m but only ${availableMeter.toStringAsFixed(1)}m available',
                            );
                            return;
                          }

                          double totalPrice = thaan * meter * rate;

                          // Use custom description if provided, otherwise use item's default description
                          String customDesc =
                              itemDescCtrl.text.trim().isNotEmpty
                              ? itemDescCtrl.text.trim()
                              : (selectedItem!['description'] ?? '');

                          setDialogState(() {
                            items.add({
                              'name': selectedItem!['name'],
                              'description': customDesc,
                              'itemId': selectedItem!['id'],
                              'vendorUid': selectedItem!['vendorUid'],
                              'entryId': isCutPieceMode
                                  ? selectedItem!['finishedGoodsId']
                                  : selectedItem!['entryId'],
                              'thaan': thaan,
                              'meterPerThaan': meter,
                              'rate': rate,
                              'meters': totalMeterNeeded,
                              'total': totalPrice,
                              'isCutPiece': isCutPieceMode,
                              'cutPieceId': isCutPieceMode
                                  ? selectedItem!['id']
                                  : null,
                            });
                            // Update available meter in selected item
                            if (isCutPieceMode) {
                              selectedItem!['availableMeter'] =
                                  availableMeter - totalMeterNeeded;
                              // Update in availableCutPieces list too
                              int idx = availableCutPieces.indexWhere(
                                (i) => i['id'] == selectedItem!['id'],
                              );
                              if (idx != -1) {
                                availableCutPieces[idx]['availableMeter'] =
                                    availableMeter - totalMeterNeeded;
                              }
                            } else {
                              selectedItem!['totalMeter'] =
                                  availableMeter - totalMeterNeeded;
                              // Update in availableItems list too
                              int idx = availableItems.indexWhere(
                                (i) => i['id'] == selectedItem!['id'],
                              );
                              if (idx != -1) {
                                availableItems[idx]['totalMeter'] =
                                    availableMeter - totalMeterNeeded;
                              }
                            }
                            // Reset fields for next entry
                            if (isCutPieceMode) {
                              meterCtrl.clear();
                            } else {
                              thanCtrl.text = '1';
                              meterCtrl.text = '21';
                            }
                            itemDescCtrl
                                .clear(); // Clear description for next item
                            // Don't clear rate or selectedItem - allows adding more sub-entries
                            validationError = null;
                          });
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Item'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isCutPieceMode
                              ? Colors.purple
                              : Colors.deepOrange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),

                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      // Group items by itemId and show summary
                      Builder(
                        builder: (context) {
                          // Group items by itemId
                          Map<int, List<Map<String, dynamic>>> grouped = {};
                          for (var item in items) {
                            int itemId = item['itemId'];
                            grouped.putIfAbsent(itemId, () => []);
                            grouped[itemId]!.add(item);
                          }

                          return Column(
                            children: grouped.entries.map((entry) {
                              List<Map<String, dynamic>> subItems = entry.value;
                              String itemName = subItems.first['name'];
                              String description =
                                  subItems.first['description'] ?? '';
                              bool isItemCutPiece =
                                  subItems.first['isCutPiece'] == true;
                              int totalThaan = subItems.fold(
                                0,
                                (sum, i) => sum + (i['thaan'] as int),
                              );
                              double totalMeters = subItems.fold(
                                0.0,
                                (sum, i) =>
                                    sum + (i['meters'] as num).toDouble(),
                              );
                              double totalPrice = subItems.fold(
                                0.0,
                                (sum, i) =>
                                    sum + (i['total'] as num).toDouble(),
                              );
                              double rate = subItems.first['rate'];

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isItemCutPiece
                                      ? Colors.purple[50]
                                      : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isItemCutPiece
                                        ? Colors.purple[200]!
                                        : Colors.grey[300]!,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Item header
                                    Row(
                                      children: [
                                        if (isItemCutPiece) ...[
                                          Icon(
                                            Icons.content_cut,
                                            size: 16,
                                            color: Colors.purple[400],
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      description.isNotEmpty
                                                          ? '$itemName ($description)'
                                                          : itemName,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isItemCutPiece)
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color:
                                                            Colors.purple[100],
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              4,
                                                            ),
                                                      ),
                                                      child: const Text(
                                                        'CUT',
                                                        style: TextStyle(
                                                          color: Colors.purple,
                                                          fontSize: 9,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Rate: $currency${rate.toStringAsFixed(0)}/m',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '$currency${totalPrice.toStringAsFixed(0)}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                                color: isItemCutPiece
                                                    ? Colors.purple
                                                    : Colors.deepOrange,
                                              ),
                                            ),
                                            Text(
                                              isItemCutPiece
                                                  ? '${totalMeters.toStringAsFixed(1)}m'
                                                  : '$totalThaan thaan • ${totalMeters.toStringAsFixed(1)}m',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    // Sub-entries
                                    if (subItems.length > 1) ...[
                                      const SizedBox(height: 8),
                                      const Divider(height: 1),
                                      const SizedBox(height: 8),
                                    ],
                                    ...subItems.asMap().entries.map((subEntry) {
                                      int subIdx = subEntry.key;
                                      var subItem = subEntry.value;
                                      int thaan = subItem['thaan'];
                                      bool isSubItemCutPiece =
                                          subItem['isCutPiece'] == true;
                                      double meterPerThaan =
                                          subItem['meterPerThaan'] ??
                                          ((subItem['meters'] as num)
                                                  .toDouble() /
                                              thaan);
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Row(
                                          children: [
                                            if (subItems.length > 1)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                margin: const EdgeInsets.only(
                                                  right: 8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue[100],
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  '#${subIdx + 1}',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.blue[800],
                                                  ),
                                                ),
                                              ),
                                            Expanded(
                                              child: Text(
                                                isSubItemCutPiece
                                                    ? '${(subItem['meters'] as num).toStringAsFixed(1)}m'
                                                    : '$thaan × ${meterPerThaan.toStringAsFixed(1)}m = ${(subItem['meters'] as num).toStringAsFixed(1)}m',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[700],
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '$currency${(subItem['total'] as num).toStringAsFixed(0)}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            InkWell(
                                              onTap: () {
                                                // Restore stock when removing sub-item
                                                double metersToRestore =
                                                    (subItem['meters'] as num)
                                                        .toDouble();
                                                bool isItemCutPiece =
                                                    subItem['isCutPiece'] ==
                                                    true;

                                                if (isItemCutPiece) {
                                                  // Restore to cut pieces list
                                                  int
                                                  itemIdx = availableCutPieces
                                                      .indexWhere(
                                                        (i) =>
                                                            i['id'] ==
                                                            subItem['cutPieceId'],
                                                      );
                                                  if (itemIdx != -1) {
                                                    availableCutPieces[itemIdx]['availableMeter'] =
                                                        ((availableCutPieces[itemIdx]['availableMeter']
                                                                    as num?)
                                                                ?.toDouble() ??
                                                            0) +
                                                        metersToRestore;
                                                  }
                                                } else {
                                                  // Restore to finished goods list
                                                  int itemIdx = availableItems
                                                      .indexWhere(
                                                        (i) =>
                                                            i['id'] ==
                                                            subItem['itemId'],
                                                      );
                                                  if (itemIdx != -1) {
                                                    availableItems[itemIdx]['totalMeter'] =
                                                        ((availableItems[itemIdx]['totalMeter']
                                                                    as num?)
                                                                ?.toDouble() ??
                                                            0) +
                                                        metersToRestore;
                                                  }
                                                }
                                                // Find and remove from items list
                                                int
                                                removeIdx = items.indexWhere(
                                                  (i) =>
                                                      i['itemId'] ==
                                                          subItem['itemId'] &&
                                                      i['thaan'] ==
                                                          subItem['thaan'] &&
                                                      i['meters'] ==
                                                          subItem['meters'] &&
                                                      i['total'] ==
                                                          subItem['total'],
                                                );
                                                if (removeIdx != -1) {
                                                  setDialogState(
                                                    () => items.removeAt(
                                                      removeIdx,
                                                    ),
                                                  );
                                                }
                                              },
                                              child: const Icon(
                                                Icons.close,
                                                size: 16,
                                                color: Colors.red,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'TOTAL',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '$currency ${totalAmount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        String invoiceId =
                            'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                        String customerName = customerNameCtrl.text.isEmpty
                            ? 'Walk-in Customer'
                            : customerNameCtrl.text;
                        String customerId = selectedCustomerId;

                        // If customer name is entered but not selected from list, save as new customer
                        if (customerName != 'Walk-in Customer' &&
                            selectedCustomerId.isEmpty) {
                          // Check if customer already exists by name
                          var existingCustomer = await customerDB
                              .getCustomerByName(customerName);
                          if (existingCustomer != null) {
                            // Use existing customer
                            customerId =
                                existingCustomer['uid']?.toString() ?? '';
                          } else {
                            // Create new customer with partial details
                            String? newUid = await customerDB
                                .addCustomerPartial(
                                  name: customerName,
                                  phone: customerPhoneCtrl.text,
                                  city: customerCityCtrl.text,
                                );
                            if (newUid != null) {
                              customerId = newUid;
                            }
                          }
                        }

                        Navigator.pop(context);

                        // Show payment method dialog
                        _showPaymentMethodDialog(
                          invoiceId: invoiceId,
                          customerName: customerName,
                          customerId: customerId,
                          phone: customerPhoneCtrl.text,
                          totalAmount: totalAmount,
                          items: items,
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Proceed to Payment'),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- SALE DETAILS DIALOG (COMPLETE BILL) ---
  void _showSaleDetails(Map<String, dynamic> sale) async {
    String invoiceId = sale['invoiceId'] ?? '';
    String paymentMethod = sale['paymentMethod'] ?? 'cash';
    String customerId = sale['customerId']?.toString() ?? '';
    final remarkCtrl = TextEditingController();

    // Fetch all items in this invoice
    List<Map<String, dynamic>> invoiceItems = [];
    if (invoiceId.isNotEmpty) {
      invoiceItems = await salesDB.getSalesByInvoice(invoiceId);
    }

    // If no items found by invoice, show just the single item
    if (invoiceItems.isEmpty) {
      invoiceItems = [sale];
    }

    // Get customer ID from first item if not in sale
    if (customerId.isEmpty && invoiceItems.isNotEmpty) {
      customerId = invoiceItems.first['customerId']?.toString() ?? '';
    }

    // Get customer city
    String customerCity = '';
    if (customerId.isNotEmpty) {
      var customer = await customerDB.getCustomerByUid(customerId);
      customerCity = customer?['city']?.toString() ?? '';
    }

    // Get customer's previous balance
    double previousBalance = 0;
    if (customerId.isNotEmpty) {
      previousBalance = await customerBalanceDB.getCustomerBalance(customerId);
    }

    // Calculate totals
    double grandTotal = invoiceItems.fold(
      0,
      (sum, item) => sum + ((item['total'] as num?)?.toDouble() ?? 0),
    );
    int totalThaan = invoiceItems.fold(
      0,
      (sum, item) => sum + ((item['thaan'] as num?)?.toInt() ?? 0),
    );
    double totalMeters = invoiceItems.fold(0, (sum, item) {
      int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
      double meter = (item['meter'] as num?)?.toDouble() ?? 0;
      return sum + (thaan * meter);
    });

    // Get actual cash and credit amounts
    double cashAmount = 0;
    double creditAmount = 0;

    // First try to get from sale data
    cashAmount = (sale['cashAmount'] as num?)?.toDouble() ?? 0;
    creditAmount = (sale['creditAmount'] as num?)?.toDouble() ?? 0;

    // If both are 0, calculate from payment method and credit DB
    if (cashAmount == 0 && creditAmount == 0) {
      if (paymentMethod == 'cash') {
        cashAmount = grandTotal;
        creditAmount = 0;
      } else if (paymentMethod == 'credit') {
        cashAmount = 0;
        creditAmount = grandTotal;
      } else {
        // Check credit database for this invoice
        var creditInfo = await creditDB.getCreditByInvoice(invoiceId);
        if (creditInfo != null) {
          creditAmount = (creditInfo['totalAmount'] as num?)?.toDouble() ?? 0;
          cashAmount = grandTotal - creditAmount;
        } else {
          // Split payment - check if we have data in invoiceItems
          cashAmount =
              (invoiceItems.first['cashAmount'] as num?)?.toDouble() ?? 0;
          creditAmount =
              (invoiceItems.first['creditAmount'] as num?)?.toDouble() ?? 0;
          if (cashAmount == 0 && creditAmount == 0) {
            // Fallback to half-half split
            cashAmount = grandTotal / 2;
            creditAmount = grandTotal / 2;
          }
        }
      }
    }

    // Update the sale map with calculated amounts for bill generation
    sale['cashAmount'] = cashAmount;
    sale['creditAmount'] = creditAmount;

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice #$invoiceId',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${invoiceItems.length} item${invoiceItems.length > 1 ? 's' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Copy Invoice Button
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    tooltip: 'Copy Invoice No',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: invoiceId));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Invoice $invoiceId copied!'),
                          backgroundColor: Colors.green,
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: paymentMethod == 'cash'
                    ? Colors.green[100]
                    : paymentMethod == 'credit'
                    ? Colors.orange[100]
                    : Colors.blue[100],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                paymentMethod.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: paymentMethod == 'cash'
                      ? Colors.green[800]
                      : paymentMethod == 'credit'
                      ? Colors.orange[800]
                      : Colors.blue[800],
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Customer Info
                _buildDetailRow(
                  Icons.person_outline,
                  'Customer',
                  sale['customerName'] ?? 'Walk-in Customer',
                ),
                if ((sale['phone'] ?? '').toString().isNotEmpty)
                  _buildDetailRow(Icons.phone_outlined, 'Phone', sale['phone']),
                _buildDetailRow(
                  Icons.calendar_today_outlined,
                  'Date',
                  DateFormat('dd MMM yyyy, hh:mm a').format(
                    sale['date'] is DateTime
                        ? sale['date']
                        : DateTime.parse(sale['date'].toString()),
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(),

                // Items Header
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'BILL ITEMS',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    Text(
                      '$totalThaan thaan • ${totalMeters.toStringAsFixed(1)}m total',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Items List
                ...invoiceItems.map((item) {
                  int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
                  double meter = (item['meter'] as num?)?.toDouble() ?? 0;
                  double rate = (item['rate'] as num?)?.toDouble() ?? 0;
                  double itemTotal = (item['total'] as num?)?.toDouble() ?? 0;
                  String itemName = item['itemName'] ?? '';
                  String itemDesc = item['itemDescription'] ?? '';
                  String displayName = itemDesc.isNotEmpty
                      ? '$itemName ($itemDesc)'
                      : itemName;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$thaan thaan × ${meter.toStringAsFixed(1)}m × $currency${rate.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[700],
                              ),
                            ),
                            Text(
                              '$currency${itemTotal.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.deepOrange,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),

                const Divider(height: 24),

                // Grand Thaan & Meter Summary
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.inventory_2,
                        size: 16,
                        color: Colors.blue,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Total: $totalThaan Thaan • ${totalMeters.toStringAsFixed(1)} Meter',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[800],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Grand Total
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'GRAND TOTAL',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '$currency ${grandTotal.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: Colors.deepOrange,
                        ),
                      ),
                    ],
                  ),
                ),

                // Previous Balance Section
                if (previousBalance != 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: previousBalance > 0
                          ? Colors.green[50]
                          : Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: previousBalance > 0 ? Colors.green : Colors.red,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              previousBalance > 0
                                  ? Icons.account_balance_wallet
                                  : Icons.warning_amber_rounded,
                              size: 18,
                              color: previousBalance > 0
                                  ? Colors.green
                                  : Colors.red,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              previousBalance > 0
                                  ? 'ADVANCE BALANCE'
                                  : 'PREVIOUS DUE',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: previousBalance > 0
                                    ? Colors.green[800]
                                    : Colors.red[800],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          previousBalance > 0
                              ? '+$currency ${previousBalance.toStringAsFixed(0)}'
                              : '-$currency ${previousBalance.abs().toStringAsFixed(0)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: previousBalance > 0
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Remark Field
                const SizedBox(height: 16),
                TextField(
                  controller: remarkCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Remark / Note (optional)',
                    hintText: 'Add any notes for the bill...',
                    prefixIcon: const Icon(Icons.note_alt_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          // WhatsApp Button
          ElevatedButton.icon(
            onPressed: () async {
              try {
                // Transform items to new bill format
                List<Map<String, dynamic>> billItems = [];
                int srNo = 1;
                for (var item in invoiceItems) {
                  String itemName = item['itemName'] ?? '';
                  String itemDesc = item['itemDescription'] ?? '';
                  int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
                  double meter = (item['meter'] as num?)?.toDouble() ?? 0;
                  billItems.add({
                    'srNo': srNo++,
                    'description': itemDesc.isNotEmpty
                        ? '$itemName ($itemDesc)'
                        : itemName,
                    'rem': thaan,
                    'nug': meter,
                    'mtrs': thaan * meter,
                    'rate': (item['rate'] as num?)?.toDouble() ?? 0,
                    'amount': (item['total'] as num?)?.toDouble() ?? 0,
                  });
                }

                // Generate PDF file using new sale bill format
                final pdfPath = await InvoicePrinter.getInstance
                    .generateSaleBillPdf(
                      vno: invoiceId,
                      partyInv: invoiceId.replaceAll('INV-', ''),
                      partyName: sale['customerName'] ?? 'Walk-in Customer',
                      partyUid: customerId,
                      partyCity: customerCity,
                      date: sale['date'] is DateTime
                          ? sale['date']
                          : DateTime.parse(sale['date'].toString()),
                      items: billItems,
                      preBalance: previousBalance,
                      billAmt: grandTotal,
                      whatsappNumber: '',
                      remark: remarkCtrl.text.trim(),
                    );

                // Copy path and open WhatsApp Web
                String phone = (sale['phone'] ?? '').toString().trim();
                await _sendToWhatsApp(context, pdfPath, phone);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Share error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.chat),
            label: const Text('WhatsApp'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          // Print Button
          ElevatedButton.icon(
            onPressed: () async {
              try {
                // Transform items to new bill format
                List<Map<String, dynamic>> billItems = [];
                int srNo = 1;
                for (var item in invoiceItems) {
                  String itemName = item['itemName'] ?? '';
                  String itemDesc = item['itemDescription'] ?? '';
                  int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
                  double meter = (item['meter'] as num?)?.toDouble() ?? 0;
                  billItems.add({
                    'srNo': srNo++,
                    'description': itemDesc.isNotEmpty
                        ? '$itemName ($itemDesc)'
                        : itemName,
                    'rem': thaan,
                    'nug': meter,
                    'mtrs': thaan * meter,
                    'rate': (item['rate'] as num?)?.toDouble() ?? 0,
                    'amount': (item['total'] as num?)?.toDouble() ?? 0,
                  });
                }

                await InvoicePrinter.getInstance.printSaleBill(
                  vno: invoiceId,
                  partyInv: invoiceId.replaceAll('INV-', ''),
                  partyName: sale['customerName'] ?? 'Walk-in Customer',
                  partyUid: customerId,
                  partyCity: customerCity,
                  date: sale['date'] is DateTime
                      ? sale['date']
                      : DateTime.parse(sale['date'].toString()),
                  items: billItems,
                  preBalance: previousBalance,
                  billAmt: grandTotal,
                  whatsappNumber: '',
                  remark: remarkCtrl.text.trim(),
                );
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Print error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.print),
            label: const Text('Print'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepOrange,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // --- RETURN DIALOG ---
  void _showReturnDialog() {
    final invoiceController = TextEditingController();
    List<Map<String, dynamic>> foundItems = [];
    Map<String, dynamic>? selectedItem;
    String returnReason = 'exchange'; // 'exchange' or 'damage'
    bool isSearching = false;
    String? errorMessage;
    String? invoiceCustomer;
    DateTime? invoiceDate;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.assignment_return, color: Colors.red),
                ),
                const SizedBox(width: 12),
                const Text('Process Return'),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SEARCH INVOICE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: invoiceController,
                            decoration: InputDecoration(
                              labelText: 'Invoice ID',
                              hintText: 'Enter invoice number...',
                              prefixIcon: const Icon(
                                Icons.receipt_long,
                                size: 20,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                            ),
                            onSubmitted: (_) async {
                              if (invoiceController.text.isEmpty) return;
                              setDialogState(() {
                                isSearching = true;
                                errorMessage = null;
                              });
                              List<Map<String, dynamic>> items = await salesDB
                                  .getSalesByInvoice(
                                    invoiceController.text.trim(),
                                  );
                              setDialogState(() {
                                isSearching = false;
                                if (items.isEmpty) {
                                  errorMessage = 'Invoice not found';
                                  foundItems = [];
                                  invoiceCustomer = null;
                                  invoiceDate = null;
                                } else {
                                  foundItems = items;
                                  invoiceCustomer = items.first['customerName'];
                                  invoiceDate = DateTime.tryParse(
                                    items.first['date'] ?? '',
                                  );
                                  selectedItem = null;
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: isSearching
                              ? null
                              : () async {
                                  if (invoiceController.text.isEmpty) return;
                                  setDialogState(() {
                                    isSearching = true;
                                    errorMessage = null;
                                  });
                                  List<Map<String, dynamic>> items =
                                      await salesDB.getSalesByInvoice(
                                        invoiceController.text.trim(),
                                      );
                                  setDialogState(() {
                                    isSearching = false;
                                    if (items.isEmpty) {
                                      errorMessage = 'Invoice not found';
                                      foundItems = [];
                                      invoiceCustomer = null;
                                      invoiceDate = null;
                                    } else {
                                      foundItems = items;
                                      invoiceCustomer =
                                          items.first['customerName'];
                                      invoiceDate = DateTime.tryParse(
                                        items.first['date'] ?? '',
                                      );
                                      selectedItem = null;
                                    }
                                  });
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepOrange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          child: isSearching
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.search),
                        ),
                      ],
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (foundItems.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person,
                              color: Colors.blue,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    invoiceCustomer ?? 'Unknown',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (invoiceDate != null)
                                    Text(
                                      DateFormat(
                                        'dd MMM yyyy',
                                      ).format(invoiceDate!),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              '${foundItems.length} item${foundItems.length > 1 ? 's' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'SELECT ITEM TO RETURN',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 200),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: foundItems.length,
                          itemBuilder: (context, index) {
                            final item = foundItems[index];
                            int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
                            double meter =
                                (item['meter'] as num?)?.toDouble() ?? 0;
                            double rate =
                                (item['rate'] as num?)?.toDouble() ?? 0;
                            double total =
                                (item['total'] as num?)?.toDouble() ?? 0;
                            String itemName = item['itemName'] ?? '';
                            String itemDesc = item['itemDescription'] ?? '';
                            String displayName = itemDesc.isNotEmpty
                                ? '$itemName ($itemDesc)'
                                : itemName;
                            bool isSelected = selectedItem == item;

                            return ListTile(
                              selected: isSelected,
                              selectedTileColor: Colors.deepOrange.withOpacity(
                                0.1,
                              ),
                              leading: Radio<Map<String, dynamic>>(
                                value: item,
                                groupValue: selectedItem,
                                onChanged: (value) {
                                  setDialogState(() {
                                    selectedItem = value;
                                  });
                                },
                                activeColor: Colors.deepOrange,
                              ),
                              title: Text(
                                displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                '$thaan thaan × ${meter.toStringAsFixed(1)}m @ $currency${rate.toStringAsFixed(0)} = $currency${total.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                              onTap: () {
                                setDialogState(() {
                                  selectedItem = item;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    if (selectedItem != null) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'REASON FOR RETURN',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                setDialogState(() {
                                  returnReason = 'exchange';
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: returnReason == 'exchange'
                                      ? Colors.green[50]
                                      : Colors.grey[100],
                                  border: Border.all(
                                    color: returnReason == 'exchange'
                                        ? Colors.green
                                        : Colors.grey[300]!,
                                    width: returnReason == 'exchange' ? 2 : 1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.swap_horiz,
                                      color: returnReason == 'exchange'
                                          ? Colors.green
                                          : Colors.grey,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Exchange',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: returnReason == 'exchange'
                                            ? Colors.green[800]
                                            : Colors.grey[600],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Return to stock',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                setDialogState(() {
                                  returnReason = 'damage';
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: returnReason == 'damage'
                                      ? Colors.red[50]
                                      : Colors.grey[100],
                                  border: Border.all(
                                    color: returnReason == 'damage'
                                        ? Colors.red
                                        : Colors.grey[300]!,
                                    width: returnReason == 'damage' ? 2 : 1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.broken_image,
                                      color: returnReason == 'damage'
                                          ? Colors.red
                                          : Colors.grey,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Damage',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: returnReason == 'damage'
                                            ? Colors.red[800]
                                            : Colors.grey[600],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Mark as damaged',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: returnReason == 'exchange'
                              ? Colors.green[50]
                              : Colors.red[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              returnReason == 'exchange'
                                  ? Icons.info_outline
                                  : Icons.warning_amber,
                              color: returnReason == 'exchange'
                                  ? Colors.green[700]
                                  : Colors.red[700],
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                returnReason == 'exchange'
                                    ? 'Item will be added back to inventory stock.'
                                    : 'Item will be recorded in damage reports.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: returnReason == 'exchange'
                                      ? Colors.green[800]
                                      : Colors.red[800],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: selectedItem == null
                    ? null
                    : () async {
                        final item = selectedItem!;
                        int thaan = (item['thaan'] as num?)?.toInt() ?? 1;
                        double meter = (item['meter'] as num?)?.toDouble() ?? 0;
                        double rate = (item['rate'] as num?)?.toDouble() ?? 0;
                        double total = (item['total'] as num?)?.toDouble() ?? 0;
                        int itemId = (item['itemId'] as num?)?.toInt() ?? 0;
                        String saleId = item['saleId'] ?? '';
                        String invoiceId = item['invoiceId'] ?? '';
                        String itemName = item['itemName'] ?? '';
                        String itemDesc = item['itemDescription'] ?? '';
                        double totalMeters = thaan * meter;

                        bool success = false;

                        if (returnReason == 'exchange') {
                          // Add back to stock
                          success = await vendorListDB.addStockToFinishedGoods(
                            itemId: itemId,
                            metersToAdd: totalMeters,
                          );
                        } else {
                          // Add to damage (pvendorlist table)
                          success = await vendorListDB.addDamageEntry(
                            saleId: saleId,
                            invoiceId: invoiceId,
                            itemId: itemId,
                            itemName: itemName,
                            itemDescription: itemDesc,
                            thaan: thaan,
                            meter: meter,
                            rate: rate,
                            total: total,
                            reason: 'damage',
                          );

                          // Also add to DamageDB for unified damage tracking
                          if (success) {
                            // Get grey vendor name from finished goods item
                            String greyVendorName = 'Unknown Vendor';
                            Map<String, dynamic>? finishedItem =
                                await vendorListDB.getFinishedGoodsById(itemId);
                            if (finishedItem != null) {
                              String vendorUid =
                                  finishedItem['vendorUid']?.toString() ?? '';
                              if (vendorUid.isNotEmpty) {
                                Map<String, dynamic>? vendor = await venderDB
                                    .getVenderByUid(vendorUid);
                                if (vendor != null) {
                                  greyVendorName =
                                      vendor['name']?.toString() ??
                                      'Unknown Vendor';
                                }
                              }
                            }

                            await damageDB.addDamage(
                              clothName: itemName,
                              vendorName: greyVendorName,
                              vendorUid:
                                  finishedItem?['vendorUid']?.toString() ?? '',
                              suid: invoiceId,
                              description: itemDesc.isNotEmpty
                                  ? '$itemDesc (${thaan}T x ${meter}m)'
                                  : 'Sale Return: Invoice $invoiceId (${thaan}T x ${meter}m)',
                              meter: totalMeters,
                              value: total,
                              date: DateTime.now().toIso8601String(),
                            );
                          }
                        }

                        // Delete from sales
                        if (success && saleId.isNotEmpty) {
                          await salesDB.deleteSale(saleId);
                        }

                        Navigator.pop(context);

                        if (success) {
                          _loadSalesData();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                returnReason == 'exchange'
                                    ? 'Item returned and added back to stock'
                                    : 'Item marked as damaged',
                              ),
                              backgroundColor: returnReason == 'exchange'
                                  ? Colors.green
                                  : Colors.red,
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Failed to process return'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: returnReason == 'exchange'
                      ? Colors.green
                      : Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  returnReason == 'exchange'
                      ? 'Return to Stock'
                      : 'Mark Damaged',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Selling'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.assignment_return),
            tooltip: 'Process Return',
            onPressed: _showReturnDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.deepOrange,
            child: TextField(
              controller: _searchController,
              onChanged: _filterSales,
              decoration: InputDecoration(
                hintText: 'Search by customer or invoice...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _filterSales('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildStatCard(
                  'Today',
                  todaySales,
                  Colors.deepOrange,
                  Icons.today,
                ),
                const SizedBox(width: 12),
                _buildStatCard(
                  'This Week',
                  weekSales,
                  Colors.blue,
                  Icons.date_range,
                ),
                const SizedBox(width: 12),
                _buildStatCard(
                  'Pending',
                  pendingOrders.toDouble(),
                  Colors.orange,
                  Icons.pending_actions,
                  isCount: true,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'RECENT BILLS',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                Text(
                  '${groupedInvoices.length} invoice${groupedInvoices.length != 1 ? 's' : ''}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.deepOrange),
                  )
                : groupedInvoices.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No sales yet',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[500],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap + to create a new sale',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: groupedInvoices.length,
                    itemBuilder: (context, index) {
                      final invoice = groupedInvoices[index];
                      int itemCount = invoice['itemCount'] ?? 1;
                      int totalThaan = invoice['totalThaan'] ?? 0;
                      double total =
                          (invoice['total'] as num?)?.toDouble() ?? 0;
                      String paymentMethod = invoice['paymentMethod'] ?? 'cash';
                      DateTime date = invoice['date'] is DateTime
                          ? invoice['date']
                          : DateTime.parse(invoice['date'].toString());

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: InkWell(
                          onTap: () => _showSaleDetails(invoice['items'][0]),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.deepOrange.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      const Icon(
                                        Icons.receipt,
                                        color: Colors.deepOrange,
                                      ),
                                      if (itemCount > 1)
                                        Positioned(
                                          right: 0,
                                          top: 0,
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Colors.deepOrange,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '$itemCount',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        invoice['customerName'] ??
                                            'Walk-in Customer',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$itemCount item${itemCount > 1 ? 's' : ''} • $totalThaan thaan',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Text(
                                            '#${invoice['invoiceId']}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '•',
                                            style: TextStyle(
                                              color: Colors.grey[400],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            DateFormat('dd MMM').format(date),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '$currency ${total.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.deepOrange,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: paymentMethod == 'cash'
                                            ? Colors.green[100]
                                            : paymentMethod == 'credit'
                                            ? Colors.orange[100]
                                            : Colors.blue[100],
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        paymentMethod == 'cash'
                                            ? 'Cash'
                                            : paymentMethod == 'credit'
                                            ? 'Credit'
                                            : 'Split',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: paymentMethod == 'cash'
                                              ? Colors.green[800]
                                              : paymentMethod == 'credit'
                                              ? Colors.orange[800]
                                              : Colors.blue[800],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showNewSaleDialog,
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Sale'),
      ),
    );
  }

  Widget _buildStatCard(
    String label,
    double value,
    Color color,
    IconData icon, {
    bool isCount = false,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isCount
                  ? value.toInt().toString()
                  : '$currency${value.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
