import 'package:client/backend/bcustomer.dart' as customerdb;
import 'package:client/backend/bcustomer_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class Customer extends StatefulWidget {
  const Customer({super.key});

  @override
  State<Customer> createState() => _CustomerState();
}

class _CustomerState extends State<Customer> {
  customerdb.Customer customerDB = customerdb.Customer.getInstance;
  CustomerBalanceDB customerBalanceDB = CustomerBalanceDB.getInstance;

  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final cityCtrl = TextEditingController();
  final uidCtrl = TextEditingController();

  // Local list to store customers from database
  List<Map<String, String>> customers = [];
  List<Map<String, String>> filteredCustomers = [];
  Map<String, double> customerBalances = {}; // Store balances by UID

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    filteredCustomers = customers;
    showclist();
  }

  void _filterCustomers(String query) {
    setState(() {
      filteredCustomers = customers
          .where((c) => c['name']!.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void showclist() async {
    List<Map<String, dynamic>> res = await customerDB.Showcustomer();

    // Load all customer balances
    Map<String, double> balances = {};
    for (var c in res) {
      String uid = c['uid'] as String;
      double balance = await customerBalanceDB.getCustomerBalance(uid);
      balances[uid] = balance;
    }

    setState(() {
      customers = res
          .map(
            (c) => {
              'name': c['name'] as String,
              'phone': c['phone'] as String,
              'address': c['address'] as String,
              'city': c['city'] as String? ?? '',
              'uid': c['uid'] as String,
              'isComplete': ((c['isComplete'] as int?) ?? 1).toString(),
            },
          )
          .toList();
      customerBalances = balances;
      _filterCustomers(_searchController.text);
    });
  }

  // --- ADD CUSTOMER DIALOG ---
  void _showAddCustomerDialog() async {
    // Get next UID from backend
    String generatedUID = await customerDB.getNextUID();
    uidCtrl.text = generatedUID;

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('New Customer Registration'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTextField(nameCtrl, 'Customer Name', Icons.person),
              _buildTextField(
                phoneCtrl,
                'Phone Number',
                Icons.phone,
                numbersOnly: true,
              ),
              _buildTextField(addressCtrl, 'Home/Office Address', Icons.home),
              _buildTextField(cityCtrl, 'City', Icons.location_city),
              _buildReadOnlyTextField(
                uidCtrl,
                'Customer ID (Auto-generated)',
                Icons.perm_identity,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              nameCtrl.clear();
              phoneCtrl.clear();
              addressCtrl.clear();
              cityCtrl.clear();
              uidCtrl.clear();
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty && phoneCtrl.text.isNotEmpty) {
                bool success = await customerDB.addcustomer(
                  nameCtrl.text,
                  phoneCtrl.text,
                  addressCtrl.text,
                  cityCtrl.text,
                );

                if (success) {
                  String customerName = nameCtrl.text;
                  String customerId = uidCtrl.text;

                  nameCtrl.clear();
                  phoneCtrl.clear();
                  addressCtrl.clear();
                  cityCtrl.clear();
                  uidCtrl.clear();
                  showclist();
                  Navigator.pop(context);

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Customer $customerName (ID: $customerId) was successfully registered',
                      ),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✗ Failed to register customer.'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please fill in name and phone number'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text(
              'Register',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    bool numbersOnly = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: ctrl,
        keyboardType: numbersOnly ? TextInputType.number : TextInputType.text,
        inputFormatters: numbersOnly
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    );
  }

  Widget _buildReadOnlyTextField(
    TextEditingController ctrl,
    String label,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: ctrl,
        readOnly: true,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          fillColor: Colors.grey[200],
          filled: true,
        ),
      ),
    );
  }

  // --- CUSTOMER DETAILS DIALOG WITH BALANCE HISTORY ---
  void _showCustomerDetails(Map<String, String> customer) async {
    String uid = customer['uid']!;
    double balance = customerBalances[uid] ?? 0;
    List<Map<String, dynamic>> transactions = await customerBalanceDB
        .getCustomerTransactions(uid);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.purple[100],
              child: const Icon(Icons.person, color: Colors.purple),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(customer['name']!, style: const TextStyle(fontSize: 18)),
                  Text(
                    'ID: ${customer['uid']}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          height: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Customer Info
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.phone, size: 16, color: Colors.grey),
                        const SizedBox(width: 8),
                        Text(customer['phone']!),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 16,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${customer['address']}, ${customer['city']}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Balance Display
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: balance > 0
                      ? Colors.green[50]
                      : balance < 0
                      ? Colors.red[50]
                      : Colors.grey[100],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: balance > 0
                        ? Colors.green
                        : balance < 0
                        ? Colors.red
                        : Colors.grey,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      balance > 0
                          ? 'Advance Balance'
                          : balance < 0
                          ? 'Outstanding Due'
                          : 'Balance',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      balance > 0
                          ? '+₨${balance.toStringAsFixed(0)}'
                          : balance < 0
                          ? '-₨${balance.abs().toStringAsFixed(0)}'
                          : '₨0',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: balance > 0
                            ? Colors.green[700]
                            : balance < 0
                            ? Colors.red[700]
                            : Colors.grey[700],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Transaction History
              const Text(
                'TRANSACTION HISTORY',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: transactions.isEmpty
                    ? const Center(
                        child: Text(
                          'No transactions yet',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        itemCount: transactions.length,
                        itemBuilder: (context, index) {
                          final trans = transactions[index];
                          double change =
                              (trans['balanceChange'] as num?)?.toDouble() ?? 0;
                          String type = trans['type']?.toString() ?? 'unknown';
                          String desc = trans['description']?.toString() ?? '';
                          DateTime date = DateTime.parse(
                            trans['date']?.toString() ??
                                DateTime.now().toIso8601String(),
                          );

                          IconData icon;
                          Color iconColor;
                          if (type == 'purchase') {
                            icon = Icons.shopping_cart;
                            iconColor = Colors.blue;
                          } else if (type == 'payment') {
                            icon = Icons.payment;
                            iconColor = Colors.green;
                          } else {
                            icon = Icons.edit;
                            iconColor = Colors.orange;
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey[200]!),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: iconColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(icon, size: 16, color: iconColor),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        type.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        desc,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[600],
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        DateFormat(
                                          'dd MMM yyyy, hh:mm a',
                                        ).format(date),
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey[400],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  change >= 0
                                      ? '+₨${change.toStringAsFixed(0)}'
                                      : '-₨${change.abs().toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: change >= 0
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          // Add Payment Button (if customer owes money)
          if (balance < 0)
            TextButton.icon(
              icon: const Icon(Icons.payment, color: Colors.green),
              label: const Text('Record Payment'),
              onPressed: () {
                Navigator.pop(context);
                _showRecordPaymentDialog(customer, balance);
              },
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // --- RECORD PAYMENT DIALOG ---
  void _showRecordPaymentDialog(
    Map<String, String> customer,
    double currentBalance,
  ) {
    final paymentCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('Record Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Customer: ${customer['name']}'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Outstanding Due:'),
                  Text(
                    '₨${currentBalance.abs().toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: paymentCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Payment Amount (₨)',
                prefixIcon: const Icon(Icons.payment),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              double payment = double.tryParse(paymentCtrl.text) ?? 0;
              if (payment > 0) {
                await customerBalanceDB.recordPayment(
                  customerId: customer['uid']!,
                  customerName: customer['name']!,
                  paymentAmount: payment,
                  description: 'Balance payment',
                );

                Navigator.pop(context);
                showclist(); // Refresh list

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '✓ Payment of ₨${payment.toStringAsFixed(0)} recorded for ${customer['name']}',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text(
              'Record Payment',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // --- EDIT CUSTOMER DIALOG ---
  void _showEditCustomerDialog(Map<String, String> customer) {
    final editNameCtrl = TextEditingController(text: customer['name']);
    final editPhoneCtrl = TextEditingController(text: customer['phone']);
    final editAddressCtrl = TextEditingController(text: customer['address']);
    final editCityCtrl = TextEditingController(text: customer['city']);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Icon(
              customer['isComplete'] == '1'
                  ? Icons.edit
                  : Icons.warning_amber_rounded,
              color: customer['isComplete'] == '1' ? Colors.blue : Colors.red,
            ),
            const SizedBox(width: 8),
            Text(
              customer['isComplete'] == '1'
                  ? 'Edit Customer'
                  : 'Complete Customer Details',
              style: const TextStyle(fontSize: 18),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (customer['isComplete'] != '1')
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red[200]!),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.red[700],
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Please fill in all fields to complete this customer profile.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              _buildTextField(editNameCtrl, 'Customer Name', Icons.person),
              _buildTextField(
                editPhoneCtrl,
                'Phone Number',
                Icons.phone,
                numbersOnly: true,
              ),
              _buildTextField(editAddressCtrl, 'Address', Icons.location_on),
              _buildTextField(editCityCtrl, 'City', Icons.location_city),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.badge, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(
                      'ID: ${customer['uid']}',
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
            style: ElevatedButton.styleFrom(
              backgroundColor: customer['isComplete'] == '1'
                  ? Colors.blue
                  : Colors.green,
            ),
            onPressed: () async {
              if (editNameCtrl.text.isNotEmpty) {
                bool success = await customerDB.updateCustomer(
                  uid: customer['uid']!,
                  name: editNameCtrl.text,
                  phone: editPhoneCtrl.text,
                  address: editAddressCtrl.text,
                  city: editCityCtrl.text,
                );

                if (success) {
                  bool isNowComplete =
                      editNameCtrl.text.isNotEmpty &&
                      editPhoneCtrl.text.isNotEmpty &&
                      editAddressCtrl.text.isNotEmpty &&
                      editCityCtrl.text.isNotEmpty;

                  Navigator.pop(context);
                  showclist();

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isNowComplete
                            ? '✓ Customer ${editNameCtrl.text} profile completed successfully!'
                            : '✓ Customer ${editNameCtrl.text} updated. Fill all fields to complete profile.',
                      ),
                      backgroundColor: isNowComplete
                          ? Colors.green
                          : Colors.orange,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✗ Failed to update customer'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Customer name is required'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: Text(
              customer['isComplete'] == '1'
                  ? 'Save Changes'
                  : 'Complete Profile',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    addressCtrl.dispose();
    cityCtrl.dispose();
    uidCtrl.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Customer Management'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // --- SEARCH SECTION ---
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.purple,
            child: TextField(
              controller: _searchController,
              onChanged: _filterCustomers,
              decoration: InputDecoration(
                hintText: 'Search customer name...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // --- CUSTOMER LIST ---
          Expanded(
            child: filteredCustomers.isEmpty
                ? const Center(child: Text("No customers registered yet."))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredCustomers.length,
                    itemBuilder: (context, index) {
                      final customer = filteredCustomers[index];
                      final bool isComplete = customer['isComplete'] == '1';

                      return Card(
                        elevation: 2,
                        color: isComplete ? Colors.white : Colors.red[50],
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: isComplete
                              ? BorderSide.none
                              : BorderSide(color: Colors.red[300]!, width: 2),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: Stack(
                            children: [
                              CircleAvatar(
                                backgroundColor: isComplete
                                    ? Colors.purple[100]
                                    : Colors.red[100],
                                child: Icon(
                                  Icons.person,
                                  color: isComplete
                                      ? Colors.purple
                                      : Colors.red,
                                ),
                              ),
                              if (!isComplete)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.edit,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  customer['name']!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              // Show balance badge
                              if (customerBalances.containsKey(
                                    customer['uid'],
                                  ) &&
                                  customerBalances[customer['uid']] != 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        customerBalances[customer['uid']]! > 0
                                        ? Colors.green[100]
                                        : Colors.red[100],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    customerBalances[customer['uid']]! > 0
                                        ? '+₨${customerBalances[customer['uid']]!.toStringAsFixed(0)}'
                                        : '-₨${customerBalances[customer['uid']]!.abs().toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          customerBalances[customer['uid']]! > 0
                                          ? Colors.green[700]
                                          : Colors.red[700],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${(customer['phone'] ?? '').isEmpty ? 'No phone' : customer['phone']!}\n${(customer['address'] ?? '').isEmpty ? 'No address' : customer['address']!}, ${(customer['city'] ?? '').isEmpty ? 'No city' : customer['city']!}\nID: ${customer['uid']}",
                              ),
                              if (!isComplete)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Incomplete - Tap to complete',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          onTap: () {
                            if (!isComplete) {
                              _showEditCustomerDialog(customer);
                            } else {
                              _showCustomerDetails(customer);
                            }
                          },
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: Colors.blue,
                                ),
                                onPressed: () =>
                                    _showEditCustomerDialog(customer),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.redAccent,
                                ),
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      title: const Text('Delete Customer'),
                                      content: Text(
                                        'Are you sure you want to delete ${customer['name']}?\nID: ${customer['uid']}',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('Cancel'),
                                        ),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.redAccent,
                                          ),
                                          onPressed: () async {
                                            bool success = await customerDB
                                                .deletecustomer(
                                                  customer['uid']!,
                                                );

                                            if (success) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    '✓ Customer ${customer['name']} (ID: ${customer['uid']}) was successfully deleted',
                                                  ),
                                                  backgroundColor: Colors.green,
                                                  duration: const Duration(
                                                    seconds: 3,
                                                  ),
                                                ),
                                              );
                                              showclist();
                                            } else {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    '✗ Failed to delete customer',
                                                  ),
                                                  backgroundColor:
                                                      Colors.redAccent,
                                                ),
                                              );
                                            }
                                            Navigator.pop(context);
                                          },
                                          child: const Text(
                                            'Delete',
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddCustomerDialog,
        backgroundColor: Colors.purple,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
    );
  }
}
