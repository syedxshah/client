import 'package:client/backend/backvender.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class VenderGrey extends StatefulWidget {
  const VenderGrey({
    super.key,
    required this.suid,
    required this.vendorUid,
    required this.name,
    required this.maxMeter,
    required this.greyTotalPrice,
    required String uid,
  });

  final String suid;
  final String vendorUid;
  final String name;
  final double maxMeter;
  final double greyTotalPrice;

  @override
  State<VenderGrey> createState() => _VenderGreyState();
}

class _VenderGreyState extends State<VenderGrey> {
  List<Map<String, dynamic>> greyList = [];
  List<Map<String, dynamic>> filteredGreyList = [];
  List<Map<String, dynamic>> vendorList = [];
  final TextEditingController _searchController = TextEditingController();
  Vender venderDB = Vender.getInstance;
  PurchasingVendorList purchasingVendorList =
      PurchasingVendorList.getInstance();
  int _entryCounter = 1;
  double _remainingMeter = 0;

  @override
  void initState() {
    super.initState();
    _remainingMeter = widget.maxMeter;
    load();
    loadVendors();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void load() async {
    // Load dying entries from backend
    List<Map<String, dynamic>> entries = await purchasingVendorList
        .getDyingEntries(widget.vendorUid, widget.suid);
    double remaining = await purchasingVendorList.getRemainingMeter(
      widget.vendorUid,
      widget.suid,
    );

    setState(() {
      greyList = entries;
      filteredGreyList = List.from(greyList);
      _remainingMeter = remaining;
      if (entries.isNotEmpty) {
        _entryCounter =
            (entries
                .map((e) => e['entryId'] as int? ?? 0)
                .reduce((a, b) => a > b ? a : b)) +
            1;
      }
    });
  }

  // Check if an entry has any child processes
  bool _hasChildProcesses(Map<String, dynamic> item) {
    int entryId = item['entryId'] as int? ?? 0;
    // Check if any entry in greyList has this entry as parent (type contains |entryId)
    for (var entry in greyList) {
      String type = (entry['type'] ?? '').toString();
      if (type.contains('|$entryId')) {
        return true;
      }
    }
    return false;
  }

  // Calculate remaining meter for an entry (original - sum of child meters)
  double _getRemainingMeter(Map<String, dynamic> item) {
    int entryId = item['entryId'] as int? ?? 0;
    double originalMeter = (item['meter'] as num?)?.toDouble() ?? 0;
    double usedMeter = 0;

    // Sum up meters from all direct child entries
    for (var entry in greyList) {
      String type = (entry['type'] ?? '').toString();
      if (type.contains('|$entryId')) {
        usedMeter += (entry['meter'] as num?)?.toDouble() ?? 0;
      }
    }

    return originalMeter - usedMeter;
  }

  Future<void> _addEntryToBackend(Map<String, dynamic> entry) async {
    // Generate ptrack for dying entries (children of grey stock)
    String ptrack = '';
    String cond = (entry['condition'] ?? '').toString().toLowerCase();

    if (cond == 'dying') {
      // Dying entries are children of the grey stock, use suid as parent ptrack
      ptrack = await purchasingVendorList.getNextPtrack(
        widget.vendorUid,
        widget.suid,
        widget.suid, // Parent is the grey stock (suid)
      );
    }

    Map<String, dynamic> result = await purchasingVendorList.addDyingEntry(
      uid: widget.vendorUid,
      suid: widget.suid,
      type: entry['type'],
      condition: entry['condition'],
      dyingVendorName: entry['dyingVendorName'],
      dyingVendorUid: entry['dyingVendorUid'],
      meter: entry['meter'],
      dyingPricePerMeter: entry['dyingPricePerMeter'],
      greyCost: entry['greyCost'],
      dyingCost: entry['dyingCost'],
      totalPrice: entry['totalPrice'],
      datetime: entry['datetime'],
      ptrack: ptrack,
    );

    if (result['success']) {
      load(); // Reload from database
    }
  }

  void loadVendors() async {
    List<Map<String, dynamic>> res = await venderDB.Showvender();
    setState(() {
      vendorList = res;
    });
  }

  Future<void> _deleteEntry(Map<String, dynamic> item) async {
    String condition = (item['condition'] ?? '').toString().toLowerCase();
    bool isShrink = condition == 'shrink';

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry'),
        content: Text(
          isShrink
              ? 'Are you sure you want to delete this entry?\nThis will also remove it from finished goods.'
              : 'Are you sure you want to delete this entry?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      int entryId = item['entryId'] as int? ?? 0;

      // If it's a shrink entry, also delete from finished goods
      if (isShrink) {
        await purchasingVendorList.deleteFinishedGoods(
          widget.vendorUid,
          entryId,
        );
      }

      bool success = await purchasingVendorList.deleteEntry(
        widget.vendorUid,
        entryId,
      );
      if (success) {
        load();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Entry deleted'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  void _showEditDialog(Map<String, dynamic> item) async {
    String condition = (item['condition'] ?? '').toString().toLowerCase();
    int entryId = item['entryId'] as int? ?? 0;
    double currentMeter = (item['meter'] as num?)?.toDouble() ?? 0;
    double currentPrice = (item['dyingPricePerMeter'] as num?)?.toDouble() ?? 0;
    String? currentVendorName = item['dyingVendorName']?.toString();
    String? currentVendorUid = item['dyingVendorUid']?.toString();

    // For shrink entries, get the description from finished goods
    String currentDescription = '';
    if (condition == 'shrink') {
      List<Map<String, dynamic>> finishedGoods = await purchasingVendorList
          .getFinishedGoods(widget.vendorUid);
      for (var fg in finishedGoods) {
        if (fg['entryId'] == entryId) {
          currentDescription = fg['description']?.toString() ?? '';
          break;
        }
      }
    }

    final meterCtrl = TextEditingController(text: currentMeter.toString());
    final priceCtrl = TextEditingController(text: currentPrice.toString());
    final descriptionCtrl = TextEditingController(text: currentDescription);
    String? selectedVendorName = currentVendorName;
    String? selectedVendorUid = currentVendorUid;

    String conditionLabel = condition == 'dying'
        ? 'Dying'
        : condition == 'kari'
        ? 'Kari'
        : condition == 'print'
        ? 'Print'
        : 'Shrink';

    Color conditionColor = condition == 'dying'
        ? Colors.orange
        : condition == 'kari'
        ? Colors.purple
        : condition == 'print'
        ? Colors.teal
        : Colors.green;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          double meter = double.tryParse(meterCtrl.text) ?? 0;
          double price = double.tryParse(priceCtrl.text) ?? 0;
          double total = meter * price;

          Future<void> selectVendor() async {
            final result = await showDialog<Map<String, String>>(
              context: dialogContext,
              builder: (vendorDialogContext) {
                List<Map<String, dynamic>> filteredVendors = List.from(
                  vendorList,
                );
                TextEditingController searchCtrl = TextEditingController();
                return StatefulBuilder(
                  builder: (ctx, setVendorDialogState) {
                    return AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      title: Text('Select $conditionLabel Vendor'),
                      content: SizedBox(
                        width: double.maxFinite,
                        height: 350,
                        child: Column(
                          children: [
                            TextField(
                              controller: searchCtrl,
                              autofocus: true,
                              onChanged: (query) {
                                setVendorDialogState(() {
                                  filteredVendors = vendorList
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
                                hintText: 'Search vendor...',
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
                                      itemBuilder: (ctx, i) {
                                        final vendor = filteredVendors[i];
                                        return ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: conditionColor
                                                .withOpacity(0.2),
                                            child: Text(
                                              vendor['name']
                                                  .toString()
                                                  .substring(0, 1)
                                                  .toUpperCase(),
                                            ),
                                          ),
                                          title: Text(vendor['name'] ?? ''),
                                          subtitle: Text(
                                            'UID: ${vendor['uid']}',
                                          ),
                                          onTap: () {
                                            Navigator.pop(vendorDialogContext, {
                                              'name': vendor['name'].toString(),
                                              'uid': vendor['uid'].toString(),
                                            });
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
                          onPressed: () => Navigator.pop(vendorDialogContext),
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
                selectedVendorName = result['name'];
                selectedVendorUid = result['uid'];
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Text('Edit $conditionLabel Entry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (condition != 'shrink')
                    InkWell(
                      onTap: selectVendor,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: '$conditionLabel Vendor',
                          prefixIcon: const Icon(Icons.person),
                          border: const OutlineInputBorder(),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                selectedVendorName ?? 'Select Vendor',
                                style: TextStyle(
                                  color: selectedVendorName != null
                                      ? Colors.black
                                      : Colors.grey,
                                ),
                              ),
                            ),
                            const Icon(Icons.arrow_drop_down),
                          ],
                        ),
                      ),
                    ),
                  if (condition != 'shrink') const SizedBox(height: 12),
                  // Description field for shrink entries
                  if (condition == 'shrink')
                    TextField(
                      controller: descriptionCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        prefixIcon: Icon(Icons.description),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  if (condition == 'shrink') const SizedBox(height: 12),
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: condition == 'shrink'
                          ? 'After Shrink (meters)'
                          : 'Meter',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (condition != 'shrink') const SizedBox(height: 12),
                  if (condition != 'shrink')
                    TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: '$conditionLabel Price (per meter)',
                        prefixIcon: const Icon(Icons.currency_rupee),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  if (condition != 'shrink') const SizedBox(height: 12),
                  if (condition != 'shrink')
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: conditionColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$conditionLabel Cost:',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '₹${total.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: conditionColor,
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: conditionColor,
                ),
                onPressed: () async {
                  String currentDateTime = DateFormat(
                    'yyyy-MM-dd hh:mm a',
                  ).format(DateTime.now());

                  double meterVal = double.tryParse(meterCtrl.text) ?? 0;
                  double priceVal = double.tryParse(priceCtrl.text) ?? 0;
                  double totalVal = meterVal * priceVal;

                  bool success = await purchasingVendorList.updateEntry(
                    uid: widget.vendorUid,
                    entryId: entryId,
                    dyingVendorName: selectedVendorName ?? '',
                    dyingVendorUid: selectedVendorUid ?? '',
                    meter: meterVal,
                    pricePerMeter: priceVal,
                    totalPrice: totalVal,
                    datetime: currentDateTime,
                  );

                  // If shrink entry, also update finished goods
                  if (condition == 'shrink' && success) {
                    double dyingCost =
                        (item['dyingCost'] as num?)?.toDouble() ?? 0;
                    double perMeter = meterVal > 0 ? dyingCost / meterVal : 0;
                    await purchasingVendorList.updateFinishedGoods(
                      vendorUid: widget.vendorUid,
                      entryId: entryId,
                      description: descriptionCtrl.text.isNotEmpty
                          ? descriptionCtrl.text
                          : widget.name,
                      totalMeter: meterVal,
                      totalPrice: dyingCost,
                      perMeter: perMeter,
                      datetime: currentDateTime,
                    );
                  }

                  Navigator.pop(dialogContext);
                  if (success) {
                    load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$conditionLabel entry updated'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                child: const Text(
                  'Update',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showProcessDialog(Map<String, dynamic> item) async {
    String currentCondition = (item['condition'] ?? '')
        .toString()
        .toLowerCase();

    // Only hide the current entry's own condition type
    bool hideKari = currentCondition == 'kari';
    bool hidePrint = currentCondition == 'print';
    bool hideShrink = currentCondition == 'shrink';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('Select Process'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Kari option - always show unless current entry is kari
            if (!hideKari)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.purple,
                  child: Icon(Icons.color_lens, color: Colors.white),
                ),
                title: const Text('Kari'),
                subtitle: const Text('Add kari process'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.pop(dialogContext);
                  _showKariDialog(item);
                },
              ),
            if (!hideKari && (!hidePrint || !hideShrink)) const Divider(),
            // Print option - always show unless current entry is print
            if (!hidePrint)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.teal,
                  child: Icon(Icons.format_paint, color: Colors.white),
                ),
                title: const Text('Print'),
                subtitle: const Text('Add print process'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.pop(dialogContext);
                  _showPrintDialog(item);
                },
              ),
            if (!hidePrint && !hideShrink) const Divider(),
            // Shrink option - always show unless current entry is shrink
            if (!hideShrink)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.red,
                  child: Icon(Icons.compress, color: Colors.white),
                ),
                title: const Text('Shrink'),
                subtitle: const Text('Record shrink'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.pop(dialogContext);
                  _showShrinkDialog(item);
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showKariDialog(Map<String, dynamic> item) {
    double maxMeter = _getRemainingMeter(item);
    final meterCtrl = TextEditingController(text: maxMeter.toString());
    final perMeterPriceCtrl = TextEditingController();
    double selectedMeter = maxMeter;
    double perMeterPrice = 0;
    double kariCost = 0;
    double totalPrice = (item['totalPrice'] as num?)?.toDouble() ?? 0;
    String? selectedVendorName;
    String? selectedVendorUid;

    String currentDateTime = DateFormat(
      'yyyy-MM-dd hh:mm a',
    ).format(DateTime.now());

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          void calculatePrices() {
            selectedMeter = double.tryParse(meterCtrl.text) ?? 0;
            perMeterPrice = double.tryParse(perMeterPriceCtrl.text) ?? 0;
            kariCost = perMeterPrice * selectedMeter;
            setDialogState(() {});
          }

          Future<void> selectVendor() async {
            final result = await showDialog<Map<String, String>>(
              context: dialogContext,
              builder: (vendorDialogContext) {
                List<Map<String, dynamic>> filteredVendors = List.from(
                  vendorList,
                );
                TextEditingController searchCtrl = TextEditingController();
                return StatefulBuilder(
                  builder: (ctx, setVendorDialogState) {
                    return AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      title: const Text('Select Kari Vendor'),
                      content: SizedBox(
                        width: double.maxFinite,
                        height: 350,
                        child: Column(
                          children: [
                            TextField(
                              controller: searchCtrl,
                              autofocus: true,
                              onChanged: (query) {
                                setVendorDialogState(() {
                                  filteredVendors = vendorList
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
                                hintText: 'Search vendor...',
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
                                      itemBuilder: (ctx, i) {
                                        final vendor = filteredVendors[i];
                                        return ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: Colors.purple[100],
                                            child: Text(
                                              vendor['name']
                                                  .toString()
                                                  .substring(0, 1)
                                                  .toUpperCase(),
                                            ),
                                          ),
                                          title: Text(vendor['name'] ?? ''),
                                          subtitle: Text(
                                            'UID: ${vendor['uid']}',
                                          ),
                                          onTap: () {
                                            Navigator.pop(vendorDialogContext, {
                                              'name': vendor['name'].toString(),
                                              'uid': vendor['uid'].toString(),
                                            });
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
                          onPressed: () => Navigator.pop(vendorDialogContext),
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
                selectedVendorName = result['name'];
                selectedVendorUid = result['uid'];
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Kari Process'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Meter (editable)
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: InputDecoration(
                      labelText: 'Meter (max: ${maxMeter.toStringAsFixed(2)})',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Vendor selection
                  InkWell(
                    onTap: selectVendor,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Kari Vendor',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              selectedVendorName ?? 'Select Vendor',
                              style: TextStyle(
                                color: selectedVendorName != null
                                    ? Colors.black
                                    : Colors.grey,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Kari price per meter
                  TextField(
                    controller: perMeterPriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: const InputDecoration(
                      labelText: 'Kari Price (per meter)',
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Kari cost
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Kari Cost:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹${kariCost.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.purple.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // New total
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'New Total:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹${(totalPrice + kariCost).toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo.shade700,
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Skip'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                onPressed: () async {
                  if (selectedVendorName != null &&
                      perMeterPriceCtrl.text.isNotEmpty) {
                    int parentEntryId = item['entryId'] as int? ?? 0;
                    String parentPtrack = (item['ptrack'] ?? widget.suid)
                        .toString();
                    String typeWithParent =
                        '${item['type'] ?? widget.name}|$parentEntryId';

                    // Generate ptrack for child entry
                    String childPtrack = await purchasingVendorList
                        .getNextPtrack(
                          widget.vendorUid,
                          widget.suid,
                          parentPtrack,
                        );

                    await purchasingVendorList.addDyingEntry(
                      uid: widget.vendorUid,
                      suid: widget.suid,
                      type: typeWithParent,
                      condition: 'kari',
                      dyingVendorName: selectedVendorName!,
                      dyingVendorUid: selectedVendorUid ?? '',
                      meter: selectedMeter,
                      dyingPricePerMeter: perMeterPrice,
                      greyCost: 0,
                      dyingCost: kariCost,
                      totalPrice: totalPrice + kariCost,
                      datetime: currentDateTime,
                      ptrack: childPtrack,
                    );
                    Navigator.pop(dialogContext);
                    load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Kari added: ₹${kariCost.toStringAsFixed(2)}',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                child: const Text(
                  'Save',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showPrintDialog(Map<String, dynamic> item) {
    double maxMeter = _getRemainingMeter(item);
    final meterCtrl = TextEditingController(text: maxMeter.toString());
    final perMeterPriceCtrl = TextEditingController();
    double selectedMeter = maxMeter;
    double perMeterPrice = 0;
    double printCost = 0;
    double totalPrice = (item['totalPrice'] as num?)?.toDouble() ?? 0;
    String? selectedVendorName;
    String? selectedVendorUid;

    String currentDateTime = DateFormat(
      'yyyy-MM-dd hh:mm a',
    ).format(DateTime.now());

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          void calculatePrices() {
            selectedMeter = double.tryParse(meterCtrl.text) ?? 0;
            perMeterPrice = double.tryParse(perMeterPriceCtrl.text) ?? 0;
            printCost = perMeterPrice * selectedMeter;
            setDialogState(() {});
          }

          Future<void> selectVendor() async {
            final result = await showDialog<Map<String, String>>(
              context: dialogContext,
              builder: (vendorDialogContext) {
                List<Map<String, dynamic>> filteredVendors = List.from(
                  vendorList,
                );
                TextEditingController searchCtrl = TextEditingController();
                return StatefulBuilder(
                  builder: (ctx, setVendorDialogState) {
                    return AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      title: const Text('Select Print Vendor'),
                      content: SizedBox(
                        width: double.maxFinite,
                        height: 350,
                        child: Column(
                          children: [
                            TextField(
                              controller: searchCtrl,
                              autofocus: true,
                              onChanged: (query) {
                                setVendorDialogState(() {
                                  filteredVendors = vendorList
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
                                hintText: 'Search vendor...',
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
                                      itemBuilder: (ctx, i) {
                                        final vendor = filteredVendors[i];
                                        return ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: Colors.teal[100],
                                            child: Text(
                                              vendor['name']
                                                  .toString()
                                                  .substring(0, 1)
                                                  .toUpperCase(),
                                            ),
                                          ),
                                          title: Text(vendor['name'] ?? ''),
                                          subtitle: Text(
                                            'UID: ${vendor['uid']}',
                                          ),
                                          onTap: () {
                                            Navigator.pop(vendorDialogContext, {
                                              'name': vendor['name'].toString(),
                                              'uid': vendor['uid'].toString(),
                                            });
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
                          onPressed: () => Navigator.pop(vendorDialogContext),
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
                selectedVendorName = result['name'];
                selectedVendorUid = result['uid'];
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Print Process'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Meter (editable)
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: InputDecoration(
                      labelText: 'Meter (max: ${maxMeter.toStringAsFixed(2)})',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Vendor selection
                  InkWell(
                    onTap: selectVendor,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Print Vendor',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              selectedVendorName ?? 'Select Vendor',
                              style: TextStyle(
                                color: selectedVendorName != null
                                    ? Colors.black
                                    : Colors.grey,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Print price per meter
                  TextField(
                    controller: perMeterPriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: const InputDecoration(
                      labelText: 'Print Price (per meter)',
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Print cost
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Print Cost:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹${printCost.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.teal.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // New total
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'New Total:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹${(totalPrice + printCost).toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo.shade700,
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Skip'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                onPressed: () async {
                  if (selectedVendorName != null &&
                      perMeterPriceCtrl.text.isNotEmpty) {
                    int parentEntryId = item['entryId'] as int? ?? 0;
                    String parentPtrack = (item['ptrack'] ?? widget.suid)
                        .toString();
                    String typeWithParent =
                        '${item['type'] ?? widget.name}|$parentEntryId';

                    // Generate ptrack for child entry
                    String childPtrack = await purchasingVendorList
                        .getNextPtrack(
                          widget.vendorUid,
                          widget.suid,
                          parentPtrack,
                        );

                    await purchasingVendorList.addDyingEntry(
                      uid: widget.vendorUid,
                      suid: widget.suid,
                      type: typeWithParent,
                      condition: 'print',
                      dyingVendorName: selectedVendorName!,
                      dyingVendorUid: selectedVendorUid ?? '',
                      meter: selectedMeter,
                      dyingPricePerMeter: perMeterPrice,
                      greyCost: 0,
                      dyingCost: printCost,
                      totalPrice: totalPrice + printCost,
                      datetime: currentDateTime,
                      ptrack: childPtrack,
                    );
                    Navigator.pop(dialogContext);
                    load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Print added: ₹${printCost.toStringAsFixed(2)}',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                child: const Text(
                  'Save',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showShrinkDialog(Map<String, dynamic> item) async {
    double maxMeter = _getRemainingMeter(item);
    final originalMeterCtrl = TextEditingController(text: maxMeter.toString());
    final afterShrinkCtrl = TextEditingController();
    double originalMeter = maxMeter;
    double shrinkMeter = 0;
    double shrinkPercentage = 0;

    // Use selected item's totalPrice (already includes grey + all process costs in chain)
    double cumulativeCost = (item['totalPrice'] as num?)?.toDouble() ?? 0;

    // Build default description from parent chain
    String typeChain = (item['type'] ?? widget.name).toString();
    String defaultDescription = await purchasingVendorList
        .buildDescriptionChain(widget.vendorUid, widget.suid, typeChain);

    // If empty, use condition chain
    if (defaultDescription.isEmpty) {
      String condition = (item['condition'] ?? '').toString();
      if (condition.isNotEmpty && condition.toLowerCase() != 'grey') {
        defaultDescription =
            '${condition[0].toUpperCase()}${condition.substring(1).toLowerCase()} + ${widget.name}';
      } else {
        defaultDescription = widget.name;
      }
    }

    final descriptionCtrl = TextEditingController(text: defaultDescription);

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          void calculateShrink() {
            originalMeter = double.tryParse(originalMeterCtrl.text) ?? 0;
            double afterShrink = double.tryParse(afterShrinkCtrl.text) ?? 0;
            shrinkMeter = originalMeter - afterShrink;
            if (originalMeter > 0) {
              shrinkPercentage = (shrinkMeter / originalMeter) * 100;
            }
            setDialogState(() {});
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Shrink Entry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Description field
                  TextField(
                    controller: descriptionCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      prefixIcon: Icon(Icons.description),
                      border: OutlineInputBorder(),
                      hintText: 'e.g., Kari + Print + Cloth Name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Original meter (editable)
                  TextField(
                    controller: originalMeterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculateShrink(),
                    decoration: InputDecoration(
                      labelText:
                          'Original Meter (max: ${maxMeter.toStringAsFixed(2)})',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // After shrink input
                  TextField(
                    controller: afterShrinkCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculateShrink(),
                    decoration: const InputDecoration(
                      labelText: 'After Shrink (meters)',
                      prefixIcon: Icon(Icons.compress),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Shrink meter (calculated)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Shrink:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${shrinkMeter.toStringAsFixed(2)} m (${shrinkPercentage.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Cost per meter after shrink
                  Builder(
                    builder: (context) {
                      double afterShrink =
                          double.tryParse(afterShrinkCtrl.text) ?? 0;
                      double costPerMeter = afterShrink > 0
                          ? cumulativeCost / afterShrink
                          : 0;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade300),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total Cost:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  '₹${cumulativeCost.toStringAsFixed(2)}',
                                  style: const TextStyle(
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
                                  'Cost/Meter:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  '₹${costPerMeter.toStringAsFixed(2)}/m',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Colors.green.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  if (afterShrinkCtrl.text.isNotEmpty) {
                    double afterShrink =
                        double.tryParse(afterShrinkCtrl.text) ?? 0;
                    String currentDateTime = DateFormat(
                      'yyyy-MM-dd hh:mm a',
                    ).format(DateTime.now());
                    int parentEntryId = item['entryId'] as int? ?? 0;
                    String parentPtrack = (item['ptrack'] ?? widget.suid)
                        .toString();
                    String typeWithParent =
                        '${item['type'] ?? widget.name}|$parentEntryId';

                    // Generate ptrack for shrink entry
                    String childPtrack = await purchasingVendorList
                        .getNextPtrack(
                          widget.vendorUid,
                          widget.suid,
                          parentPtrack,
                        );

                    // Calculate cost per meter for shrink entry
                    double costPerMeter = afterShrink > 0
                        ? cumulativeCost / afterShrink
                        : 0;

                    Map<String, dynamic> result = await purchasingVendorList
                        .addDyingEntry(
                          uid: widget.vendorUid,
                          suid: widget.suid,
                          type: typeWithParent,
                          condition: 'shrink',
                          dyingVendorName: 'Shrink',
                          dyingVendorUid: '',
                          meter: afterShrink,
                          dyingPricePerMeter: shrinkPercentage,
                          greyCost: originalMeter,
                          dyingCost: cumulativeCost,
                          totalPrice: costPerMeter,
                          datetime: currentDateTime,
                          ptrack: childPtrack,
                        );

                    // Add to finished goods table
                    if (result['success'] == true) {
                      int newEntryId = result['id'] as int? ?? 0;
                      await purchasingVendorList.addFinishedGoods(
                        vendorUid: widget.vendorUid,
                        suid: widget.suid,
                        entryId: newEntryId,
                        name: widget.name,
                        description: descriptionCtrl.text,
                        totalMeter: afterShrink,
                        totalPrice: cumulativeCost,
                        perMeter: costPerMeter,
                        datetime: currentDateTime,
                      );
                    }

                    Navigator.pop(dialogContext);
                    load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Shrink recorded: ${shrinkMeter.toStringAsFixed(2)}m (${shrinkPercentage.toStringAsFixed(1)}%)',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                child: const Text(
                  'Save',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _filterGrey(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredGreyList = List.from(greyList);
      } else {
        filteredGreyList = greyList.where((item) {
          final entryId = (item['entryId'] ?? '').toString().toLowerCase();
          final vendorName = (item['dyingVendorName'] ?? '')
              .toString()
              .toLowerCase();
          final condition = (item['condition'] ?? '').toString().toLowerCase();
          final searchLower = query.toLowerCase();
          return entryId.contains(searchLower) ||
              vendorName.contains(searchLower) ||
              condition.contains(searchLower);
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.name} - Grey Stock'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Stock Info Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Colors.indigo,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SUID: #${widget.suid}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Type: ${widget.name}',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  'Remaining: ${_remainingMeter.toStringAsFixed(1)} / ${widget.maxMeter} meters',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                // Search bar
                TextField(
                  controller: _searchController,
                  onChanged: _filterGrey,
                  decoration: InputDecoration(
                    hintText: 'Search entries...',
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
                              _filterGrey('');
                            },
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          // Grey list
          Expanded(
            child: filteredGreyList.isEmpty
                ? Center(
                    child: Text(
                      greyList.isEmpty
                          ? 'No entries yet for this stock.'
                          : 'No matching entries found.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredGreyList.length,
                    itemBuilder: (context, index) {
                      final item = filteredGreyList[index];
                      String entryId = '#${item['entryId'] ?? '0'}';
                      String condition = (item['condition'] ?? 'dying')
                          .toString()
                          .toLowerCase();

                      // Get color based on condition
                      Color conditionColor;
                      Color badgeColor;
                      String vendorLabel;
                      String priceLabel;
                      String costLabel;

                      // Check if entry is completed (has shrink)
                      bool isFinalEntry = condition == 'shrink';
                      bool isDyingEntry = condition == 'dying';

                      // Extract clean type name (remove parentId if present)
                      String typeDisplay = (item['type'] ?? '').toString();
                      if (typeDisplay.contains('|')) {
                        typeDisplay = typeDisplay.split('|')[0];
                      }

                      switch (condition) {
                        case 'kari':
                          conditionColor = Colors.purple;
                          badgeColor = Colors.purple.shade100;
                          vendorLabel = 'Kari Vendor';
                          priceLabel = 'Kari Price';
                          costLabel = 'Kari Cost';
                          break;
                        case 'print':
                          conditionColor = Colors.teal;
                          badgeColor = Colors.teal.shade100;
                          vendorLabel = 'Print Vendor';
                          priceLabel = 'Print Price';
                          costLabel = 'Print Cost';
                          break;
                        case 'shrink':
                          conditionColor = Colors.green;
                          badgeColor = Colors.green.shade100;
                          vendorLabel = 'Original Meter';
                          priceLabel = 'Shrink %';
                          costLabel = 'Shrink Meter';
                          break;
                        default:
                          conditionColor = Colors.orange;
                          badgeColor = Colors.orange.shade100;
                          vendorLabel = 'Dying Vendor';
                          priceLabel = 'Dying Price';
                          costLabel = 'Dying Cost';
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                backgroundColor: conditionColor,
                                child: Text(
                                  entryId,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      typeDisplay,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(
                                          'SUID: #${item['suid']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w500,
                                            color: Colors.indigo,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade200,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            'Track: ${item['ptrack'] ?? ''}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black54,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '$vendorLabel: ${item['dyingVendorName']}',
                                      style: TextStyle(color: conditionColor),
                                    ),
                                    condition == 'shrink'
                                        ? Text(
                                            'After Shrink: ${item['meter']} m',
                                          )
                                        : Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text('Meter: ${item['meter']}'),
                                              if (_getRemainingMeter(item) <
                                                  (item['meter'] as num?)!
                                                      .toDouble())
                                                Text(
                                                  'Remaining: ${_getRemainingMeter(item).toStringAsFixed(2)} m',
                                                  style: TextStyle(
                                                    color:
                                                        _getRemainingMeter(
                                                              item,
                                                            ) >
                                                            0
                                                        ? Colors.green.shade700
                                                        : Colors.grey,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                            ],
                                          ),
                                    condition == 'shrink'
                                        ? Text(
                                            '$priceLabel: ${(item['dyingPricePerMeter'] as double).toStringAsFixed(1)}%',
                                          )
                                        : Text(
                                            '$priceLabel: ₹${item['dyingPricePerMeter']}/m',
                                          ),
                                    condition == 'shrink'
                                        ? Text(
                                            'Original: ${(item['greyCost'] as double).toStringAsFixed(2)} m',
                                          )
                                        : Text(
                                            'Grey Cost: ₹${(item['greyCost'] as double).toStringAsFixed(2)}',
                                          ),
                                    condition == 'shrink'
                                        ? Text(
                                            'Total Cost: ₹${(item['dyingCost'] as double).toStringAsFixed(2)}',
                                          )
                                        : Text(
                                            '$costLabel: ₹${(item['dyingCost'] as double).toStringAsFixed(2)}',
                                          ),
                                    condition == 'shrink'
                                        ? Container(
                                            margin: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.green.shade100,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'Cost/Meter: ₹${(item['totalPrice'] as double).toStringAsFixed(2)}/m',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.green.shade800,
                                                fontSize: 14,
                                              ),
                                            ),
                                          )
                                        : Text(
                                            'Total: ₹${(item['totalPrice'] as double).toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.indigo,
                                            ),
                                          ),
                                    Text('Date: ${item['datetime'] ?? ''}'),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: badgeColor,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            condition.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: conditionColor,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        if (isFinalEntry)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.green.shade100,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              '✓ FINAL',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.green,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Show + button only if not shrink and has remaining meter
                                  if (!isFinalEntry &&
                                      _getRemainingMeter(item) > 0)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.add_circle,
                                        color: Colors.indigo,
                                        size: 28,
                                      ),
                                      onPressed: () {
                                        _showProcessDialog(item);
                                      },
                                    ),
                                  // Edit button only when there's stock (meter > 0)
                                  if (((item['meter'] as num?)?.toDouble() ??
                                          0) >
                                      0)
                                    IconButton(
                                      icon: Icon(
                                        Icons.edit,
                                        color: Colors.blue.shade400,
                                        size: 24,
                                      ),
                                      onPressed: () {
                                        _showEditDialog(item);
                                      },
                                    ),
                                  // Delete button for all entries
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete,
                                      color: Colors.red.shade400,
                                      size: 24,
                                    ),
                                    onPressed: () {
                                      _deleteEntry(item);
                                    },
                                  ),
                                ],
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
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addEntry',
        onPressed: _showAddDyingEntryDialog,
        backgroundColor: Colors.indigo,
        icon: const Icon(Icons.add),
        label: const Text('Add Entry'),
      ),
    );
  }

  void _showAddDyingEntryDialog() {
    if (_remainingMeter <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No remaining meters available for dying'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final meterCtrl = TextEditingController(text: _remainingMeter.toString());
    final perMeterPriceCtrl = TextEditingController();
    double selectedMeter = _remainingMeter;
    double perMeterPrice = 0;
    double dyingCost = 0;
    double greyPricePerMeter = widget.maxMeter > 0
        ? widget.greyTotalPrice / widget.maxMeter
        : 0;
    double greyClothCost = greyPricePerMeter * _remainingMeter;
    double totalPrice = greyClothCost;
    String? selectedVendorName;
    String? selectedVendorUid;

    String currentDateTime = DateFormat(
      'yyyy-MM-dd hh:mm a',
    ).format(DateTime.now());

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          void calculatePrices() {
            selectedMeter = double.tryParse(meterCtrl.text) ?? 0;
            perMeterPrice = double.tryParse(perMeterPriceCtrl.text) ?? 0;
            dyingCost = perMeterPrice * selectedMeter;
            greyClothCost = greyPricePerMeter * selectedMeter;
            totalPrice = greyClothCost + dyingCost;
            setDialogState(() {});
          }

          Future<void> selectVendor() async {
            final result = await showDialog<Map<String, String>>(
              context: dialogContext,
              builder: (vendorDialogContext) {
                List<Map<String, dynamic>> filteredVendors = List.from(
                  vendorList,
                );
                TextEditingController searchCtrl = TextEditingController();
                return StatefulBuilder(
                  builder: (ctx, setVendorDialogState) {
                    return AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      title: const Text('Select Dying Vendor'),
                      content: SizedBox(
                        width: double.maxFinite,
                        height: 350,
                        child: Column(
                          children: [
                            TextField(
                              controller: searchCtrl,
                              autofocus: true,
                              onChanged: (query) {
                                setVendorDialogState(() {
                                  filteredVendors = vendorList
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
                                hintText: 'Search vendor...',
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
                                      itemBuilder: (ctx, i) {
                                        final vendor = filteredVendors[i];
                                        return ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: Colors.orange[100],
                                            child: Text(
                                              vendor['name']
                                                  .toString()
                                                  .substring(0, 1)
                                                  .toUpperCase(),
                                              style: const TextStyle(
                                                color: Colors.orange,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          title: Text(
                                            vendor['name'] as String,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          subtitle: Text(
                                            vendor['phone']?.toString() ?? '',
                                          ),
                                          onTap: () {
                                            Navigator.pop(vendorDialogContext, {
                                              'name': vendor['name'] as String,
                                              'uid': vendor['uid'] as String,
                                            });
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
                          onPressed: () => Navigator.pop(vendorDialogContext),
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
                selectedVendorName = result['name'];
                selectedVendorUid = result['uid'];
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Add Dying Entry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Stock Info (read-only)
                  TextField(
                    controller: TextEditingController(text: '#${widget.suid}'),
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'SUID',
                      prefixIcon: Icon(Icons.tag),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: TextEditingController(text: widget.name),
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Cloth Type',
                      prefixIcon: Icon(Icons.checkroom),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Vendor Selection with search
                  InkWell(
                    onTap: selectVendor,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Dying Vendor',
                        prefixIcon: Icon(Icons.store, color: Colors.orange),
                        border: OutlineInputBorder(),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            selectedVendorName ?? 'Select vendor...',
                            style: TextStyle(
                              color: selectedVendorName == null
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
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  // Max Meter (editable with default max value)
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Meter for Dying',
                      helperText:
                          'Max: ${_remainingMeter.toStringAsFixed(1)} meters | Grey: ₹${greyPricePerMeter.toStringAsFixed(2)}/m',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => calculatePrices(),
                  ),
                  const SizedBox(height: 12),
                  // Grey Cloth Cost (calculated based on selected meter)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Grey Cost (${selectedMeter.toStringAsFixed(1)}m × ₹${greyPricePerMeter.toStringAsFixed(2)}):',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '₹${greyClothCost.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Per Meter Dying Price
                  TextField(
                    controller: perMeterPriceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Dying Price (per meter)',
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => calculatePrices(),
                  ),
                  const SizedBox(height: 12),
                  // Dying Cost
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Dying Cost (${selectedMeter.toStringAsFixed(1)}m × ₹${perMeterPrice.toStringAsFixed(2)}):',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '₹${dyingCost.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Total Price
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
                          'Total Price:',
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                onPressed: () async {
                  if (selectedVendorName != null &&
                      selectedMeter > 0 &&
                      selectedMeter <= _remainingMeter &&
                      perMeterPrice > 0) {
                    // Create dying entry
                    final entry = {
                      'entryId': _entryCounter,
                      'suid': widget.suid,
                      'type': widget.name,
                      'condition': 'Dying',
                      'dyingVendorName': selectedVendorName,
                      'dyingVendorUid': selectedVendorUid ?? '',
                      'meter': selectedMeter,
                      'dyingPricePerMeter': perMeterPrice,
                      'greyCost': greyClothCost,
                      'dyingCost': dyingCost,
                      'totalPrice': totalPrice,
                      'datetime': currentDateTime,
                    };

                    Navigator.pop(dialogContext);
                    await _addEntryToBackend(entry);

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '✓ Dying entry added - ${selectedMeter}m @ ₹${perMeterPrice}/m to $selectedVendorName',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          selectedVendorName == null
                              ? 'Please select a dying vendor'
                              : selectedMeter > _remainingMeter
                              ? 'Meter cannot exceed ${_remainingMeter.toStringAsFixed(1)}'
                              : 'Please fill all fields correctly',
                        ),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  }
                },
                child: const Text('Add', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }
}
