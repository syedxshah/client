import 'package:client/backend/bcash.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/breport_generator.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class Transaction extends StatefulWidget {
  const Transaction({super.key});

  @override
  State<Transaction> createState() => _TransactionState();
}

class _TransactionState extends State<Transaction>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String currency = "PKR";
  final TextEditingController _searchController = TextEditingController();

  CashDB cashDB = CashDB.getInstance;
  PurchasingVendorList purchaseDB = PurchasingVendorList.getInstance();

  List<Map<String, dynamic>> allTransactions = [];
  List<Map<String, dynamic>> filteredTransactions = [];
  bool isLoading = false;

  double totalIncome = 0;
  double totalExpense = 0;
  double totalProcessingCost = 0;
  double balance = 0;

  // Filter
  String filterType = 'all'; // 'all', 'income', 'expense'
  DateTime? startDate;
  DateTime? endDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          filterType = ['all', 'income', 'expense'][_tabController.index];
          _applyFilters();
        });
      }
    });
    _loadTransactions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    setState(() => isLoading = true);

    try {
      List<Map<String, dynamic>> transactions = await cashDB
          .getAllCashTransactions();

      // Load processing entries (dying, kari, print, shrink)
      List<Map<String, dynamic>> processingEntries = await purchaseDB
          .getAllProcessingEntries();

      double income = 0;
      double expense = 0;

      for (var t in transactions) {
        double amount = (t['amount'] as num?)?.toDouble() ?? 0;
        String type = t['type']?.toString() ?? '';
        if (type == 'income') {
          income += amount;
        } else if (type == 'expense') {
          expense += amount;
        }
      }

      // Calculate processing costs
      double processingCost = 0;
      for (var p in processingEntries) {
        processingCost += (p['amount'] as num?)?.toDouble() ?? 0;
      }

      // Merge transactions and processing entries
      List<Map<String, dynamic>> allEntries = [
        ...transactions,
        ...processingEntries,
      ];

      // Sort by date descending
      allEntries.sort((a, b) {
        DateTime dateA = a['date'] is DateTime
            ? a['date']
            : DateTime.tryParse(a['date'].toString()) ?? DateTime.now();
        DateTime dateB = b['date'] is DateTime
            ? b['date']
            : DateTime.tryParse(b['date'].toString()) ?? DateTime.now();
        return dateB.compareTo(dateA);
      });

      setState(() {
        allTransactions = allEntries;
        totalIncome = income;
        totalExpense = expense;
        totalProcessingCost = processingCost;
        balance = income - expense - processingCost;
        _applyFilters();
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading transactions: $e')),
        );
      }
    }
  }

  void _applyFilters() {
    List<Map<String, dynamic>> result = List.from(allTransactions);

    // Filter by type
    if (filterType != 'all') {
      result = result.where((t) => t['type'] == filterType).toList();
    }

    // Filter by date range
    if (startDate != null) {
      result = result.where((t) {
        DateTime date = t['date'] is DateTime
            ? t['date']
            : DateTime.parse(t['date'].toString());
        return date.isAfter(startDate!.subtract(const Duration(days: 1)));
      }).toList();
    }

    if (endDate != null) {
      result = result.where((t) {
        DateTime date = t['date'] is DateTime
            ? t['date']
            : DateTime.parse(t['date'].toString());
        return date.isBefore(endDate!.add(const Duration(days: 1)));
      }).toList();
    }

    // Filter by search
    String query = _searchController.text.toLowerCase();
    if (query.isNotEmpty) {
      result = result.where((t) {
        String customer = (t['customerName'] ?? '').toString().toLowerCase();
        String desc = (t['description'] ?? '').toString().toLowerCase();
        String ref = (t['referenceId'] ?? '').toString().toLowerCase();
        return customer.contains(query) ||
            desc.contains(query) ||
            ref.contains(query);
      }).toList();
    }

    filteredTransactions = result;
  }

  void _showAddTransactionDialog() {
    String type = 'income';
    final amountCtrl = TextEditingController();
    final descriptionCtrl = TextEditingController();
    final customerCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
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
                child: const Icon(Icons.add_card, color: Colors.teal),
              ),
              const SizedBox(width: 12),
              const Text('New Transaction'),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Type Selection
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setDialogState(() => type = 'income'),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: type == 'income'
                                  ? Colors.green.withOpacity(0.2)
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: type == 'income'
                                    ? Colors.green
                                    : Colors.grey.shade300,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.arrow_downward,
                                  color: type == 'income'
                                      ? Colors.green
                                      : Colors.grey,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Income',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: type == 'income'
                                        ? Colors.green
                                        : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setDialogState(() => type = 'expense'),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: type == 'expense'
                                  ? Colors.red.withOpacity(0.2)
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: type == 'expense'
                                    ? Colors.red
                                    : Colors.grey.shade300,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.arrow_upward,
                                  color: type == 'expense'
                                      ? Colors.red
                                      : Colors.grey,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Expense',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: type == 'expense'
                                        ? Colors.red
                                        : Colors.grey,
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
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Amount ($currency)',
                      prefixIcon: const Icon(Icons.attach_money, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: customerCtrl,
                    decoration: InputDecoration(
                      labelText: 'Customer / Party Name',
                      prefixIcon: const Icon(Icons.person_outline, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descriptionCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Description',
                      prefixIcon: const Icon(
                        Icons.description_outlined,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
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
            ElevatedButton.icon(
              onPressed: () async {
                double amount = double.tryParse(amountCtrl.text) ?? 0;
                if (amount <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter valid amount'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                String refId =
                    'TXN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

                bool success = await cashDB.addCashTransaction(
                  type: type,
                  source: 'manual',
                  referenceId: refId,
                  customerName: customerCtrl.text.isEmpty
                      ? 'Unknown'
                      : customerCtrl.text,
                  amount: amount,
                  description: descriptionCtrl.text,
                );

                if (success) {
                  Navigator.pop(context);
                  _loadTransactions();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${type == 'income' ? 'Income' : 'Expense'} added successfully',
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Failed to add transaction'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save),
              label: const Text('Save'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectDateRange() async {
    DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: startDate != null && endDate != null
          ? DateTimeRange(start: startDate!, end: endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        startDate = picked.start;
        endDate = picked.end;
        _applyFilters();
      });
    }
  }

  void _clearFilters() {
    setState(() {
      startDate = null;
      endDate = null;
      _searchController.clear();
      _applyFilters();
    });
  }

  Future<void> _downloadReport() async {
    if (startDate == null || endDate == null) {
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
      for (var t in filteredTransactions) {
        double amount = (t['amount'] as num?)?.toDouble() ?? 0;
        String type = t['type']?.toString() ?? '';
        if (type == 'income') {
          income += amount;
        } else if (type == 'expense') {
          expense += amount;
        }
      }

      await ReportGenerator.getInstance.generateTransactionReport(
        transactions: filteredTransactions,
        startDate: startDate!,
        endDate: endDate!,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Transactions',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range),
            onPressed: _selectDateRange,
            tooltip: 'Filter by Date',
          ),
          if (startDate != null || endDate != null) ...[
            IconButton(
              icon: const Icon(Icons.download),
              onPressed: _downloadReport,
              tooltip: 'Download Report',
            ),
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: _clearFilters,
              tooltip: 'Clear Filters',
            ),
          ],
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTransactions,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Income'),
            Tab(text: 'Expense'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Summary Cards
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.teal,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        'Income',
                        '$currency ${totalIncome.toStringAsFixed(0)}',
                        Icons.arrow_downward,
                        Colors.green.shade300,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        'Expense',
                        '$currency ${(totalExpense + totalProcessingCost).toStringAsFixed(0)}',
                        Icons.arrow_upward,
                        Colors.red.shade300,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        'Balance',
                        '$currency ${balance.toStringAsFixed(0)}',
                        Icons.account_balance_wallet,
                        Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Date Filter Info
                if (startDate != null || endDate != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${startDate != null ? DateFormat('dd/MM/yy').format(startDate!) : 'Start'} - ${endDate != null ? DateFormat('dd/MM/yy').format(endDate!) : 'End'}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                // Search Bar
                TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _applyFilters();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search transactions...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Transaction List
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredTransactions.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No transactions found',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Click + to add a transaction',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredTransactions.length,
                    itemBuilder: (context, index) {
                      final txn = filteredTransactions[index];
                      return _buildTransactionCard(txn);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddTransactionDialog,
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Transaction'),
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            title,
            style: TextStyle(fontSize: 10, color: color.withOpacity(0.8)),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard(Map<String, dynamic> txn) {
    String type = txn['type']?.toString() ?? 'income';
    bool isIncome = type == 'income';
    DateTime date = txn['date'] is DateTime
        ? txn['date']
        : DateTime.parse(txn['date'].toString());
    double amount = (txn['amount'] as num?)?.toDouble() ?? 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (isIncome ? Colors.green : Colors.red).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                color: isIncome ? Colors.green : Colors.red,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    txn['customerName'] ?? 'Unknown',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  if ((txn['description'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      txn['description'],
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        DateFormat('dd MMM yyyy').format(date),
                        style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                      ),
                      if ((txn['referenceId'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            txn['referenceId'],
                            style: TextStyle(
                              fontSize: 9,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${isIncome ? '+' : '-'}$currency ${amount.toStringAsFixed(0)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isIncome ? Colors.green : Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
