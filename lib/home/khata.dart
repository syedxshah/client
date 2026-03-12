import 'package:client/backend/bcash.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/backend/bcustomer.dart';
import 'package:client/backend/bcustomer_balance.dart';
import 'package:client/backend/backvender.dart';
import 'package:client/backend/bvendor_balance.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/breport_generator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class Khata extends StatefulWidget {
  Khata({super.key});

  @override
  State<Khata> createState() => _KhataState();
}

class _KhataState extends State<Khata> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String currency = "PKR";

  CashDB cashDB = CashDB.getInstance;
  CreditDB creditDB = CreditDB.getInstance;
  Customer customerDB = Customer.getInstance;
  CustomerBalanceDB customerBalanceDB = CustomerBalanceDB.getInstance;
  Vender venderDB = Vender.getInstance;
  VendorBalanceDB vendorBalanceDB = VendorBalanceDB.getInstance;
  PurchasingVendorList purchaseDB = PurchasingVendorList.getInstance();

  // Vendor and Customer lists for expense linking
  List<Map<String, dynamic>> vendorList = [];
  List<Map<String, dynamic>> customerList = [];

  // Credit data
  List<Map<String, dynamic>> creditList = [];
  List<Map<String, dynamic>> filteredCredits = [];
  final TextEditingController _creditSearchController = TextEditingController();
  double totalCredit = 0;
  double receivedAmount = 0;
  int pendingCount = 0;

  // Cash data
  List<Map<String, dynamic>> cashList = [];
  List<Map<String, dynamic>> filteredCash = [];
  final TextEditingController _cashSearchController = TextEditingController();
  double totalIncome = 0;
  double totalExpense = 0;
  double totalProcessingCost = 0;
  double balance = 0;

  // Date filter
  DateTime? creditStartDate;
  DateTime? creditEndDate;
  DateTime? cashStartDate;
  DateTime? cashEndDate;

  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => isLoading = true);

    // Load credit data
    List<Map<String, dynamic>> credits = await creditDB.getAllCreditEntries();
    double tReceivable = await creditDB.getTotalReceivable();
    double tPaid = 0;
    // Only count payments on receivable credits (customer payments to us)
    // Not payments on payable credits (our payments to vendors)
    for (var c in credits) {
      if (c['type'] == 'receivable') {
        tPaid += c['paidAmount'] ?? 0;
      }
    }
    int pending = await creditDB.getPendingCount();

    // Load cash data
    List<Map<String, dynamic>> cash = await cashDB.getAllCashTransactions();
    double tIncome = await cashDB.getTotalIncome();
    double tExpense = await cashDB.getTotalExpense();

    // Load processing entries (dying, kari, print, shrink)
    List<Map<String, dynamic>> processingEntries = await purchaseDB
        .getAllProcessingEntries();
    double tProcessingCost = await purchaseDB.getTotalProcessingCosts();

    // Load vendors and customers for expense linking
    List<Map<String, dynamic>> vendors = await venderDB.Showvender();
    List<Map<String, dynamic>> customers = await customerDB.Showcustomer();

    setState(() {
      vendorList = vendors;
      customerList = customers;

      creditList = credits
          .map(
            (c) => {
              'id': c['creditId'],
              'customerId': c['customerId'] ?? '',
              'customerName': c['customerName'],
              'phone': c['phone'] ?? '',
              'amount': c['totalAmount'],
              'paidAmount': c['paidAmount'],
              'description': c['description'] ?? '',
              'referenceId': c['referenceId'] ?? '',
              'date': DateTime.parse(c['date']),
              'dueDate': c['dueDate'] != null
                  ? DateTime.parse(c['dueDate'])
                  : DateTime.now().add(const Duration(days: 30)),
              'status': c['status'],
              'type': c['type'],
            },
          )
          .toList();
      filteredCredits = List.from(creditList);
      totalCredit = tReceivable;
      receivedAmount = tPaid;
      pendingCount = pending;

      // Map cash transactions
      List<Map<String, dynamic>> cashMapped = cash
          .map(
            (c) => {
              'id': c['transactionId'],
              'type': c['type'],
              'amount': c['amount'],
              'category': c['category'] ?? 'General',
              'description': c['description'] ?? '',
              'date': DateTime.parse(c['date']),
              'customerName': c['customerName'] ?? '',
              'source': c['source'] ?? '',
              'referenceId': c['referenceId'] ?? '',
            },
          )
          .toList();

      // Map processing entries
      List<Map<String, dynamic>> processingMapped = processingEntries
          .map(
            (p) => {
              'id': p['transactionId'],
              'type': 'expense',
              'amount': p['amount'],
              'category': p['category'] ?? 'Processing',
              'description': p['description'] ?? '',
              'date': DateTime.tryParse(p['date'].toString()) ?? DateTime.now(),
              'customerName': p['customerName'] ?? '',
              'source': 'processing',
              'referenceId': p['referenceId'] ?? '',
            },
          )
          .toList();

      // Merge and sort by date descending
      cashList = [...cashMapped, ...processingMapped];
      cashList.sort((a, b) {
        DateTime dateA = a['date'] is DateTime ? a['date'] : DateTime.now();
        DateTime dateB = b['date'] is DateTime ? b['date'] : DateTime.now();
        return dateB.compareTo(dateA);
      });

      filteredCash = List.from(cashList);
      totalIncome = tIncome;
      totalExpense = tExpense;
      totalProcessingCost = tProcessingCost;
      balance = tIncome - tExpense - tProcessingCost;

      isLoading = false;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _creditSearchController.dispose();
    _cashSearchController.dispose();
    super.dispose();
  }

  // --- CREDIT METHODS ---
  void _filterCredits(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredCredits = List.from(creditList);
      } else {
        filteredCredits = creditList
            .where(
              (c) =>
                  c['customerName'].toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  c['id'].toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList();
      }
    });
  }

  void _showAddCreditDialog() {
    final customerNameCtrl = TextEditingController();
    final customerPhoneCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final descriptionCtrl = TextEditingController();
    DateTime dueDate = DateTime.now().add(const Duration(days: 30));
    String? selectedCustomerId;
    bool useExistingCustomer = true;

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
                    color: Colors.teal.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.credit_card, color: Colors.teal),
                ),
                const SizedBox(width: 12),
                const Text('New Credit Entry'),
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
                    // Toggle between existing and new customer
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setDialogState(() {
                              useExistingCustomer = true;
                              customerNameCtrl.clear();
                              customerPhoneCtrl.clear();
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: useExistingCustomer
                                    ? Colors.teal.withOpacity(0.1)
                                    : Colors.grey[100],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: useExistingCustomer
                                      ? Colors.teal
                                      : Colors.grey[300]!,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Existing Customer',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: useExistingCustomer
                                        ? Colors.teal
                                        : Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setDialogState(() {
                              useExistingCustomer = false;
                              selectedCustomerId = null;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !useExistingCustomer
                                    ? Colors.teal.withOpacity(0.1)
                                    : Colors.grey[100],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: !useExistingCustomer
                                      ? Colors.teal
                                      : Colors.grey[300]!,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'New Customer',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: !useExistingCustomer
                                        ? Colors.teal
                                        : Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (useExistingCustomer) ...[
                      // Dropdown for existing customers
                      DropdownButtonFormField<String>(
                        decoration: InputDecoration(
                          labelText: 'Select Customer',
                          prefixIcon: const Icon(
                            Icons.person_outline,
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
                        value: selectedCustomerId,
                        items: customerList.map((customer) {
                          return DropdownMenuItem<String>(
                            value: customer['uid'],
                            child: Text(customer['name']),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedCustomerId = value;
                            if (value != null) {
                              var customer = customerList.firstWhere(
                                (c) => c['uid'] == value,
                                orElse: () => {},
                              );
                              customerNameCtrl.text = customer['name'] ?? '';
                              customerPhoneCtrl.text = customer['phone'] ?? '';
                            }
                          });
                        },
                      ),
                    ] else ...[
                      // Text fields for new customer
                      TextField(
                        controller: customerNameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Customer Name',
                          prefixIcon: const Icon(
                            Icons.person_outline,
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
                      const SizedBox(height: 10),
                      TextField(
                        controller: customerPhoneCtrl,
                        keyboardType: TextInputType.phone,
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
                    ],
                    const SizedBox(height: 20),
                    const Text(
                      'CREDIT DETAILS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Credit Amount ($currency)',
                        prefixIcon: const Icon(Icons.attach_money, size: 20),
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
                      controller: descriptionCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Description (optional)',
                        prefixIcon: const Icon(Icons.notes, size: 20),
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
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: dueDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (picked != null)
                          setDialogState(() => dueDate = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[400]!),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today,
                              size: 20,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Due Date: ${DateFormat('dd MMM yyyy').format(dueDate)}',
                              style: const TextStyle(fontSize: 15),
                            ),
                          ],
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
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  String customerName = customerNameCtrl.text;
                  if (useExistingCustomer && selectedCustomerId != null) {
                    var customer = customerList.firstWhere(
                      (c) => c['uid'] == selectedCustomerId,
                      orElse: () => {},
                    );
                    customerName = customer['name'] ?? '';
                  }

                  if (customerName.isNotEmpty && amountCtrl.text.isNotEmpty) {
                    double amount = double.tryParse(amountCtrl.text) ?? 0;

                    // Save to database with customer ID
                    await creditDB.addCreditEntry(
                      type: 'receivable',
                      source: 'manual',
                      referenceId: '',
                      customerId: selectedCustomerId ?? '',
                      customerName: customerName,
                      phone: customerPhoneCtrl.text,
                      totalAmount: amount,
                      description: descriptionCtrl.text,
                      dueDate: dueDate,
                    );

                    // Reload data
                    await _loadData();

                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('✓ Credit entry added'),
                        backgroundColor: Colors.green[600],
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Add Credit'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showCreditDetails(Map<String, dynamic> credit) async {
    final paymentCtrl = TextEditingController();
    double remaining =
        (credit['amount'] as double) - (credit['paidAmount'] as double);

    // Get customer balance if customerId exists
    String? customerId = credit['customerId']?.toString();
    if (customerId == null || customerId.isEmpty) {
      // Try to find customer ID from customerList by name
      for (var c in customerList) {
        if (c['name'] == credit['customerName']) {
          customerId = c['uid'];
          break;
        }
      }
    }

    double customerBalance = 0.0;
    if (customerId != null && customerId.isNotEmpty) {
      customerBalance = await customerBalanceDB.getCustomerBalance(customerId);
    }

    // Track if using advance
    bool useAdvance = customerBalance > 0;
    double advanceToApply = 0.0;
    if (customerBalance > 0) {
      advanceToApply = customerBalance >= remaining
          ? remaining
          : customerBalance;
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          // Calculate effective remaining after advance
          double effectiveRemaining = useAdvance
              ? (remaining - advanceToApply).clamp(0, double.infinity)
              : remaining;

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(credit['id'], style: const TextStyle(fontSize: 18)),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: credit['status'] == 'paid'
                        ? Colors.green[100]
                        : Colors.orange[100],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    credit['status'].toString().toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: credit['status'] == 'paid'
                          ? Colors.green[800]
                          : Colors.orange[800],
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 350,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Credit ID - copyable
                  _buildDetailRow(
                    Icons.tag,
                    'Credit ID',
                    credit['id'],
                    copyable: true,
                  ),
                  // Invoice/Reference ID - copyable
                  if (credit['referenceId']?.toString().isNotEmpty ?? false)
                    _buildDetailRow(
                      Icons.receipt_long,
                      'Invoice ID',
                      credit['referenceId'],
                      copyable: true,
                    ),
                  // Customer ID - copyable
                  if (credit['customerId']?.toString().isNotEmpty ?? false)
                    _buildDetailRow(
                      Icons.badge_outlined,
                      'Customer ID',
                      credit['customerId'],
                      copyable: true,
                    ),
                  _buildDetailRow(
                    Icons.person_outline,
                    'Customer',
                    credit['customerName'],
                  ),
                  if (credit['phone'].toString().isNotEmpty)
                    _buildDetailRow(
                      Icons.phone_outlined,
                      'Phone',
                      credit['phone'],
                    ),
                  _buildDetailRow(
                    Icons.calendar_today_outlined,
                    'Date',
                    DateFormat('dd MMM yyyy').format(credit['date']),
                  ),
                  _buildDetailRow(
                    Icons.event,
                    'Due Date',
                    DateFormat('dd MMM yyyy').format(credit['dueDate']),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Amount'),
                      Text(
                        '$currency ${credit['amount'].toStringAsFixed(0)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Paid Amount'),
                      Text(
                        '$currency ${credit['paidAmount'].toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'REMAINING',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '$currency ${remaining.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.teal,
                        ),
                      ),
                    ],
                  ),
                  // Customer Advance Section
                  if (customerBalance > 0 && credit['status'] != 'paid') ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.account_balance_wallet,
                                    size: 18,
                                    color: Colors.green[700],
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Customer Advance',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green[700],
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '+$currency ${customerBalance.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[700],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Checkbox(
                                value: useAdvance,
                                onChanged: (val) {
                                  setDialogState(() {
                                    useAdvance = val ?? false;
                                  });
                                },
                                activeColor: Colors.green,
                              ),
                              Expanded(
                                child: Text(
                                  'Use advance ($currency${advanceToApply.toStringAsFixed(0)}) to clear credit',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                          if (useAdvance) ...[
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Amount to Pay (Cash)'),
                                Text(
                                  '$currency ${effectiveRemaining.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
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
                  if (credit['status'] != 'paid') ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const Text(
                      'RECORD PAYMENT',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: paymentCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: useAdvance && effectiveRemaining == 0
                            ? 'Extra Cash (optional)'
                            : 'Cash Payment Amount',
                        hintText: useAdvance && effectiveRemaining > 0
                            ? 'Pay $currency${effectiveRemaining.toStringAsFixed(0)} or more'
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => _showDeleteCreditConfirmation(credit),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              if (credit['status'] != 'paid')
                ElevatedButton(
                  onPressed: () async {
                    double cashPayment = double.tryParse(paymentCtrl.text) ?? 0;
                    double currentRemaining =
                        (credit['amount'] as double) -
                        (credit['paidAmount'] as double);

                    // Calculate total payment (cash + advance if used)
                    double advanceUsed = useAdvance ? advanceToApply : 0;
                    double totalPayment = cashPayment + advanceUsed;

                    // Need either cash or advance to proceed
                    if (totalPayment <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Enter payment amount or use advance'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }

                    // Calculate amounts
                    double creditCleared = totalPayment > currentRemaining
                        ? currentRemaining
                        : totalPayment;
                    double excessPayment = totalPayment > currentRemaining
                        ? totalPayment - currentRemaining
                        : 0;

                    // Record payment against credit
                    await creditDB.recordPayment(credit['id'], creditCleared);

                    // Build description showing full breakdown
                    String description = '';
                    if (advanceUsed > 0 && cashPayment > 0) {
                      description =
                          'Credit cleared $currency${creditCleared.toStringAsFixed(0)} (Advance: $currency${advanceUsed.toStringAsFixed(0)} + Cash: $currency${cashPayment.toStringAsFixed(0)}) - ${credit['customerName']}';
                    } else if (advanceUsed > 0 && cashPayment == 0) {
                      description =
                          'Credit cleared $currency${creditCleared.toStringAsFixed(0)} using advance - ${credit['customerName']}';
                    } else {
                      description =
                          'Credit payment $currency${creditCleared.toStringAsFixed(0)} from ${credit['customerName']}';
                    }

                    if (excessPayment > 0) {
                      description +=
                          ' (+$currency${excessPayment.toStringAsFixed(0)} advance)';
                    }

                    // Check if this is a payable (we pay vendor) or receivable (customer pays us)
                    bool isPayable = credit['type'] == 'payable';

                    // Record cash transaction with correct type
                    // For payable: expense (we pay out)
                    // For receivable: income (we receive)
                    await cashDB.addCashTransaction(
                      type: isPayable ? 'expense' : 'income',
                      source: isPayable ? 'vendor_payment' : 'credit_payment',
                      referenceId: credit['id'],
                      customerName: credit['customerName'],
                      amount: cashPayment, // Actual cash paid/received
                      description: description,
                      category: isPayable
                          ? 'Vendor Payment'
                          : 'Credit Collection',
                    );

                    // Deduct advance from customer balance if used
                    if (advanceUsed > 0 &&
                        customerId != null &&
                        customerId.isNotEmpty) {
                      await customerBalanceDB.recordSaleTransaction(
                        customerId: customerId,
                        customerName: credit['customerName'],
                        billAmount: advanceUsed,
                        paidAmount: 0, // Deduct from balance
                        referenceId: credit['id'],
                        description:
                            'Used advance to clear credit ${credit['id']}',
                      );
                    }

                    // If excess cash payment, add to customer balance as advance
                    if (excessPayment > 0 && cashPayment > 0) {
                      double cashExcess =
                          excessPayment; // Only cash excess becomes new advance
                      if (cashExcess > 0 &&
                          customerId != null &&
                          customerId.isNotEmpty) {
                        await customerBalanceDB.recordPayment(
                          customerId: customerId,
                          customerName: credit['customerName'],
                          paymentAmount: cashExcess,
                          description:
                              'Advance payment (overpaid on ${credit['id']})',
                        );
                      }
                    }

                    // Reload data
                    await _loadData();

                    Navigator.pop(context);

                    // Build success message
                    String successMsg = '';
                    if (advanceUsed > 0 && cashPayment > 0) {
                      successMsg =
                          '✓ Credit cleared! (Advance: $currency${advanceUsed.toStringAsFixed(0)}, Cash: $currency${cashPayment.toStringAsFixed(0)})';
                    } else if (advanceUsed > 0 && cashPayment == 0) {
                      successMsg =
                          '✓ Credit cleared using advance ($currency${advanceUsed.toStringAsFixed(0)})';
                    } else {
                      successMsg =
                          '✓ Payment of $currency${cashPayment.toStringAsFixed(0)} recorded';
                    }

                    if (excessPayment > 0) {
                      successMsg +=
                          ' - Extra $currency${excessPayment.toStringAsFixed(0)} added to balance';
                    }

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(successMsg),
                        backgroundColor: Colors.green[600],
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Record Payment'),
                ),
            ],
          );
        },
      ),
    );
  }

  // --- CASH METHODS ---
  void _filterCash(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredCash = List.from(cashList);
      } else {
        filteredCash = cashList
            .where(
              (c) =>
                  c['description'].toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  c['id'].toString().toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList();
      }
    });
  }

  // --- DATE FILTER & DOWNLOAD METHODS ---
  Future<void> _selectCreditDateRange() async {
    DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: creditStartDate != null && creditEndDate != null
          ? DateTimeRange(start: creditStartDate!, end: creditEndDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        creditStartDate = picked.start;
        creditEndDate = picked.end;
        _applyDateFilterToCredits();
      });
    }
  }

  void _applyDateFilterToCredits() {
    List<Map<String, dynamic>> result = List.from(creditList);

    if (creditStartDate != null) {
      result = result.where((c) {
        DateTime date = c['date'] is DateTime
            ? c['date']
            : DateTime.tryParse(c['date'].toString()) ?? DateTime.now();
        return date.isAfter(creditStartDate!.subtract(const Duration(days: 1)));
      }).toList();
    }

    if (creditEndDate != null) {
      result = result.where((c) {
        DateTime date = c['date'] is DateTime
            ? c['date']
            : DateTime.tryParse(c['date'].toString()) ?? DateTime.now();
        return date.isBefore(creditEndDate!.add(const Duration(days: 1)));
      }).toList();
    }

    setState(() {
      filteredCredits = result;
    });
  }

  void _clearCreditDateFilter() {
    setState(() {
      creditStartDate = null;
      creditEndDate = null;
      filteredCredits = List.from(creditList);
    });
  }

  Future<void> _downloadCreditReport() async {
    if (creditStartDate == null || creditEndDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a date range first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      // Calculate totals for filtered data
      double total = 0;
      double received = 0;
      int pending = 0;
      for (var c in filteredCredits) {
        if (c['type'] == 'receivable') {
          total += (c['amount'] as num?)?.toDouble() ?? 0;
          received += (c['paidAmount'] as num?)?.toDouble() ?? 0;
        }
        if (c['status'] == 'pending') pending++;
      }

      await ReportGenerator.getInstance.generateCreditReport(
        credits: filteredCredits,
        startDate: creditStartDate!,
        endDate: creditEndDate!,
        totalCredit: total,
        receivedAmount: received,
        pendingCount: pending,
        currency: currency,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _selectCashDateRange() async {
    DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: cashStartDate != null && cashEndDate != null
          ? DateTimeRange(start: cashStartDate!, end: cashEndDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        cashStartDate = picked.start;
        cashEndDate = picked.end;
        _applyDateFilterToCash();
      });
    }
  }

  void _applyDateFilterToCash() {
    List<Map<String, dynamic>> result = List.from(cashList);

    if (cashStartDate != null) {
      result = result.where((c) {
        DateTime date = c['date'] is DateTime
            ? c['date']
            : DateTime.tryParse(c['date'].toString()) ?? DateTime.now();
        return date.isAfter(cashStartDate!.subtract(const Duration(days: 1)));
      }).toList();
    }

    if (cashEndDate != null) {
      result = result.where((c) {
        DateTime date = c['date'] is DateTime
            ? c['date']
            : DateTime.tryParse(c['date'].toString()) ?? DateTime.now();
        return date.isBefore(cashEndDate!.add(const Duration(days: 1)));
      }).toList();
    }

    setState(() {
      filteredCash = result;
    });
  }

  void _clearCashDateFilter() {
    setState(() {
      cashStartDate = null;
      cashEndDate = null;
      filteredCash = List.from(cashList);
    });
  }

  Future<void> _downloadCashReport() async {
    if (cashStartDate == null || cashEndDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a date range first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      // Calculate totals for filtered data
      double income = 0;
      double expense = 0;
      for (var c in filteredCash) {
        double amount = (c['amount'] as num?)?.toDouble() ?? 0;
        if (c['type'] == 'income') {
          income += amount;
        } else {
          expense += amount;
        }
      }

      await ReportGenerator.getInstance.generateCashReport(
        cashEntries: filteredCash,
        startDate: cashStartDate!,
        endDate: cashEndDate!,
        totalIncome: income,
        totalExpense: expense,
        balance: income - expense,
        currency: currency,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAddCashDialog() {
    final amountCtrl = TextEditingController();
    final descriptionCtrl = TextEditingController();
    final categoryCtrl = TextEditingController();
    bool entryType = true;
    String? selectedLinkType; // 'vendor' or 'customer' or null
    Map<String, dynamic>? selectedEntity; // Selected vendor or customer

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
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.payments, color: Colors.green),
                ),
                const SizedBox(width: 12),
                const Text('Cash Entry'),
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
                      'ENTRY TYPE',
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
                            onTap: () => setDialogState(() {
                              entryType = true;
                              selectedLinkType = null;
                              selectedEntity = null;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: entryType
                                    ? Colors.green
                                    : Colors.grey[200],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_downward,
                                    size: 18,
                                    color: entryType
                                        ? Colors.white
                                        : Colors.grey[600],
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Income (IN)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: entryType
                                          ? Colors.white
                                          : Colors.grey[600],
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
                            onTap: () =>
                                setDialogState(() => entryType = false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: !entryType
                                    ? Colors.red
                                    : Colors.grey[200],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_upward,
                                    size: 18,
                                    color: !entryType
                                        ? Colors.white
                                        : Colors.grey[600],
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Expense (OUT)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: !entryType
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
                    // Show link to vendor/customer option for expenses
                    if (!entryType) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'LINK TO (OPTIONAL)',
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
                              onTap: () => setDialogState(() {
                                selectedLinkType = selectedLinkType == 'vendor'
                                    ? null
                                    : 'vendor';
                                selectedEntity = null;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selectedLinkType == 'vendor'
                                      ? Colors.orange
                                      : Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.store,
                                      size: 18,
                                      color: selectedLinkType == 'vendor'
                                          ? Colors.white
                                          : Colors.grey[600],
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Vendor',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: selectedLinkType == 'vendor'
                                            ? Colors.white
                                            : Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () => setDialogState(() {
                                selectedLinkType =
                                    selectedLinkType == 'customer'
                                    ? null
                                    : 'customer';
                                selectedEntity = null;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selectedLinkType == 'customer'
                                      ? Colors.blue
                                      : Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.person,
                                      size: 18,
                                      color: selectedLinkType == 'customer'
                                          ? Colors.white
                                          : Colors.grey[600],
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Customer',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: selectedLinkType == 'customer'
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
                      // Show vendor dropdown if vendor is selected
                      if (selectedLinkType == 'vendor' &&
                          vendorList.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<Map<String, dynamic>>(
                          value: selectedEntity,
                          decoration: InputDecoration(
                            labelText: 'Select Vendor',
                            prefixIcon: const Icon(Icons.store, size: 20),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: vendorList.map((v) {
                            return DropdownMenuItem(
                              value: v,
                              child: Text(v['name'] ?? 'Unknown'),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setDialogState(() => selectedEntity = val),
                        ),
                      ],
                      // Show customer dropdown if customer is selected
                      if (selectedLinkType == 'customer' &&
                          customerList.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<Map<String, dynamic>>(
                          value: selectedEntity,
                          decoration: InputDecoration(
                            labelText: 'Select Customer',
                            prefixIcon: const Icon(Icons.person, size: 20),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: customerList.map((c) {
                            return DropdownMenuItem(
                              value: c,
                              child: Text(c['name'] ?? 'Unknown'),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setDialogState(() => selectedEntity = val),
                        ),
                      ],
                      if (selectedLinkType != null && selectedEntity != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange[200]!),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: Colors.orange[700],
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'This will update ${selectedLinkType == 'vendor' ? 'vendor' : 'customer'} balance',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange[800],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 20),
                    const Text(
                      'DETAILS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Amount ($currency)',
                        prefixIcon: const Icon(Icons.attach_money, size: 20),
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
                      controller: categoryCtrl,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        prefixIcon: const Icon(Icons.category, size: 20),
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
                      controller: descriptionCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        prefixIcon: const Icon(Icons.notes, size: 20),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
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
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (amountCtrl.text.isNotEmpty &&
                      descriptionCtrl.text.isNotEmpty) {
                    double amount = double.tryParse(amountCtrl.text) ?? 0;

                    String entityName = '';
                    String entityId = '';

                    // If expense is linked to vendor/customer, update their balance
                    if (!entryType &&
                        selectedLinkType != null &&
                        selectedEntity != null) {
                      if (selectedLinkType == 'vendor') {
                        entityId = selectedEntity!['uid']?.toString() ?? '';
                        entityName = selectedEntity!['name']?.toString() ?? '';
                        // Record payment to vendor
                        await vendorBalanceDB.recordPayment(
                          vendorId: entityId,
                          vendorName: entityName,
                          paymentAmount: amount,
                          description:
                              'Expense payment: ${descriptionCtrl.text}',
                        );
                      } else if (selectedLinkType == 'customer') {
                        entityId = selectedEntity!['uid']?.toString() ?? '';
                        entityName = selectedEntity!['name']?.toString() ?? '';
                        // Record payment to customer (adjust balance)
                        await customerBalanceDB.recordPayment(
                          customerId: entityId,
                          customerName: entityName,
                          paymentAmount:
                              -amount, // Negative as we're paying out
                          description:
                              'Expense payment: ${descriptionCtrl.text}',
                        );
                      }
                    }

                    // Save to database
                    await cashDB.addCashTransaction(
                      type: entryType ? 'income' : 'expense',
                      source: selectedLinkType ?? 'manual',
                      customerName: entityName,
                      amount: amount,
                      description: descriptionCtrl.text,
                      category: categoryCtrl.text.isEmpty
                          ? (entryType ? 'Sales' : 'General')
                          : categoryCtrl.text,
                      referenceId: entityId,
                    );

                    // Reload data
                    await _loadData();

                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '✓ ${entryType ? "Income (IN)" : "Expense (OUT)"} recorded${entityName.isNotEmpty ? " - $entityName balance updated" : ""}',
                        ),
                        backgroundColor: Colors.green[600],
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Save Entry'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteCreditConfirmation(Map<String, dynamic> credit) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_outline, color: Colors.red),
            ),
            const SizedBox(width: 12),
            const Text('Delete Credit'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete this credit entry for "${credit['customerName']}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await creditDB.deleteCreditEntry(credit['id']);
              await _loadData();
              Navigator.pop(context); // Close confirmation dialog
              Navigator.pop(context); // Close details dialog
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Credit entry deleted'),
                  backgroundColor: Colors.red[600],
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showCashDetails(Map<String, dynamic> cash) {
    bool isIncome = cash['type'] == 'income';
    String referenceId = cash['referenceId']?.toString() ?? '';
    String customerName = cash['customerName']?.toString() ?? '';
    String source = cash['source']?.toString() ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isIncome
                    ? Colors.green.withOpacity(0.1)
                    : Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                color: isIncome ? Colors.green : Colors.red,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isIncome ? 'Income Details' : 'Expense Details',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 350,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Transaction ID
              _buildCashDetailRow(
                Icons.tag,
                'Transaction ID',
                cash['id'] ?? '',
                copyable: true,
              ),
              // Reference/Invoice ID (if exists)
              if (referenceId.isNotEmpty)
                _buildCashDetailRow(
                  Icons.receipt_long,
                  'Invoice/Reference ID',
                  referenceId,
                  copyable: true,
                ),
              // Customer Name (if exists)
              if (customerName.isNotEmpty)
                _buildCashDetailRow(
                  Icons.person_outline,
                  'Customer/Vendor',
                  customerName,
                  copyable: false,
                ),
              // Description
              _buildCashDetailRow(
                Icons.description_outlined,
                'Description',
                cash['description'] ?? '',
                copyable: false,
              ),
              // Category
              _buildCashDetailRow(
                Icons.category_outlined,
                'Category',
                cash['category'] ?? 'General',
                copyable: false,
              ),
              // Source
              if (source.isNotEmpty)
                _buildCashDetailRow(
                  Icons.source_outlined,
                  'Source',
                  source,
                  copyable: false,
                ),
              // Date
              _buildCashDetailRow(
                Icons.calendar_today_outlined,
                'Date',
                DateFormat('dd MMM yyyy, hh:mm a').format(cash['date']),
                copyable: false,
              ),
              const SizedBox(height: 16),
              const Divider(),
              // Amount
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'AMOUNT',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${isIncome ? "+" : "-"}$currency ${cash['amount'].toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      color: isIncome ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _showDeleteCashConfirmation(cash),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              foregroundColor: Colors.white,
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildCashDetailRow(
    IconData icon,
    String label,
    String value, {
    bool copyable = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        value.isEmpty ? '-' : value,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (copyable && value.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.copy, size: 16),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        color: Colors.grey[600],
                        tooltip: 'Copy',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: value));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('$label copied!'),
                              duration: const Duration(seconds: 1),
                              backgroundColor: Colors.teal,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteCashConfirmation(Map<String, dynamic> cash) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_outline, color: Colors.red),
            ),
            const SizedBox(width: 12),
            const Text('Delete Transaction'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${cash['description']}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await cashDB.deleteCashTransaction(cash['id']);
              await _loadData();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Transaction deleted'),
                  backgroundColor: Colors.red[600],
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showClearAllCreditConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_sweep, color: Colors.red),
            ),
            const SizedBox(width: 12),
            const Text('Clear All Credits'),
          ],
        ),
        content: const Text(
          'Are you sure you want to delete ALL credit entries? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await creditDB.clearAllCreditEntries();
              await _loadData();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('All credit entries cleared'),
                  backgroundColor: Colors.red[600],
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  void _showClearAllCashConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_sweep, color: Colors.red),
            ),
            const SizedBox(width: 12),
            const Text('Clear All Cash'),
          ],
        ),
        content: const Text(
          'Are you sure you want to delete ALL cash transactions? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await cashDB.clearAllCashTransactions();
              await _loadData();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('All cash transactions cleared'),
                  backgroundColor: Colors.red[600],
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value, {
    bool copyable = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(color: Colors.grey)),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    value.isEmpty ? '-' : value,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
                if (copyable && value.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.copy, size: 16),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    color: Colors.grey[600],
                    tooltip: 'Copy',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: value));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('$label copied!'),
                          duration: const Duration(seconds: 1),
                          backgroundColor: Colors.teal,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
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

  // --- CREDIT TAB ---
  Widget _buildCreditTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.blue,
          child: Column(
            children: [
              TextField(
                controller: _creditSearchController,
                onChanged: _filterCredits,
                decoration: InputDecoration(
                  hintText: 'Search by customer or ID...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: _creditSearchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _creditSearchController.clear();
                            _filterCredits('');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              // Date filter row
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _selectCreditDateRange,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.date_range,
                              size: 20,
                              color: Colors.blue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                creditStartDate != null && creditEndDate != null
                                    ? '${DateFormat('dd/MM/yy').format(creditStartDate!)} - ${DateFormat('dd/MM/yy').format(creditEndDate!)}'
                                    : 'Select Date Range',
                                style: TextStyle(
                                  color: creditStartDate != null
                                      ? Colors.black
                                      : Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (creditStartDate != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _downloadCreditReport,
                      icon: const Icon(Icons.download, color: Colors.white),
                      tooltip: 'Download Report',
                    ),
                    IconButton(
                      onPressed: _clearCreditDateFilter,
                      icon: const Icon(Icons.clear, color: Colors.white),
                      tooltip: 'Clear Filter',
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _buildStatCard(
                'Total Credit',
                totalCredit,
                Colors.teal,
                Icons.credit_card,
              ),
              const SizedBox(width: 12),
              _buildStatCard(
                'Received',
                receivedAmount,
                Colors.green,
                Icons.check_circle,
              ),
              const SizedBox(width: 12),
              _buildStatCard(
                'Pending',
                pendingCount.toDouble(),
                Colors.orange,
                Icons.pending,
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
                'CREDIT ENTRIES',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              Text(
                '${filteredCredits.length} records',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.teal),
                )
              : filteredCredits.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.credit_card_off,
                        size: 64,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No credit entries',
                        style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap + to add a credit entry',
                        style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredCredits.length,
                  itemBuilder: (context, index) {
                    final credit = filteredCredits[index];
                    double remaining =
                        (credit['amount'] as double) -
                        (credit['paidAmount'] as double);
                    // Check if it's receivable (IN - we receive) or payable (OUT - we pay)
                    bool isReceivable = credit['type'] == 'receivable';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: InkWell(
                        onTap: () => _showCreditDetails(credit),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Stack(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isReceivable
                                          ? Colors.green.withOpacity(0.1)
                                          : Colors.red.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      isReceivable
                                          ? Icons.arrow_downward
                                          : Icons.arrow_upward,
                                      color: isReceivable
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isReceivable
                                            ? Colors.green
                                            : Colors.red,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isReceivable ? 'IN' : 'OUT',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      credit['customerName'],
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(
                                          credit['id'],
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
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
                                          DateFormat(
                                            'dd MMM',
                                          ).format(credit['date']),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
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
                                    '$currency ${remaining.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.green,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: credit['status'] == 'paid'
                                          ? Colors.green[100]
                                          : Colors.orange[100],
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      credit['status'] == 'paid'
                                          ? 'Paid'
                                          : 'Pending',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: credit['status'] == 'paid'
                                            ? Colors.green[800]
                                            : Colors.orange[800],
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
    );
  }

  // --- CASH TAB ---
  Widget _buildCashTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.blue,
          child: Column(
            children: [
              TextField(
                controller: _cashSearchController,
                onChanged: _filterCash,
                decoration: InputDecoration(
                  hintText: 'Search transactions...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: _cashSearchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _cashSearchController.clear();
                            _filterCash('');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              // Date filter row
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _selectCashDateRange,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.date_range,
                              size: 20,
                              color: Colors.blue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cashStartDate != null && cashEndDate != null
                                    ? '${DateFormat('dd/MM/yy').format(cashStartDate!)} - ${DateFormat('dd/MM/yy').format(cashEndDate!)}'
                                    : 'Select Date Range',
                                style: TextStyle(
                                  color: cashStartDate != null
                                      ? Colors.black
                                      : Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (cashStartDate != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _downloadCashReport,
                      icon: const Icon(Icons.download, color: Colors.white),
                      tooltip: 'Download Report',
                    ),
                    IconButton(
                      onPressed: _clearCashDateFilter,
                      icon: const Icon(Icons.clear, color: Colors.white),
                      tooltip: 'Clear Filter',
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _buildStatCard(
                'Income',
                totalIncome,
                Colors.green,
                Icons.arrow_downward,
              ),
              const SizedBox(width: 12),
              _buildStatCard(
                'Expense',
                totalExpense + totalProcessingCost,
                Colors.red,
                Icons.arrow_upward,
              ),
              const SizedBox(width: 12),
              _buildStatCard(
                'Balance',
                balance,
                balance >= 0 ? Colors.blue : Colors.red,
                Icons.account_balance_wallet,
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
                'TRANSACTIONS',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              Text(
                '${filteredCash.length} records',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.green),
                )
              : filteredCash.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 64,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No transactions',
                        style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap + to add a transaction',
                        style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredCash.length,
                  itemBuilder: (context, index) {
                    final cash = filteredCash[index];
                    bool isIncome = cash['type'] == 'income';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: InkWell(
                        onTap: () => _showCashDetails(cash),
                        onLongPress: () => _showDeleteCashConfirmation(cash),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Stack(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isIncome
                                          ? Colors.green.withOpacity(0.1)
                                          : Colors.red.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      isIncome
                                          ? Icons.arrow_downward
                                          : Icons.arrow_upward,
                                      color: isIncome
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isIncome
                                            ? Colors.green
                                            : Colors.red,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isIncome ? 'IN' : 'OUT',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cash['description'],
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey[200],
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            cash['category'],
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey[700],
                                            ),
                                          ),
                                        ),
                                        // Customer/Vendor badge
                                        if (cash['customerName']
                                                ?.toString()
                                                .isNotEmpty ??
                                            false) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.blue[100],
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.person_outline,
                                                  size: 12,
                                                  color: Colors.blue[700],
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  cash['customerName']
                                                              .toString()
                                                              .length >
                                                          10
                                                      ? '${cash['customerName'].toString().substring(0, 10)}...'
                                                      : cash['customerName']
                                                            .toString(),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: Colors.blue[700],
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 8),
                                        Text(
                                          '•',
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          DateFormat(
                                            'dd MMM',
                                          ).format(cash['date']),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${isIncome ? "+" : "-"}$currency ${cash['amount'].toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: isIncome ? Colors.green : Colors.red,
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                ),
                                color: Colors.red[300],
                                onPressed: () =>
                                    _showDeleteCashConfirmation(cash),
                                tooltip: 'Delete',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Khata'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'clear_credit') {
                _showClearAllCreditConfirmation();
              } else if (value == 'clear_cash') {
                _showClearAllCashConfirmation();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear_credit',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Text('Clear All Credits'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear_cash',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Text('Clear All Cash'),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.credit_card), text: 'Credit'),
            Tab(icon: Icon(Icons.payments), text: 'Cash'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildCreditTab(), _buildCashTab()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) {
            _showAddCreditDialog();
          } else {
            _showAddCashDialog();
          }
        },
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(_tabController.index == 0 ? 'Add Credit' : 'Add Entry'),
      ),
    );
  }
}
