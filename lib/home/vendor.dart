import 'package:client/backend/backvender.dart';
import 'package:flutter/material.dart';

class Vendor extends StatefulWidget {
  Vendor({super.key});

  @override
  State<Vendor> createState() => _VendorState();
}

class _VendorState extends State<Vendor> {
  Vender venderDB = Vender.getInstance;

  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final uidCtrl = TextEditingController();

  // Local list to store vendors since backend is not active
  List<Map<String, String>> vendors = [];
  List<Map<String, String>> filteredVendors = [];

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    filteredVendors = vendors;
    showvlist();
  }

  // --- SEARCH LOGIC ---
  void _filterVendors(String query) {
    setState(() {
      filteredVendors = vendors
          .where((v) => v['name']!.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void showvlist() async {
    List<Map<String, dynamic>> res = await venderDB.Showvender();
    setState(() {
      vendors = res
          .map(
            (v) => {
              'name': v['name'] as String,
              'phone': v['phone'] as String,
              'address': v['address'] as String,
              'email': v['email'] as String,
              'uid': v['uid'] as String,
            },
          )
          .toList();
      _filterVendors(_searchController.text);
    });
  }

  // --- ADD VENDOR DIALOG ---
  void _showAddVendorDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('Add New Vendor'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTextField(nameCtrl, 'Full Name', Icons.person),
              _buildTextField(phoneCtrl, 'Phone Number', Icons.phone),
              _buildTextField(addressCtrl, 'Office Address', Icons.location_on),
              _buildTextField(emailCtrl, 'Email Address', Icons.email),
              _buildTextField(uidCtrl, 'UID', Icons.perm_identity),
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
            onPressed: () {
              if (nameCtrl.text.isNotEmpty) {
                showlist();
                Navigator.pop(context);
              }
            },
            child: const Text(
              'Add Vendor',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void showlist() async {
    if (nameCtrl.text.isEmpty ||
        phoneCtrl.text.isEmpty ||
        addressCtrl.text.isEmpty ||
        uidCtrl.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
    } else {
      if (await venderDB.addvender(
        uidCtrl.text,
        nameCtrl.text,
        phoneCtrl.text,
        addressCtrl.text,
        emailCtrl.text,
      )) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vendor added successfully')),
        );
        showvlist();
        setState(() {
          vendors.add({
            'name': nameCtrl.text,
            'phone': phoneCtrl.text,
            'address': addressCtrl.text,
            'email': emailCtrl.text,
            'uid': uidCtrl.text,
          });
          _filterVendors(_searchController.text);
        });
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to add vendor')));
      }
    }
    ;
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
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Vendor Dashboard'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // --- SEARCH SECTION ---
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.indigo,
            child: TextField(
              controller: _searchController,
              onChanged: _filterVendors,
              decoration: InputDecoration(
                hintText: 'Search by vendor name...',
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

          // --- VENDOR LIST ---
          Expanded(
            child: filteredVendors.isEmpty
                ? const Center(
                    child: Text("No vendors found. Click '+' to add one."),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredVendors.length,
                    itemBuilder: (context, index) {
                      final vendor = filteredVendors[index];
                      return Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            backgroundColor: Colors.indigo[100],
                            child: Text(
                              vendor['name']![0].toUpperCase(),
                              style: const TextStyle(
                                color: Colors.indigo,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            vendor['name']!,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.phone, size: 14),
                                  const SizedBox(width: 5),
                                  Text(vendor['phone']!),
                                ],
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.location_on, size: 14),
                                  const SizedBox(width: 5),
                                  Text(vendor['address']!),
                                ],
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.perm_identity, size: 14),
                                  const SizedBox(width: 5),
                                  Text(vendor['uid']!),
                                ],
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.email, size: 14),
                                  const SizedBox(width: 5),
                                  Text(vendor['email']!),
                                ],
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              var a = await venderDB.deletevender(
                                vendor['uid']!,
                              );
                              if (a != null && a == false) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Failed to delete vendor'),
                                  ),
                                );
                              }
                              if (a == true) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Vendor deleted successfully',
                                    ),
                                  ),
                                );
                                showvlist();

                                setState(() {
                                  vendors.removeWhere(
                                    (v) => v['uid'] == vendor['uid'],
                                  );
                                  _filterVendors(_searchController.text);
                                });
                              }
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
        onPressed: _showAddVendorDialog,
        backgroundColor: Colors.indigo,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
