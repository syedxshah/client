import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:client/backend/backvender.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/bdamage.dart';

class Damage extends StatefulWidget {
  const Damage({super.key});

  @override
  State<Damage> createState() => _DamageState();
}

class _DamageState extends State<Damage> {
  final String currency = "PKR";
  final TextEditingController _searchController = TextEditingController();

  Vender venderDB = Vender.getInstance;
  PurchasingVendorList purchasingVendorList =
      PurchasingVendorList.getInstance();
  DamageDB damageDB = DamageDB.getInstance;

  List<Map<String, dynamic>> damageList = [];
  List<Map<String, dynamic>> filteredDamage = [];
  List<Map<String, dynamic>> vendorList = [];
  List<Map<String, dynamic>> allStockWithVendor = [];
  bool isLoading = false;

  double totalDamageValue = 0;
  double totalDamageMeter = 0;
  int totalDamageItems = 0;

  @override
  void initState() {
    super.initState();
    _loadVendorsAndStock();
    _loadDamageData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVendorsAndStock() async {
    // Load all grey vendors
    List<Map<String, dynamic>> vendors = await venderDB.Showvender();

    List<Map<String, dynamic>> stockWithVendor = [];

    // For each vendor, load their stock
    for (var vendor in vendors) {
      String vendorUid = vendor['uid']?.toString() ?? '';
      String vendorName = vendor['name']?.toString() ?? '';

      if (vendorUid.isNotEmpty) {
        List<Map<String, dynamic>> stock = await purchasingVendorList
            .getStockList(vendorUid);

        for (var item in stock) {
          stockWithVendor.add({
            ...item,
            'vendorUid': vendorUid,
            'vendorName': vendorName,
          });
        }
      }
    }

    if (!mounted) return;
    setState(() {
      vendorList = vendors;
      allStockWithVendor = stockWithVendor;
    });
  }

  Future<void> _loadDamageData() async {
    if (!mounted) return;
    setState(() => isLoading = true);

    // First, sync old damage entries from pvendorlist to DamageDB
    List<Map<String, dynamic>> oldDamages = await purchasingVendorList
        .getAllDamageEntries();
    if (oldDamages.isNotEmpty) {
      await damageDB.syncOldDamageEntries(oldDamages);
    }

    // Then load all damages from DamageDB
    List<Map<String, dynamic>> damages = await damageDB.getAllDamages();

    if (!mounted) return;
    setState(() {
      damageList = damages;
      filteredDamage = List.from(damageList);
      _calculateTotals();
      isLoading = false;
    });
  }

  void _calculateTotals() {
    totalDamageValue = damageList.fold(
      0,
      (sum, item) => sum + ((item['value'] as num?)?.toDouble() ?? 0),
    );
    totalDamageMeter = damageList.fold(
      0,
      (sum, item) => sum + ((item['meter'] as num?)?.toDouble() ?? 0),
    );
    totalDamageItems = damageList.length;
  }

  void _filterDamage(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredDamage = List.from(damageList);
      } else {
        filteredDamage = damageList.where((item) {
          String clothName = (item['clothName'] ?? '').toString().toLowerCase();
          String vendorName = (item['vendorName'] ?? '')
              .toString()
              .toLowerCase();
          String desc = (item['description'] ?? '').toString().toLowerCase();
          String search = query.toLowerCase();
          return clothName.contains(search) ||
              vendorName.contains(search) ||
              desc.contains(search);
        }).toList();
      }
    });
  }

  void _showAddDamageDialog() {
    final descriptionCtrl = TextEditingController();
    final meterCtrl = TextEditingController();
    final valueCtrl = TextEditingController();

    Map<String, dynamic>? selectedStock;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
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
                child: const Icon(Icons.broken_image, color: Colors.red),
              ),
              const SizedBox(width: 12),
              const Text('Report Damage'),
            ],
          ),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stock Selection Dropdown
                  const Text(
                    'Select Cloth',
                    style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Map<String, dynamic>>(
                        value: selectedStock,
                        isExpanded: true,
                        hint: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Select cloth from stock'),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        borderRadius: BorderRadius.circular(10),
                        items: allStockWithVendor.map((stock) {
                          String clothName =
                              stock['name']?.toString() ?? 'Unknown';
                          String vendorName =
                              stock['vendorName']?.toString() ?? '';
                          String meter = stock['meter']?.toString() ?? '0';
                          return DropdownMenuItem<Map<String, dynamic>>(
                            value: stock,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  clothName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$vendorName • ${meter}m',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedStock = value;
                          });
                        },
                      ),
                    ),
                  ),
                  if (selectedStock != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 18,
                            color: Colors.blue,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Grey Vendor: ${selectedStock!['vendorName']}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    controller: descriptionCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Damage Description',
                      prefixIcon: const Icon(
                        Icons.description_outlined,
                        size: 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      hintText: 'Describe the damage...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: meterCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Damaged Meter',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: valueCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Loss Value ($currency)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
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
                if (selectedStock == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please select a cloth'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                // Save to database
                bool success = await damageDB.addDamage(
                  clothName: selectedStock!['name'] ?? '',
                  vendorName: selectedStock!['vendorName'] ?? '',
                  vendorUid: selectedStock!['vendorUid'] ?? '',
                  suid: selectedStock!['suid'] ?? '',
                  description: descriptionCtrl.text,
                  meter: double.tryParse(meterCtrl.text) ?? 0,
                  value: double.tryParse(valueCtrl.text) ?? 0,
                  date: DateTime.now().toIso8601String(),
                );

                Navigator.pop(context);

                if (success) {
                  _loadDamageData();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Damage reported successfully'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Failed to save damage'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.save),
              label: const Text('Save'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteDamage(int id) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Damage'),
        content: const Text(
          'Are you sure you want to delete this damage record?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      bool success = await damageDB.deleteDamage(id);
      if (success) {
        _loadDamageData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Damage record deleted'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    }
  }

  Future<void> _clearAllDamages() async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Damages'),
        content: const Text(
          'Are you sure you want to delete all damage records? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      bool success = await damageDB.clearAllDamages();
      if (success) {
        _loadDamageData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('All damage records cleared'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Damage Report',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (damageList.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: 'Clear All',
              onPressed: _clearAllDamages,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadVendorsAndStock();
              _loadDamageData();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary Cards
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.red,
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
                        'Total Items',
                        totalDamageItems.toString(),
                        Icons.inventory_2,
                        Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSummaryCard(
                        'Total Meter',
                        '${totalDamageMeter.toStringAsFixed(1)}m',
                        Icons.straighten,
                        Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSummaryCard(
                        'Total Loss',
                        '$currency ${totalDamageValue.toStringAsFixed(0)}',
                        Icons.money_off,
                        Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Search Bar
                TextField(
                  controller: _searchController,
                  onChanged: _filterDamage,
                  decoration: InputDecoration(
                    hintText: 'Search damaged items...',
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

          // Damage List
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredDamage.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No damage reported',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Click + to report damage',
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
                    itemCount: filteredDamage.length,
                    itemBuilder: (context, index) {
                      final item = filteredDamage[index];
                      return _buildDamageCard(item);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDamageDialog,
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Report Damage'),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: TextStyle(fontSize: 12, color: color.withOpacity(0.8)),
          ),
        ],
      ),
    );
  }

  Widget _buildDamageCard(Map<String, dynamic> item) {
    DateTime date = item['date'] is DateTime
        ? item['date']
        : DateTime.parse(item['date'].toString());
    int id = item['id'] as int? ?? 0;

    return Dismissible(
      key: Key('damage_$id'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete Damage'),
            content: const Text(
              'Are you sure you want to delete this damage record?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) async {
        await damageDB.deleteDamage(id);
        _loadDamageData();
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.broken_image,
                  color: Colors.red,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['clothName'] ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.store, size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Text(
                          item['vendorName'] ?? 'Unknown Vendor',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if ((item['description'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item['description'],
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('dd MMM yyyy').format(date),
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${((item['meter'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)}m',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$currency ${((item['value'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _deleteDamage(id),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.grey[600],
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
  }
}
