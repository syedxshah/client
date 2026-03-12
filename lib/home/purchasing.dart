import 'package:client/backend/backvender.dart';
import 'package:client/backend/bvenderpurchase.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/home/pvendor.dart';
import 'package:flutter/material.dart';

class Purchasing extends StatefulWidget {
  Purchasing({super.key});

  @override
  State<Purchasing> createState() => _PurchasingState();
}

class _PurchasingState extends State<Purchasing> {
  Vender venderDB = Vender.getInstance;
  List<Map<String, dynamic>> allVendors = [];
  List<Map<String, dynamic>> addVendors = [];
  List<Map<String, dynamic>> filteredVendors = [];
  VenderPurchase venderPurchaseDB = VenderPurchase.getInstance;
  bool isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadVendors();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterVendors(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredVendors = List.from(addVendors);
      } else {
        filteredVendors = addVendors
            .where(
              (v) => v['namepurchase'].toString().toLowerCase().contains(
                query.toLowerCase(),
              ),
            )
            .toList();
      }
    });
  }

  void loadVendors() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    allVendors = await venderDB.Showvender();
    List<Map<String, dynamic>> result =
        await venderPurchaseDB.Showvenderpurchase();
    addVendors = result.map((e) => Map<String, dynamic>.from(e)).toList();
    filteredVendors = List.from(addVendors);
    if (!mounted) return;
    setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Purchasing'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.indigo,
            child: TextFormField(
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
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _filterVendors('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredVendors.isNotEmpty
                ? ListView.builder(
                    itemCount: filteredVendors.length,
                    itemBuilder: (context, index) {
                      final vendor = filteredVendors[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.indigo[100],
                            child: Text(
                              vendor['namepurchase']
                                  .toString()
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: const TextStyle(
                                color: Colors.indigo,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            vendor['namepurchase'] as String,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text('UID: ${vendor['uidpurchase']}'),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              String vendorUid =
                                  vendor['uidpurchase'] as String;
                              String vendorName =
                                  vendor['namepurchase'] as String;

                              // Check for related data
                              PurchasingVendorList pvendorList =
                                  PurchasingVendorList.getInstance();
                              int entryCount = await pvendorList
                                  .getVendorEntryCount(vendorUid);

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
                                      Text('Delete Vendor'),
                                    ],
                                  ),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Are you sure you want to delete "$vendorName"?',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      if (entryCount > 0)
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
                                                '• $entryCount stock/process entries',
                                              ),
                                              const Text(
                                                '• All grey stock records',
                                              ),
                                              const Text(
                                                '• All dying/kari/print/shrink entries',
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

                              // Delete all related data first
                              await pvendorList.deleteAllVendorData(vendorUid);

                              // Then delete the vendor from purchasing list
                              bool success = await venderPurchaseDB
                                  .deletevenderpurchase(vendorUid);
                              if (success) {
                                if (mounted) {
                                  setState(() {
                                    addVendors.removeWhere(
                                      (v) =>
                                          v['uidpurchase'] ==
                                          vendor['uidpurchase'],
                                    );
                                    filteredVendors.removeAt(index);
                                  });
                                }
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Vendor $vendorName and all related data removed',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              } else {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Failed to remove vendor'),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => Pvendor(
                                  uid: vendor['uidpurchase'] as String,
                                  name: vendor['namepurchase'] as String,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  )
                : Center(
                    child: Text(
                      addVendors.isEmpty
                          ? 'No vendors found. Please add a vendor.'
                          : 'No matching vendors found.',
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: addPurchasingButton(),
    );
  }

  Widget addPurchasingButton() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16, right: 16),
      decoration: BoxDecoration(
        color: Colors.indigo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ElevatedButton.icon(
        onPressed: () {
          _addvendor();
        },
        label: Icon(Icons.add),
        icon: Text('Add Vendor'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.indigo,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  void _addvendor() async {
    List<Map<String, dynamic>> allVendors = await venderDB.Showvender();
    List<Map<String, dynamic>> filteredVendors = List.from(allVendors);
    TextEditingController searchController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              title: const Text('Select Vendor'),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: Column(
                  children: [
                    TextField(
                      controller: searchController,
                      autofocus: true,
                      onChanged: (query) {
                        setDialogState(() {
                          filteredVendors = allVendors
                              .where(
                                (v) => v['name']
                                    .toString()
                                    .toLowerCase()
                                    .contains(query.toLowerCase()),
                              )
                              .toList();
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search vendors...',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.grey[200],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredVendors.isEmpty
                          ? const Center(
                              child: Text(
                                'No vendors found',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.builder(
                              itemCount: filteredVendors.length,
                              itemBuilder: (context, index) {
                                final vendor = filteredVendors[index];
                                bool alreadyAdded = addVendors.any(
                                  (v) => v['uidpurchase'] == vendor['uid'],
                                );
                                return ListTile(
                                  onTap: alreadyAdded
                                      ? null
                                      : () async {
                                          bool success = await venderPurchaseDB
                                              .addvenderpurchase(
                                                vendor['uid'] as String,
                                                vendor['name'] as String,
                                              );
                                          if (success) {
                                            final newVendor = {
                                              'namepurchase':
                                                  vendor['name'] as String,
                                              'uidpurchase':
                                                  vendor['uid'] as String,
                                            };
                                            setState(() {
                                              addVendors.add(newVendor);
                                              this.filteredVendors.add(
                                                newVendor,
                                              );
                                            });
                                            Navigator.pop(context);
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Vendor ${vendor['name']} added',
                                                ),
                                              ),
                                            );
                                          } else {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Failed to add vendor',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                  leading: CircleAvatar(
                                    backgroundColor: alreadyAdded
                                        ? Colors.grey[300]
                                        : Colors.indigo[100],
                                    child: Text(
                                      vendor['name']
                                          .toString()
                                          .substring(0, 1)
                                          .toUpperCase(),
                                      style: TextStyle(
                                        color: alreadyAdded
                                            ? Colors.grey
                                            : Colors.indigo,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    vendor['name'] as String,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: alreadyAdded ? Colors.grey : null,
                                    ),
                                  ),
                                  subtitle: Text(
                                    alreadyAdded
                                        ? 'Already added'
                                        : vendor['phone'] as String,
                                    style: TextStyle(
                                      color: alreadyAdded ? Colors.grey : null,
                                    ),
                                  ),
                                  trailing: alreadyAdded
                                      ? const Icon(
                                          Icons.check_circle,
                                          color: Colors.green,
                                        )
                                      : const Icon(
                                          Icons.add_circle_outline,
                                          color: Colors.indigo,
                                        ),
                                );
                              },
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
              ],
            );
          },
        );
      },
    );
  }
}
