import 'package:flutter/material.dart';

class Customer extends StatefulWidget {
  const Customer({super.key});

  @override
  State<Customer> createState() => _CustomerState();
}

class _CustomerState extends State<Customer> {
  // Local list to store customers (UI only for now)
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> filteredCustomers = [];

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    filteredCustomers = customers;
  }

  void _filterCustomers(String query) {
    setState(() {
      filteredCustomers = customers
          .where((c) => c['name']!.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  // --- ADD CUSTOMER DIALOG ---
  void _showAddCustomerDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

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
              _buildTextField(emailCtrl, 'Email Address', Icons.email),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            onPressed: () {
              if (nameCtrl.text.isNotEmpty) {
                setState(() {
                  customers.add({
                    'name': nameCtrl.text,
                    'phone': phoneCtrl.text,
                    'address': addressCtrl.text,
                    'email': emailCtrl.text,
                    'isLocked': false, // Default is unlocked
                  });
                  _filterCustomers(_searchController.text);
                });
                Navigator.pop(context);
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
                      final bool isLocked = customer['isLocked'];

                      return Card(
                        elevation: 2,
                        color: isLocked ? Colors.red[50] : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: isLocked
                              ? const BorderSide(color: Colors.red, width: 1)
                              : BorderSide.none,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            backgroundColor: isLocked
                                ? Colors.red
                                : Colors.purple[100],
                            child: Icon(
                              isLocked ? Icons.lock : Icons.person,
                              color: isLocked ? Colors.white : Colors.purple,
                            ),
                          ),
                          title: Text(
                            customer['name']!,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              decoration: isLocked
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text(
                            "${customer['phone']}\n${customer['address']}",
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // --- LOCK BUTTON ---
                              IconButton(
                                icon: Icon(
                                  isLocked
                                      ? Icons.lock_open
                                      : Icons.lock_outline,
                                  color: isLocked
                                      ? Colors.green
                                      : Colors.orange,
                                ),
                                tooltip: isLocked
                                    ? 'Unlock Customer'
                                    : 'Lock Customer',
                                onPressed: () {
                                  setState(() {
                                    customer['isLocked'] = !isLocked;
                                  });
                                },
                              ),
                              // --- DELETE BUTTON ---
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.redAccent,
                                ),
                                onPressed: () {
                                  setState(() {
                                    customers.removeWhere((c) => c == customer);
                                    _filterCustomers(_searchController.text);
                                  });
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
