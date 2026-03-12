import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/bcloth.dart' as clothdb;
import 'package:client/backend/bcash.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/home/pvendergrey.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class Pvendor extends StatefulWidget {
  final String uid;
  final String name;
  const Pvendor({super.key, required this.uid, required this.name});

  @override
  State<Pvendor> createState() => _PvendorState();
}

class _PvendorState extends State<Pvendor> {
  PurchasingVendorList purchasingVendorList =
      PurchasingVendorList.getInstance();
  clothdb.Cloth clothDB = clothdb.Cloth.getInstance;
  CashDB cashDB = CashDB.getInstance;
  CreditDB creditDB = CreditDB.getInstance;

  List<Map<String, String>> clothTypes = [];
  List<Map<String, dynamic>> stockList = [];
  List<Map<String, dynamic>> filteredStockList = [];
  final TextEditingController _searchController = TextEditingController();
  final String currency = "PKR";

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    load();
    loadClothTypes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterStock(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredStockList = List.from(stockList);
      } else {
        filteredStockList = stockList.where((item) {
          final type = (item['type'] ?? '').toString().toLowerCase();
          final suid = (item['suid'] ?? '').toString().toLowerCase();
          final condition = (item['condition'] ?? '').toString().toLowerCase();
          final searchLower = query.toLowerCase();
          return type.contains(searchLower) ||
              suid.contains(searchLower) ||
              condition.contains(searchLower);
        }).toList();
      }
    });
  }

  void load() async {
    await purchasingVendorList.getPurchasingVendorListDB(widget.uid);
    List<Map<String, dynamic>> res = await purchasingVendorList.getStockList(
      widget.uid,
    );
    setState(() {
      stockList = res;
      filteredStockList = List.from(res);
    });
  }

  void loadClothTypes() async {
    List<Map<String, dynamic>> res = await clothDB.Showcloth();
    setState(() {
      clothTypes = res
          .where((c) => c['status'] == 'active')
          .map((c) => {'name': c['name'] as String, 'uid': c['uid'] as String})
          .toList();
    });
  }

  void _showAddStockDialog() async {
    final priceCtrl = TextEditingController();
    final meterCtrl = TextEditingController();
    final biltiCtrl = TextEditingController(text: '0'); // Bilti/transport cost
    final conditionCtrl = TextEditingController(text: 'Grey');
    String? selectedType;
    double totalPrice = 0;
    double clothTotal = 0;

    // Get auto-generated SUID
    String suid = await purchasingVendorList.getNextSUID(widget.uid);
    String displaySuid = '#${int.parse(suid)}';

    // Get current date and time
    String currentDateTime = DateFormat(
      'yyyy-MM-dd hh:mm a',
    ).format(DateTime.now());

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void calculateTotal() {
            double price = double.tryParse(priceCtrl.text) ?? 0;
            double meter = double.tryParse(meterCtrl.text) ?? 0;
            double bilti = double.tryParse(biltiCtrl.text) ?? 0;
            setDialogState(() {
              clothTotal = price * meter;
              totalPrice = clothTotal + bilti;
            });
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Add Stock'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Auto-filled Name (read-only)
                  TextField(
                    controller: TextEditingController(text: widget.name),
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Vendor Name',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Auto-filled UID (read-only)
                  TextField(
                    controller: TextEditingController(text: widget.uid),
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Vendor UID',
                      prefixIcon: Icon(Icons.tag),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Auto-generated SUID (read-only)
                  TextField(
                    controller: TextEditingController(text: displaySuid),
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Stock UID (Auto)',
                      prefixIcon: Icon(Icons.qr_code),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Date & Time (read-only)
                  TextField(
                    controller: TextEditingController(text: currentDateTime),
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Date & Time',
                      prefixIcon: Icon(Icons.calendar_today),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Type dropdown fetched from cloth - now searchable
                  InkWell(
                    onTap: () async {
                      final result = await showDialog<String>(
                        context: context,
                        builder: (dialogContext) {
                          List<Map<String, String>> filteredTypes = List.from(
                            clothTypes,
                          );
                          TextEditingController searchCtrl =
                              TextEditingController();
                          return StatefulBuilder(
                            builder: (ctx, setDialogState) {
                              return AlertDialog(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                title: const Text('Select Cloth Type'),
                                content: SizedBox(
                                  width: double.maxFinite,
                                  height: 350,
                                  child: Column(
                                    children: [
                                      TextField(
                                        controller: searchCtrl,
                                        autofocus: true,
                                        onChanged: (query) {
                                          setDialogState(() {
                                            filteredTypes = clothTypes
                                                .where(
                                                  (c) => c['name']!
                                                      .toLowerCase()
                                                      .contains(
                                                        query.toLowerCase(),
                                                      ),
                                                )
                                                .toList();
                                          });
                                        },
                                        decoration: InputDecoration(
                                          hintText: 'Search cloth type...',
                                          prefixIcon: const Icon(Icons.search),
                                          filled: true,
                                          fillColor: Colors.grey[200],
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Expanded(
                                        child: filteredTypes.isEmpty
                                            ? const Center(
                                                child: Text(
                                                  'No cloth types found',
                                                  style: TextStyle(
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              )
                                            : ListView.builder(
                                                itemCount: filteredTypes.length,
                                                itemBuilder: (ctx, i) {
                                                  final cloth =
                                                      filteredTypes[i];
                                                  return ListTile(
                                                    leading: CircleAvatar(
                                                      backgroundColor:
                                                          Colors.indigo[100],
                                                      child: const Icon(
                                                        Icons.checkroom,
                                                        color: Colors.indigo,
                                                      ),
                                                    ),
                                                    title: Text(
                                                      cloth['name']!,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    onTap: () {
                                                      Navigator.pop(
                                                        dialogContext,
                                                        cloth['name'],
                                                      );
                                                    },
                                                  );
                                                },
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: const Text('Cancel'),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      );
                      if (result != null) {
                        setDialogState(() {
                          selectedType = result;
                        });
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Cloth Type',
                        prefixIcon: Icon(Icons.category),
                        border: OutlineInputBorder(),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            selectedType ?? 'Select cloth type...',
                            style: TextStyle(
                              color: selectedType == null
                                  ? Colors.grey
                                  : Colors.black,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Condition (editable text field with grey background)
                  TextField(
                    controller: conditionCtrl,
                    decoration: InputDecoration(
                      labelText: 'Condition',
                      prefixIcon: const Icon(Icons.check_circle_outline),
                      border: const OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.grey.shade300,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Price input
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Price (per meter)',
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => calculateTotal(),
                  ),
                  const SizedBox(height: 12),
                  // Meter input
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Meter',
                      prefixIcon: Icon(Icons.straighten),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => calculateTotal(),
                  ),
                  const SizedBox(height: 12),
                  // Bilti/Transport cost input
                  TextField(
                    controller: biltiCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Bilti Khata (Transport Cost)',
                      prefixIcon: const Icon(Icons.local_shipping),
                      border: const OutlineInputBorder(),
                      hintText: 'Transport/delivery charges',
                      filled: true,
                      fillColor: Colors.orange.shade50,
                    ),
                    onChanged: (_) => calculateTotal(),
                  ),
                  const SizedBox(height: 16),
                  // Cloth Total display
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Cloth Total:'),
                        Text(
                          '₹${clothTotal.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Total Price display (with bilti)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.indigo),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Grand Total:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '₹${totalPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                      ],
                    ),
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                onPressed: () async {
                  if (selectedType != null &&
                      priceCtrl.text.isNotEmpty &&
                      meterCtrl.text.isNotEmpty) {
                    Navigator.pop(context);

                    // Show payment method dialog
                    _showPaymentMethodDialog(
                      stockId: suid,
                      displaySuid: displaySuid,
                      vendorName: widget.name,
                      vendorUid: widget.uid,
                      clothType: selectedType!,
                      condition: conditionCtrl.text,
                      price: priceCtrl.text,
                      meter: meterCtrl.text,
                      bilti: biltiCtrl.text,
                      totalAmount: totalPrice,
                      datetime: currentDateTime,
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please fill all fields'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  }
                },
                child: const Text(
                  'Proceed to Payment',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- PAYMENT METHOD DIALOG FOR PURCHASES ---
  void _showPaymentMethodDialog({
    required String stockId,
    required String displaySuid,
    required String vendorName,
    required String vendorUid,
    required String clothType,
    required String condition,
    required String price,
    required String meter,
    required String bilti,
    required double totalAmount,
    required String datetime,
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
                    color: Colors.indigo.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.payment, color: Colors.indigo),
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
                      color: Colors.indigo.withOpacity(0.1),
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
                            color: Colors.indigo,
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
                    subtitle: 'Add to payables (udhaar)',
                    color: Colors.red,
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
                              color: Colors.red[50],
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
                                    color: Colors.red,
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
                  // First add the stock
                  Map<String, dynamic> result = await purchasingVendorList
                      .addStock(
                        uid: vendorUid,
                        name: vendorName,
                        price: price,
                        meter: meter,
                        type: clothType,
                        condition: condition,
                        datetime: datetime,
                        bilti: bilti,
                      );

                  if (!result['success']) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✗ Failed to add stock'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }

                  String description =
                      'Purchase: $clothType ${meter}m from $vendorName';

                  // Save cash portion (as expense)
                  if (cashAmount > 0) {
                    await cashDB.addCashTransaction(
                      type: 'expense',
                      source: 'purchase',
                      referenceId: stockId,
                      customerName: vendorName,
                      amount: cashAmount,
                      description: description,
                      category: 'Purchase',
                    );
                  }

                  // Save credit portion (as payable - we owe the vendor)
                  if (creditAmount > 0) {
                    await creditDB.addCreditEntry(
                      type: 'payable',
                      source: 'purchase',
                      referenceId: stockId,
                      customerId: vendorUid,
                      customerName: vendorName,
                      phone: '',
                      totalAmount: creditAmount,
                      description: description,
                    );
                  }

                  Navigator.pop(context);
                  load();

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Stock added ($displaySuid) - Cash: $currency${cashAmount.toStringAsFixed(0)}, Credit: $currency${creditAmount.toStringAsFixed(0)}',
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text('Confirm Purchase'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Vendor Details'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.indigo,
            child: TextField(
              controller: _searchController,
              onChanged: _filterStock,
              decoration: InputDecoration(
                hintText: 'Search by type, SUID, condition...',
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
                          _filterStock('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          // Stock list
          Expanded(
            child: filteredStockList.isEmpty
                ? Center(
                    child: Text(
                      stockList.isEmpty
                          ? 'No cloth here Add! The Cloth Purchased From ${widget.name}'
                          : 'No matching stock entries found.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredStockList.length,
                    itemBuilder: (context, index) {
                      final item = filteredStockList[index];
                      String suid = '#${int.parse(item['suid'] ?? '0')}';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            backgroundColor: Colors.indigo,
                            child: Text(
                              suid,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              String stockSuid = item['suid'] ?? '';
                              String stockType = item['type'] ?? '';

                              // Get count of related entries
                              int entryCount = await purchasingVendorList
                                  .getGreyStockEntryCount(
                                    widget.uid,
                                    stockSuid,
                                  );

                              // Show warning dialog
                              bool? confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Row(
                                    children: [
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        color: Colors.red,
                                      ),
                                      SizedBox(width: 10),
                                      Text('Delete Stock'),
                                    ],
                                  ),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Are you sure you want to delete "$stockType" (SUID: #${int.parse(stockSuid)})?',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      if (entryCount > 1)
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: Colors.red.shade200,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                '⚠️ Warning: This will also delete:',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.red,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                '• ${entryCount - 1} process entries',
                                              ),
                                              const Text(
                                                '• All dying/kari/print/shrink records',
                                              ),
                                            ],
                                          ),
                                        ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'This action cannot be undone!',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                      ),
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text(
                                        'Delete All',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                              );

                              if (confirm != true) return;

                              // Delete finished goods by SUID first
                              await purchasingVendorList
                                  .deleteFinishedGoodsBySuid(
                                    widget.uid,
                                    stockSuid,
                                  );

                              // Delete related credit and cash entries (referenceId = stockId)
                              await creditDB.deleteByReferenceId(stockSuid);
                              await cashDB.deleteByReferenceId(stockSuid);

                              // Delete grey stock and all related entries
                              bool success = await purchasingVendorList
                                  .deleteGreyStock(widget.uid, stockSuid);

                              if (success) {
                                load();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Stock $stockType and all related data removed',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Failed to remove stock'),
                                  ),
                                );
                              }
                            },
                          ),
                          title: Text(
                            item['type'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                'SUID: $suid',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.indigo,
                                ),
                              ),
                              Text(
                                'Price: ₹${item['price']} | Meter: ${item['meter']}',
                              ),
                              Text('Total: ₹${item['total']}'),
                              Text('Date: ${item['datetime']}'),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  item['condition'] ?? 'Grey',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                          isThreeLine: true,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => VenderGrey(
                                  suid: item['suid'] ?? '',
                                  vendorUid: widget.uid,
                                  name: item['type'] ?? '',
                                  maxMeter:
                                      double.tryParse(
                                        item['meter']?.toString() ?? '0',
                                      ) ??
                                      0,
                                  greyTotalPrice:
                                      double.tryParse(
                                        item['total']?.toString() ?? '0',
                                      ) ??
                                      0,
                                  uid: '',
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'returnStock',
            onPressed: () {
              // Return stock logic here
            },
            backgroundColor: Colors.orange,
            icon: const Icon(Icons.undo),
            label: const Text('Return Stock'),
          ),
          const SizedBox(width: 16),
          FloatingActionButton.extended(
            heroTag: 'addStock',
            onPressed: _showAddStockDialog,
            backgroundColor: Colors.indigo,
            icon: const Icon(Icons.add),
            label: const Text('Add Stock'),
          ),
        ],
      ),
    );
  }
}
