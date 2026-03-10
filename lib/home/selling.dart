import 'package:client/backend/bcash.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/backend/binvoice_printer.dart';
import 'package:client/backend/bsales.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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
  PurchasingVendorList vendorListDB = PurchasingVendorList.getInstance();
  SalesDB salesDB = SalesDB.getInstance;

  List<Map<String, dynamic>> salesList = [];
  List<Map<String, dynamic>> filteredSales = [];
  List<Map<String, dynamic>> availableItems = [];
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

  Future<void> _loadSalesData() async {
    setState(() => isLoading = true);

    // Load available finished goods
    List<Map<String, dynamic>> items = await vendorListDB.getAllFinishedGoods();

    // Load existing sales from database
    List<Map<String, dynamic>> sales = await salesDB.getAllSales();
    double todayTotal = await salesDB.getTodaySales();

    setState(() {
      // Create mutable copies of the items
      availableItems = items
          .where((item) {
            double meter = (item['totalMeter'] as num?)?.toDouble() ?? 0;
            return meter > 0;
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
    required String phone,
    required double totalAmount,
    required List<Map<String, dynamic>> items,
  }) {
    String paymentMethod = 'cash'; // 'cash', 'credit', 'split'
    final cashAmountCtrl = TextEditingController();
    double cashAmount = totalAmount;
    double creditAmount = 0;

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
                        if (cash > totalAmount) cash = totalAmount;
                        if (cash < 0) cash = 0;
                        setDialogState(() {
                          cashAmount = cash;
                          creditAmount = totalAmount - cash;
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
                              color: Colors.teal[50],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'Credit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  '$currency ${creditAmount.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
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

                  // Save cash portion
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
                      customerName: customerName,
                      phone: phone,
                      totalAmount: creditAmount,
                      description: description,
                    );
                  }

                  // Update finished goods stock in database
                  for (var item in items) {
                    if (item['itemId'] != null) {
                      double soldMeter = (item['meters'] as num).toDouble();
                      // Get current meter from availableItems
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
                        customerId: customerName,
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Sale recorded - Cash: $currency${cashAmount.toStringAsFixed(0)}, Credit: $currency${creditAmount.toStringAsFixed(0)}',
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
  void _showNewSaleDialog() {
    final customerNameCtrl = TextEditingController();
    final customerPhoneCtrl = TextEditingController();
    final thanCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();
    final meterCtrl = TextEditingController(text: '21');
    final itemSearchCtrl = TextEditingController();
    List<Map<String, dynamic>> items = [];
    Map<String, dynamic>? selectedItem;
    List<Map<String, dynamic>> filteredItems = List.from(availableItems);
    bool showItemsList = false;
    String? validationError;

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
                    TextField(
                      controller: customerNameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Customer Name',
                        prefixIcon: const Icon(Icons.person_outline, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: customerPhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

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
                          if (value.isEmpty) {
                            filteredItems = List.from(availableItems);
                          } else {
                            filteredItems = availableItems.where((item) {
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
                                  double availableMeter =
                                      (item['totalMeter'] as num?)
                                          ?.toDouble() ??
                                      0;
                                  String description =
                                      item['description']?.toString() ?? '';
                                  String displayName = description.isNotEmpty
                                      ? '${item['name']} ($description)'
                                      : '${item['name']}';
                                  return ListTile(
                                    dense: true,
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
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.inventory_2,
                              size: 16,
                              color: Colors.blue,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Available: ${((selectedItem!['totalMeter'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)} meters',
                              style: const TextStyle(
                                color: Colors.blue,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
                        Expanded(
                          child: TextField(
                            controller: meterCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Meters',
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
                        int thaan = int.tryParse(thanCtrl.text) ?? 0;
                        double meter = double.tryParse(meterCtrl.text) ?? 0;
                        double rate = double.tryParse(rateCtrl.text) ?? 0;
                        double calcTotal = thaan * meter * rate;
                        if (thaan > 0 && meter > 0 && rate > 0) {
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
                                  '$thaan × ${meter.toStringAsFixed(1)}m × $currency$rate = ',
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
                          int thaan = int.tryParse(thanCtrl.text) ?? 0;
                          double meter = double.tryParse(meterCtrl.text) ?? 0;
                          double rate = double.tryParse(rateCtrl.text) ?? 0;

                          if (thaan <= 0 || meter <= 0 || rate <= 0) {
                            setDialogState(
                              () => validationError =
                                  'Please enter valid thaan, meter and rate',
                            );
                            return;
                          }

                          double totalMeterNeeded = thaan * meter;
                          double availableMeter =
                              (selectedItem!['totalMeter'] as num?)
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

                          setDialogState(() {
                            items.add({
                              'name': selectedItem!['name'],
                              'description': selectedItem!['description'] ?? '',
                              'itemId': selectedItem!['id'],
                              'vendorUid': selectedItem!['vendorUid'],
                              'entryId': selectedItem!['entryId'],
                              'thaan': thaan,
                              'meterPerThaan': meter,
                              'rate': rate,
                              'meters': totalMeterNeeded,
                              'total': totalPrice,
                            });
                            // Update available meter in selected item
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
                            // Keep selected item and rate, only reset thaan and meter for next entry
                            thanCtrl.text = '1';
                            meterCtrl.text = '21';
                            // Don't clear rate or selectedItem - allows adding more sub-entries
                            validationError = null;
                          });
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Item'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepOrange,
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
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Item header
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                description.isNotEmpty
                                                    ? '$itemName ($description)'
                                                    : itemName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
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
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                                color: Colors.deepOrange,
                                              ),
                                            ),
                                            Text(
                                              '$totalThaan thaan • ${totalMeters.toStringAsFixed(1)}m',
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
                                                '$thaan × ${meterPerThaan.toStringAsFixed(1)}m = ${(subItem['meters'] as num).toStringAsFixed(1)}m',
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
                    : () {
                        String invoiceId =
                            'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                        String customerName = customerNameCtrl.text.isEmpty
                            ? 'Walk-in Customer'
                            : customerNameCtrl.text;
                        Navigator.pop(context);

                        // Show payment method dialog
                        _showPaymentMethodDialog(
                          invoiceId: invoiceId,
                          customerName: customerName,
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

    // Fetch all items in this invoice
    List<Map<String, dynamic>> invoiceItems = [];
    if (invoiceId.isNotEmpty) {
      invoiceItems = await salesDB.getSalesByInvoice(invoiceId);
    }

    // If no items found by invoice, show just the single item
    if (invoiceItems.isEmpty) {
      invoiceItems = [sale];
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

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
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
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              try {
                if (value == 'a4') {
                  await InvoicePrinter.getInstance.printInvoice(
                    invoiceId: invoiceId,
                    customerName: sale['customerName'] ?? 'Walk-in Customer',
                    customerPhone: (sale['phone'] ?? '').toString(),
                    items: invoiceItems,
                    grandTotal: grandTotal,
                    paymentMethod: paymentMethod,
                    invoiceDate: sale['date'] is DateTime
                        ? sale['date']
                        : DateTime.parse(sale['date'].toString()),
                    currency: currency,
                  );
                } else if (value == 'thermal58') {
                  await InvoicePrinter.getInstance.printThermalInvoice(
                    invoiceId: invoiceId,
                    customerName: sale['customerName'] ?? 'Walk-in Customer',
                    customerPhone: (sale['phone'] ?? '').toString(),
                    items: invoiceItems,
                    grandTotal: grandTotal,
                    paymentMethod: paymentMethod,
                    invoiceDate: sale['date'] is DateTime
                        ? sale['date']
                        : DateTime.parse(sale['date'].toString()),
                    currency: currency,
                    is80mm: false,
                  );
                } else if (value == 'thermal80') {
                  await InvoicePrinter.getInstance.printThermalInvoice(
                    invoiceId: invoiceId,
                    customerName: sale['customerName'] ?? 'Walk-in Customer',
                    customerPhone: (sale['phone'] ?? '').toString(),
                    items: invoiceItems,
                    grandTotal: grandTotal,
                    paymentMethod: paymentMethod,
                    invoiceDate: sale['date'] is DateTime
                        ? sale['date']
                        : DateTime.parse(sale['date'].toString()),
                    currency: currency,
                    is80mm: true,
                  );
                }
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
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'a4',
                child: Row(
                  children: [
                    Icon(Icons.description, size: 18),
                    SizedBox(width: 8),
                    Text('A4 Paper'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'thermal58',
                child: Row(
                  children: [
                    Icon(Icons.receipt_long, size: 18),
                    SizedBox(width: 8),
                    Text('Thermal 58mm'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'thermal80',
                child: Row(
                  children: [
                    Icon(Icons.receipt, size: 18),
                    SizedBox(width: 8),
                    Text('Thermal 80mm'),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.deepOrange,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.print, size: 18, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Print', style: TextStyle(color: Colors.white)),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_drop_down, size: 18, color: Colors.white),
                ],
              ),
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
                          // Add to damage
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
