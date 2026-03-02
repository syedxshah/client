import 'package:client/backend/bcustomer.dart' as customerdb;
import 'package:flutter/material.dart';

class Customer extends StatefulWidget {
  const Customer({super.key});

  @override
  State<Customer> createState() => _CustomerState();
}

class _CustomerState extends State<Customer> {
  customerdb.Customer customerDB = customerdb.Customer.getInstance;

  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final cityCtrl = TextEditingController();
  final uidCtrl = TextEditingController();

  // Local list to store customers from database
  List<Map<String, String>> customers = [];
  List<Map<String, String>> filteredCustomers = [];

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
    setState(() {
      customers = res
          .map(
            (c) => {
              'name': c['name'] as String,
              'phone': c['phone'] as String,
              'address': c['address'] as String,
              'city': c['city'] as String? ?? '',
              'uid': c['uid'] as String,
            },
          )
          .toList();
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
              _buildTextField(phoneCtrl, 'Phone Number', Icons.phone),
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
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: ctrl,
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

                      return Card(
                        elevation: 2,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            backgroundColor: Colors.purple[100],
                            child: const Icon(
                              Icons.person,
                              color: Colors.purple,
                            ),
                          ),
                          title: Text(
                            customer['name']!,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            "${customer['phone']}\n${customer['address']}, ${customer['city']}\nID: ${customer['uid']}",
                          ),
                          trailing: IconButton(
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
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.redAccent,
                                      ),
                                      onPressed: () async {
                                        bool success = await customerDB
                                            .deletecustomer(customer['uid']!);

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
                                              backgroundColor: Colors.redAccent,
                                            ),
                                          );
                                        }
                                        Navigator.pop(context);
                                      },
                                      child: const Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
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
