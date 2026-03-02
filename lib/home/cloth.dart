import 'package:client/backend/bcloth.dart' as clothdb;
import 'package:flutter/material.dart';

class Cloth extends StatefulWidget {
  Cloth({super.key});

  @override
  State<Cloth> createState() => _ClothState();
}

class _ClothState extends State<Cloth> {
  clothdb.Cloth clothDB = clothdb.Cloth.getInstance;

  final nameCtrl = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, String>> cloths = [];
  List<Map<String, String>> filteredCloths = [];

  @override
  void initState() {
    super.initState();
    filteredCloths = cloths;
    showclothlist();
  }

  void _filterCloths(String query) {
    setState(() {
      filteredCloths = cloths
          .where((c) => c['name']!.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  void showclothlist() async {
    List<Map<String, dynamic>> res = await clothDB.Showcloth();
    setState(() {
      cloths = res
          .map(
            (c) => {
              'name': c['name'] as String,
              'status': c['status'] as String? ?? 'active',
              'uid': c['uid'] as String,
            },
          )
          .toList();
      _filterCloths(_searchController.text);
    });
  }

  // --- ADD CLOTH DIALOG ---
  void _showAddClothDialog() {
    nameCtrl.clear();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('Add Cloth Category'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Category Name',
            prefixIcon: Icon(Icons.category, size: 20),
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              nameCtrl.clear();
              Navigator.pop(context);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty) {
                bool success = await clothDB.addcloth(nameCtrl.text);

                if (success) {
                  String clothName = nameCtrl.text;
                  nameCtrl.clear();
                  showclothlist();
                  Navigator.pop(context);

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Cloth "$clothName" was successfully added',
                      ),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✗ Failed to add cloth.'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a category name'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text('Add', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Cloth Categories'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // --- SEARCH SECTION ---
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.blue,
            child: TextField(
              controller: _searchController,
              onChanged: _filterCloths,
              decoration: InputDecoration(
                hintText: 'Search cloth category...',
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

          // --- CLOTH LIST ---
          Expanded(
            child: filteredCloths.isEmpty
                ? const Center(child: Text("No cloth categories added yet."))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredCloths.length,
                    itemBuilder: (context, index) {
                      final cloth = filteredCloths[index];
                      final bool isBlocked = cloth['status'] == 'blocked';

                      return Card(
                        elevation: 2,
                        color: isBlocked ? Colors.red[50] : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: isBlocked
                              ? const BorderSide(color: Colors.red, width: 1)
                              : BorderSide.none,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: isBlocked
                                ? Colors.red
                                : Colors.blue[100],
                            child: Icon(
                              isBlocked ? Icons.lock : Icons.category,
                              color: isBlocked ? Colors.white : Colors.blue,
                            ),
                          ),
                          title: Text(
                            cloth['name']!,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              decoration: isBlocked
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text('ID: ${cloth['uid']}'),
                          trailing: PopupMenuButton(
                            onSelected: (value) async {
                              if (value == 'block') {
                                bool success = await clothDB.blockcloth(
                                  cloth['uid']!,
                                );
                                if (success) {
                                  showclothlist();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '✓ "${cloth['name']}" was blocked',
                                      ),
                                      backgroundColor: Colors.orange,
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                }
                              } else if (value == 'unblock') {
                                bool success = await clothDB.unblockcloth(
                                  cloth['uid']!,
                                );
                                if (success) {
                                  showclothlist();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '✓ "${cloth['name']}" was unblocked',
                                      ),
                                      backgroundColor: Colors.green,
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                }
                              } else if (value == 'delete') {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    title: const Text('Delete Cloth'),
                                    content: Text(
                                      'Are you sure you want to delete "${cloth['name']}"?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.redAccent,
                                        ),
                                        onPressed: () async {
                                          bool success = await clothDB
                                              .deletecloth(cloth['uid']!);
                                          Navigator.pop(ctx);
                                          if (success) {
                                            showclothlist();
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  '✓ "${cloth['name']}" was deleted',
                                                ),
                                                backgroundColor: Colors.green,
                                                duration: const Duration(
                                                  seconds: 3,
                                                ),
                                              ),
                                            );
                                          } else {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  '✗ Failed to delete cloth',
                                                ),
                                                backgroundColor:
                                                    Colors.redAccent,
                                              ),
                                            );
                                          }
                                        },
                                        child: const Text(
                                          'Delete',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            },
                            itemBuilder: (BuildContext context) => [
                              PopupMenuItem(
                                value: isBlocked ? 'unblock' : 'block',
                                child: Row(
                                  children: [
                                    Icon(
                                      isBlocked ? Icons.lock_open : Icons.lock,
                                      color: isBlocked
                                          ? Colors.green
                                          : Colors.orange,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(isBlocked ? 'Unblock' : 'Block'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete, color: Colors.red),
                                    SizedBox(width: 8),
                                    Text('Delete'),
                                  ],
                                ),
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
        onPressed: _showAddClothDialog,
        backgroundColor: Colors.blue,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
