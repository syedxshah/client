import 'package:client/backend/backvender.dart';
import 'package:client/backend/bcash.dart';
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
  List<Map<String, dynamic>> packedItems =
      []; // Items packed but not yet finished
  List<int> shrinkInFinishedGoodsIds =
      []; // Track which shrink entries are in finished goods
  List<int> shrinkInPackedIds =
      []; // Track which shrink entries are in packed items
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

    // Load finished goods to track which shrink entries are in finished goods
    List<Map<String, dynamic>> finishedGoods = await purchasingVendorList
        .getFinishedGoods(widget.vendorUid);
    List<int> finishedGoodsEntryIds = finishedGoods.map((fg) {
      var rawId = fg['entryId'];
      if (rawId is int) return rawId;
      return int.tryParse(rawId?.toString() ?? '') ?? 0;
    }).toList();

    // Load packed items to track which shrink entries are packed but not finished
    List<Map<String, dynamic>> packed = await purchasingVendorList
        .getPackedItemsBySuid(widget.vendorUid, widget.suid);
    List<int> packedEntryIds = packed.map((p) {
      var rawId = p['shrinkEntryId'];
      if (rawId is int) return rawId;
      return int.tryParse(rawId?.toString() ?? '') ?? 0;
    }).toList();

    setState(() {
      greyList = entries;
      filteredGreyList = List.from(greyList);
      _remainingMeter = remaining;
      shrinkInFinishedGoodsIds = finishedGoodsEntryIds;
      shrinkInPackedIds = packedEntryIds;
      packedItems = packed;
      if (entries.isNotEmpty) {
        _entryCounter =
            (entries
                .map((e) {
                  var rawId = e['entryId'];
                  if (rawId is int) return rawId;
                  return int.tryParse(rawId?.toString() ?? '') ?? 0;
                })
                .reduce((a, b) => a > b ? a : b)) +
            1;
      }
    });
  }

  // Check if an entry has any child processes
  // ignore: unused_element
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
        String condition = (entry['condition'] ?? '').toString().toLowerCase();
        // For shrink entries, use greyCost (original meter sent) not meter (after shrink)
        // This ensures remaining = total - originalSent, not total - afterShrink
        if (condition == 'shrink') {
          usedMeter += (entry['greyCost'] as num?)?.toDouble() ?? 0;
        } else {
          usedMeter += (entry['meter'] as num?)?.toDouble() ?? 0;
        }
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
    // Handle entryId as either int or dynamic type from database
    int entryId = 0;
    var rawId = item['entryId'];
    if (rawId is int) {
      entryId = rawId;
    } else if (rawId != null) {
      entryId = int.tryParse(rawId.toString()) ?? 0;
    }

    if (entryId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error: Invalid entry ID'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Check if shrink entry is in finished goods
    bool isInFinishedGoods = false;
    if (isShrink) {
      List<Map<String, dynamic>> finishedGoods = await purchasingVendorList
          .getFinishedGoods(widget.vendorUid);
      isInFinishedGoods = finishedGoods.any((fg) => fg['entryId'] == entryId);
    }

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry'),
        content: Text(
          isShrink && isInFinishedGoods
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
      // If it's a shrink entry and in finished goods, delete from finished goods
      if (isShrink && isInFinishedGoods) {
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

    // For shrink entries, get the description from finished goods and check if it exists
    String currentDescription = '';
    bool isInFinishedGoods = false;
    if (condition == 'shrink') {
      List<Map<String, dynamic>> finishedGoods = await purchasingVendorList
          .getFinishedGoods(widget.vendorUid);
      for (var fg in finishedGoods) {
        if (fg['entryId'] == entryId) {
          currentDescription = fg['description']?.toString() ?? '';
          isInFinishedGoods = true;
          break;
        }
      }
    }
    bool sendToFinishedGoods = isInFinishedGoods;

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
                  // Send to Finished Goods toggle for shrink entries
                  if (condition == 'shrink') ...[
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () {
                        setDialogState(() {
                          sendToFinishedGoods = !sendToFinishedGoods;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: sendToFinishedGoods
                              ? Colors.blue.shade50
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: sendToFinishedGoods
                                ? Colors.blue.shade400
                                : Colors.grey.shade300,
                            width: sendToFinishedGoods ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              sendToFinishedGoods
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              color: sendToFinishedGoods
                                  ? Colors.blue.shade700
                                  : Colors.grey,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isInFinishedGoods
                                        ? 'In Finished Goods'
                                        : 'Send to Finished Goods',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: sendToFinishedGoods
                                          ? Colors.blue.shade700
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                  Text(
                                    isInFinishedGoods
                                        ? 'Currently in ready stock'
                                        : 'Add this item to ready stock',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (sendToFinishedGoods)
                              Icon(
                                Icons.inventory_2,
                                color: Colors.blue.shade700,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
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
                  backgroundColor: condition == 'shrink' && sendToFinishedGoods
                      ? Colors.blue
                      : conditionColor,
                ),
                onPressed: () async {
                  String currentDateTime = DateFormat(
                    'yyyy-MM-dd hh:mm a',
                  ).format(DateTime.now());

                  double meterVal = double.tryParse(meterCtrl.text) ?? 0;
                  double priceVal = double.tryParse(priceCtrl.text) ?? 0;

                  // For shrink entries, totalPrice stores the TOTAL cumulative cost (not per meter)
                  // Formula: perMeter = totalCost / meterAfterShrink
                  // For other entries, totalVal = meter * price
                  double originalTotalCost =
                      (item['totalPrice'] as num?)?.toDouble() ?? 0;
                  double totalVal = condition == 'shrink'
                      ? originalTotalCost // Keep original total cost for shrink (doesn't change)
                      : meterVal * priceVal;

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

                  // If shrink entry, handle finished goods based on toggle
                  if (condition == 'shrink' && success) {
                    // For shrink: perMeter = totalCost / meterAfterShrink
                    // Total cost stays the same, per meter recalculates based on new meters
                    double totalCost = originalTotalCost;
                    double perMeter = meterVal > 0 ? totalCost / meterVal : 0;

                    if (sendToFinishedGoods && !isInFinishedGoods) {
                      // ADD to finished goods
                      await purchasingVendorList.addFinishedGoods(
                        vendorUid: widget.vendorUid,
                        suid: widget.suid,
                        entryId: entryId,
                        name: widget.name,
                        description: descriptionCtrl.text.isNotEmpty
                            ? descriptionCtrl.text
                            : widget.name,
                        totalMeter: meterVal,
                        totalPrice: totalCost,
                        perMeter: perMeter,
                        datetime: currentDateTime,
                      );
                    } else if (sendToFinishedGoods && isInFinishedGoods) {
                      // UPDATE finished goods
                      await purchasingVendorList.updateFinishedGoods(
                        vendorUid: widget.vendorUid,
                        entryId: entryId,
                        description: descriptionCtrl.text.isNotEmpty
                            ? descriptionCtrl.text
                            : widget.name,
                        totalMeter: meterVal,
                        totalPrice: totalCost,
                        perMeter: perMeter,
                        datetime: currentDateTime,
                      );
                    } else if (!sendToFinishedGoods && isInFinishedGoods) {
                      // DELETE from finished goods
                      await purchasingVendorList.deleteFinishedGoods(
                        widget.vendorUid,
                        entryId,
                      );
                    }
                    // If !sendToFinishedGoods && !isInFinishedGoods, do nothing
                  }

                  Navigator.pop(dialogContext);
                  if (success) {
                    load();
                    String message = '$conditionLabel entry updated';
                    if (condition == 'shrink') {
                      if (sendToFinishedGoods && !isInFinishedGoods) {
                        message = 'Shrink updated & added to Finished Goods ✓';
                      } else if (!sendToFinishedGoods && isInFinishedGoods) {
                        message =
                            'Shrink updated & removed from Finished Goods';
                      }
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(message),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                child: Text(
                  condition == 'shrink' && sendToFinishedGoods
                      ? 'Finish'
                      : 'Update',
                  style: const TextStyle(color: Colors.white),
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
    // Calculate cost per meter from parent entry
    double parentMeter = (item['meter'] as num?)?.toDouble() ?? 0;
    double parentTotalPrice = (item['totalPrice'] as num?)?.toDouble() ?? 0;
    double parentCostPerMeter = parentMeter > 0
        ? parentTotalPrice / parentMeter
        : 0;
    double newTotalPrice = 0;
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
            // Formula: (selectedMeter * baseCostPerMeter) + (selectedMeter * processPrice)
            newTotalPrice = (selectedMeter * parentCostPerMeter) + kariCost;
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
                  // Cost per meter for reference
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Base Cost/m:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹${parentCostPerMeter.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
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
                          '₹${newTotalPrice.toStringAsFixed(2)}',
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

                    // Store total price for this entry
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
                      totalPrice: newTotalPrice,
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
    // Calculate cost per meter from parent entry
    double parentMeter = (item['meter'] as num?)?.toDouble() ?? 0;
    double parentTotalPrice = (item['totalPrice'] as num?)?.toDouble() ?? 0;
    double parentCostPerMeter = parentMeter > 0
        ? parentTotalPrice / parentMeter
        : 0;
    double newTotalPrice = 0;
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
            // Formula: (selectedMeter * baseCostPerMeter) + (selectedMeter * processPrice)
            newTotalPrice = (selectedMeter * parentCostPerMeter) + printCost;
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
                  // Cost per meter for reference
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Base Cost/m:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹${parentCostPerMeter.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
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
                          '₹${newTotalPrice.toStringAsFixed(2)}',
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

                    // Store total price for this entry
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
                      totalPrice: newTotalPrice,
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

    // Get parent entry's total price directly - this is the ONLY cost we use
    // Shrink does NOT add any cost, it just reduces meters
    double parentMeter = (item['meter'] as num?)?.toDouble() ?? 0;
    double parentTotalPrice = (item['totalPrice'] as num?)?.toDouble() ?? 0;

    // For proportional calculations when partial meters are used
    double parentCostPerMeter = parentMeter > 0
        ? parentTotalPrice / parentMeter
        : 0;

    // IMPORTANT: Use parent's EXACT total price, don't recalculate!
    // If shrinking full entry, use parentTotalPrice
    // If shrinking partial, use proportional cost
    double cumulativeCost = (maxMeter >= parentMeter)
        ? parentTotalPrice
        : parentCostPerMeter * maxMeter;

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
            // IMPORTANT: Use parent's EXACT total price when shrinking full entry
            // Shrink does NOT change total cost - only reduces meters
            if (originalMeter >= parentMeter) {
              cumulativeCost = parentTotalPrice;
            } else {
              cumulativeCost = parentCostPerMeter * originalMeter;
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
                  const SizedBox(height: 12),
                  // Info about packing
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.blue.shade700,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'After saving, use "Packing" option to add packing cost and send to finished goods.',
                            style: TextStyle(fontSize: 12),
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

                    await purchasingVendorList.addDyingEntry(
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
                      totalPrice: cumulativeCost,
                      datetime: currentDateTime,
                      ptrack: childPtrack,
                    );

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

  void _showFinishedGoodsSummary({
    required String description,
    required double totalMeter,
    required double costPerMeter,
    required double packingCost,
    required double totalPrice,
    double cutPieceMeter = 0,
    double cutPiecePrice = 0,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Icon(Icons.inventory_2, color: Colors.green.shade700),
            const SizedBox(width: 8),
            const Text('Finished Goods Added'),
          ],
        ),
        content: Container(
          width: 350,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.shade300),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Description
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.description,
                    color: Colors.grey.shade600,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      description,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              // Finished Goods Meter
              _buildSummaryRow(
                icon: Icons.straighten,
                label: 'Finished Goods',
                value: '${totalMeter.toStringAsFixed(2)} m',
              ),
              const SizedBox(height: 8),
              // Cost per Meter
              _buildSummaryRow(
                icon: Icons.price_change,
                label: 'Cost/Meter',
                value: '₹${costPerMeter.toStringAsFixed(2)}/m',
              ),
              if (packingCost > 0) ...[
                const SizedBox(height: 8),
                // Packing Cost
                _buildSummaryRow(
                  icon: Icons.inventory_2_outlined,
                  label: 'Packing Cost',
                  value: '₹${packingCost.toStringAsFixed(2)}/m',
                ),
              ],
              // Cut Piece section
              if (cutPieceMeter > 0) ...[
                const Divider(height: 24),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade300),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.content_cut,
                                size: 18,
                                color: Colors.orange.shade700,
                              ),
                              const SizedBox(width: 6),
                              const Text('Cut Piece'),
                            ],
                          ),
                          Text(
                            '${cutPieceMeter.toStringAsFixed(2)} m',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Cut Piece Value'),
                          Text(
                            '₹${cutPiecePrice.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const Divider(height: 24),
              // Total Price
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Finished Price',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '₹${totalPrice.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Colors.green.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showPackingDialog(Map<String, dynamic> item) async {
    final packingCostCtrl = TextEditingController();
    final cutPieceMeterCtrl = TextEditingController();

    // Get shrink entry details
    double meter = (item['meter'] as num?)?.toDouble() ?? 0;
    double totalPrice = (item['totalPrice'] as num?)?.toDouble() ?? 0;
    double baseCostPerMeter = meter > 0 ? totalPrice / meter : 0;
    int entryId = item['entryId'] as int? ?? 0;

    // Build description from type chain
    String typeChain = (item['type'] ?? widget.name).toString();
    String defaultDescription = await purchasingVendorList
        .buildDescriptionChain(widget.vendorUid, widget.suid, typeChain);

    if (defaultDescription.isEmpty) {
      defaultDescription = widget.name;
    }

    final descriptionCtrl = TextEditingController(text: defaultDescription);

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          double packingCostPM = double.tryParse(packingCostCtrl.text) ?? 0;
          double cutPieceMeter = double.tryParse(cutPieceMeterCtrl.text) ?? 0;

          // Validate cut piece meter
          if (cutPieceMeter > meter) cutPieceMeter = meter;
          if (cutPieceMeter < 0) cutPieceMeter = 0;

          // Calculate finished goods meter (after cut piece deduction)
          double finishedMeter = meter - cutPieceMeter;

          // Total with packing cost
          double finalCostPerMeter = baseCostPerMeter + packingCostPM;
          double totalPackingCost = packingCostPM * meter;
          double totalPriceWithPacking = totalPrice + totalPackingCost;

          // Split costs between finished goods and cut piece
          double cutPiecePrice = cutPieceMeter * finalCostPerMeter;
          double finishedGoodsPrice = finishedMeter * finalCostPerMeter;

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Row(
              children: [
                Icon(Icons.inventory_2, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                const Text('Add Packing & Finish'),
              ],
            ),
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
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Current shrink details
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Meter:'),
                            Text(
                              '${meter.toStringAsFixed(2)} m',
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
                            const Text('Base Cost:'),
                            Text(
                              '₹${totalPrice.toStringAsFixed(2)}',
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
                            const Text('Cost/Meter:'),
                            Text(
                              '₹${baseCostPerMeter.toStringAsFixed(2)}/m',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Packing cost input
                  TextField(
                    controller: packingCostCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Packing Cost (per meter)',
                      prefixIcon: Icon(Icons.inventory_2_outlined),
                      prefixText: '₹ ',
                      border: OutlineInputBorder(),
                      hintText: 'Optional - leave empty to skip',
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Cut piece (rough piece) input
                  TextField(
                    controller: cutPieceMeterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Cut Piece / Rough Piece (meter)',
                      prefixIcon: const Icon(Icons.content_cut),
                      suffixText: 'm',
                      border: const OutlineInputBorder(),
                      hintText: 'Optional - deducted from finished goods',
                      helperText: 'Max: ${meter.toStringAsFixed(2)} m',
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Final cost summary
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Column(
                      children: [
                        if (packingCostPM > 0) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Packing Cost:'),
                              Text(
                                '₹${totalPackingCost.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const Divider(),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Final Cost/Meter:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '₹${finalCostPerMeter.toStringAsFixed(2)}/m',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.green.shade700,
                              ),
                            ),
                          ],
                        ),
                        if (cutPieceMeter > 0) ...[
                          const Divider(),
                          // Cut piece details
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.content_cut,
                                          size: 16,
                                          color: Colors.orange.shade700,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('Cut Piece:'),
                                      ],
                                    ),
                                    Text(
                                      '${cutPieceMeter.toStringAsFixed(2)} m',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Cut Piece Value:'),
                                    Text(
                                      '₹${cutPiecePrice.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Finished Goods:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.green.shade800,
                              ),
                            ),
                            Text(
                              '${finishedMeter.toStringAsFixed(2)} m',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Finished Goods Price:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              '₹${finishedGoodsPrice.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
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
              // Pack Only button - skip cut piece, add later
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange.shade700,
                  side: BorderSide(color: Colors.orange.shade700),
                ),
                onPressed: () async {
                  String currentDateTime = DateFormat(
                    'yyyy-MM-dd hh:mm a',
                  ).format(DateTime.now());

                  // Save to packed items table (packing done, cut piece pending)
                  var result = await purchasingVendorList.addPackedItem(
                    vendorUid: widget.vendorUid,
                    suid: widget.suid,
                    shrinkEntryId: entryId,
                    name: widget.name,
                    description: descriptionCtrl.text,
                    totalMeter: meter,
                    totalPrice: totalPriceWithPacking,
                    perMeter: finalCostPerMeter,
                    packingCost: packingCostPM,
                    datetime: currentDateTime,
                  );

                  int packedId = result['id'] as int? ?? 0;

                  // Add packing cost as expense if > 0
                  if (packingCostPM > 0 && totalPackingCost > 0) {
                    CashDB cashDB = CashDB.getInstance;
                    await cashDB.addCashTransaction(
                      type: 'expense',
                      source: 'packing',
                      referenceId:
                          'PACKING-${widget.vendorUid}-${widget.suid}-PACKED-$packedId',
                      customerName: widget.name,
                      amount: totalPackingCost,
                      description:
                          'Packing: ${descriptionCtrl.text} ${meter.toStringAsFixed(2)}m @ ₹${packingCostPM.toStringAsFixed(2)}/m',
                      category: 'Packing',
                    );
                  }

                  Navigator.pop(dialogContext);
                  load();

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '✓ Packed! Add cut piece later from Packed Items.',
                      ),
                      backgroundColor: Colors.orange.shade700,
                    ),
                  );
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 18),
                    SizedBox(width: 6),
                    Text('Pack Only'),
                  ],
                ),
              ),
              // Finish button - with cut piece now
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: finishedMeter <= 0
                    ? null
                    : () async {
                        String currentDateTime = DateFormat(
                          'yyyy-MM-dd hh:mm a',
                        ).format(DateTime.now());

                        // Add finished goods (with cut piece deducted)
                        var result = await purchasingVendorList
                            .addFinishedGoods(
                              vendorUid: widget.vendorUid,
                              suid: widget.suid,
                              entryId: entryId,
                              name: widget.name,
                              description: descriptionCtrl.text,
                              totalMeter: finishedMeter,
                              totalPrice: finishedGoodsPrice,
                              perMeter: finalCostPerMeter,
                              packingCost: packingCostPM,
                              datetime: currentDateTime,
                            );

                        int finishedGoodsId = result['id'] as int? ?? 0;

                        // Add packing cost as expense if > 0
                        if (packingCostPM > 0 && totalPackingCost > 0) {
                          CashDB cashDB = CashDB.getInstance;
                          await cashDB.addCashTransaction(
                            type: 'expense',
                            source: 'packing',
                            referenceId:
                                'PACKING-${widget.vendorUid}-${widget.suid}-$finishedGoodsId',
                            customerName: widget.name,
                            amount: totalPackingCost,
                            description:
                                'Packing: ${descriptionCtrl.text} ${meter.toStringAsFixed(2)}m @ ₹${packingCostPM.toStringAsFixed(2)}/m',
                            category: 'Packing',
                          );
                        }

                        // Add cut piece if > 0
                        if (cutPieceMeter > 0) {
                          await purchasingVendorList.addCutPiece(
                            vendorUid: widget.vendorUid,
                            suid: widget.suid,
                            finishedGoodsId: finishedGoodsId,
                            name: widget.name,
                            description: '${descriptionCtrl.text} (Cut Piece)',
                            meter: cutPieceMeter,
                            totalPrice: cutPiecePrice,
                            perMeter: finalCostPerMeter,
                            datetime: currentDateTime,
                          );
                        }

                        Navigator.pop(dialogContext);
                        load();

                        // Show finished goods summary
                        _showFinishedGoodsSummary(
                          description: descriptionCtrl.text,
                          totalMeter: finishedMeter,
                          costPerMeter: finalCostPerMeter,
                          packingCost: packingCostPM,
                          totalPrice: finishedGoodsPrice,
                          cutPieceMeter: cutPieceMeter,
                          cutPiecePrice: cutPiecePrice,
                        );
                      },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check, size: 18, color: Colors.white),
                    SizedBox(width: 6),
                    Text('Finish', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Dialog to finish a packed item (add cut piece and send to finished goods)
  void _showFinishPackedDialog(Map<String, dynamic> shrinkItem) async {
    // Find the packed item for this shrink entry
    int shrinkEntryId = 0;
    var rawId = shrinkItem['entryId'];
    if (rawId is int) {
      shrinkEntryId = rawId;
    } else if (rawId != null) {
      shrinkEntryId = int.tryParse(rawId.toString()) ?? 0;
    }

    Map<String, dynamic>? packedItem;
    for (var p in packedItems) {
      int pShrinkId = 0;
      var pRawId = p['shrinkEntryId'];
      if (pRawId is int) {
        pShrinkId = pRawId;
      } else if (pRawId != null) {
        pShrinkId = int.tryParse(pRawId.toString()) ?? 0;
      }
      if (pShrinkId == shrinkEntryId) {
        packedItem = p;
        break;
      }
    }

    if (packedItem == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Packed item not found'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final cutPieceMeterCtrl = TextEditingController();

    // Get packed item details
    double meter = (packedItem['totalMeter'] as num?)?.toDouble() ?? 0;
    double totalPrice = (packedItem['totalPrice'] as num?)?.toDouble() ?? 0;
    double perMeter = (packedItem['perMeter'] as num?)?.toDouble() ?? 0;
    double packingCost = (packedItem['packingCost'] as num?)?.toDouble() ?? 0;
    String description = packedItem['description']?.toString() ?? widget.name;
    int packedId = packedItem['id'] as int? ?? 0;

    final descriptionCtrl = TextEditingController(text: description);

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          double cutPieceMeter = double.tryParse(cutPieceMeterCtrl.text) ?? 0;

          // Validate cut piece meter
          if (cutPieceMeter > meter) cutPieceMeter = meter;
          if (cutPieceMeter < 0) cutPieceMeter = 0;

          // Calculate finished goods meter (after cut piece deduction)
          double finishedMeter = meter - cutPieceMeter;

          // Split costs between finished goods and cut piece
          double cutPiecePrice = cutPieceMeter * perMeter;
          double finishedGoodsPrice = finishedMeter * perMeter;

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade700),
                const SizedBox(width: 8),
                const Text('Finish Packed Item'),
              ],
            ),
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
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Packed item details
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade300),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Packed Meter:'),
                            Text(
                              '${meter.toStringAsFixed(2)} m',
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
                            const Text('Cost/Meter:'),
                            Text(
                              '₹${perMeter.toStringAsFixed(2)}/m',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        if (packingCost > 0) ...[
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Packing Cost:'),
                              Text(
                                '₹${packingCost.toStringAsFixed(2)}/m',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Price:'),
                            Text(
                              '₹${totalPrice.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Cut piece input
                  TextField(
                    controller: cutPieceMeterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Cut Piece / Rough Piece (meter)',
                      prefixIcon: const Icon(Icons.content_cut),
                      suffixText: 'm',
                      border: const OutlineInputBorder(),
                      hintText: 'Optional - deducted from finished goods',
                      helperText: 'Max: ${meter.toStringAsFixed(2)} m',
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Final summary
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Column(
                      children: [
                        if (cutPieceMeter > 0) ...[
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.content_cut,
                                          size: 16,
                                          color: Colors.orange.shade700,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('Cut Piece:'),
                                      ],
                                    ),
                                    Text(
                                      '${cutPieceMeter.toStringAsFixed(2)} m',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Cut Piece Value:'),
                                    Text(
                                      '₹${cutPiecePrice.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Divider(),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Finished Goods:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.green.shade800,
                              ),
                            ),
                            Text(
                              '${finishedMeter.toStringAsFixed(2)} m',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Finished Price:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              '₹${finishedGoodsPrice.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: finishedMeter <= 0
                    ? null
                    : () async {
                        String currentDateTime = DateFormat(
                          'yyyy-MM-dd hh:mm a',
                        ).format(DateTime.now());

                        // Add finished goods (with cut piece deducted)
                        var result = await purchasingVendorList
                            .addFinishedGoods(
                              vendorUid: widget.vendorUid,
                              suid: widget.suid,
                              entryId: shrinkEntryId,
                              name: widget.name,
                              description: descriptionCtrl.text,
                              totalMeter: finishedMeter,
                              totalPrice: finishedGoodsPrice,
                              perMeter: perMeter,
                              packingCost: packingCost,
                              datetime: currentDateTime,
                            );

                        int finishedGoodsId = result['id'] as int? ?? 0;

                        // Add cut piece if > 0
                        if (cutPieceMeter > 0) {
                          await purchasingVendorList.addCutPiece(
                            vendorUid: widget.vendorUid,
                            suid: widget.suid,
                            finishedGoodsId: finishedGoodsId,
                            name: widget.name,
                            description: '${descriptionCtrl.text} (Cut Piece)',
                            meter: cutPieceMeter,
                            totalPrice: cutPiecePrice,
                            perMeter: perMeter,
                            datetime: currentDateTime,
                          );
                        }

                        // Delete the packed item (it's now finished goods)
                        await purchasingVendorList.deletePackedItem(
                          widget.vendorUid,
                          packedId,
                        );

                        Navigator.pop(dialogContext);
                        load();

                        // Show finished goods summary
                        _showFinishedGoodsSummary(
                          description: descriptionCtrl.text,
                          totalMeter: finishedMeter,
                          costPerMeter: perMeter,
                          packingCost: packingCost,
                          totalPrice: finishedGoodsPrice,
                          cutPieceMeter: cutPieceMeter,
                          cutPiecePrice: cutPiecePrice,
                        );
                      },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check, size: 18, color: Colors.white),
                    SizedBox(width: 6),
                    Text('Finish', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSummaryRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(label),
          ],
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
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

                      // Check if this shrink entry is packed (but not finished)
                      int entryIdInt = 0;
                      var rawIdCheck = item['entryId'];
                      if (rawIdCheck is int) {
                        entryIdInt = rawIdCheck;
                      } else if (rawIdCheck != null) {
                        entryIdInt = int.tryParse(rawIdCheck.toString()) ?? 0;
                      }
                      bool isPacked =
                          condition == 'shrink' &&
                          shrinkInPackedIds.contains(entryIdInt);
                      bool isInFinishedGoods =
                          condition == 'shrink' &&
                          shrinkInFinishedGoodsIds.contains(entryIdInt);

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
                                            'Total Cost: ₹${(item['totalPrice'] as double).toStringAsFixed(2)}',
                                          )
                                        : Text(
                                            '$costLabel: ₹${(item['dyingCost'] as double).toStringAsFixed(2)}',
                                          ),
                                    condition == 'shrink'
                                        ? Builder(
                                            builder: (context) {
                                              double meter =
                                                  (item['meter'] as num?)
                                                      ?.toDouble() ??
                                                  0;
                                              double total =
                                                  (item['totalPrice'] as num?)
                                                      ?.toDouble() ??
                                                  0;
                                              double perMeter = meter > 0
                                                  ? total / meter
                                                  : 0;
                                              return Container(
                                                margin: const EdgeInsets.only(
                                                  top: 4,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.green.shade100,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  'Cost/Meter: ₹${perMeter.toStringAsFixed(2)}/m',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        Colors.green.shade800,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              );
                                            },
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
                                        // Show status badges for shrink entries
                                        if (isFinalEntry && isInFinishedGoods)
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
                                              '✓ FINISHED',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.green,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        if (isFinalEntry && isPacked)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.orange.shade100,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              '📦 PACKED',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.orange,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        if (isFinalEntry &&
                                            !isInFinishedGoods &&
                                            !isPacked)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.blue.shade100,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'READY',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.blue,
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
                                  // Edit button - hide for shrink entries that are in finished goods or packed
                                  Builder(
                                    builder: (context) {
                                      double meter =
                                          (item['meter'] as num?)?.toDouble() ??
                                          0;
                                      int entryIdVal = 0;
                                      var rawId = item['entryId'];
                                      if (rawId is int) {
                                        entryIdVal = rawId;
                                      } else if (rawId != null) {
                                        entryIdVal =
                                            int.tryParse(rawId.toString()) ?? 0;
                                      }
                                      bool hideEdit =
                                          condition == 'shrink' &&
                                          (shrinkInFinishedGoodsIds.contains(
                                                entryIdVal,
                                              ) ||
                                              shrinkInPackedIds.contains(
                                                entryIdVal,
                                              ));
                                      if (meter > 0 && !hideEdit) {
                                        return IconButton(
                                          icon: Icon(
                                            Icons.edit,
                                            color: Colors.blue.shade400,
                                            size: 24,
                                          ),
                                          onPressed: () {
                                            _showEditDialog(item);
                                          },
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                  // Packing button for shrink entries not yet in finished goods
                                  Builder(
                                    builder: (context) {
                                      int entryIdVal = 0;
                                      var rawId = item['entryId'];
                                      if (rawId is int) {
                                        entryIdVal = rawId;
                                      } else if (rawId != null) {
                                        entryIdVal =
                                            int.tryParse(rawId.toString()) ?? 0;
                                      }
                                      // Show packing button only for shrink entries not in finished goods or packed items
                                      bool showPacking =
                                          condition == 'shrink' &&
                                          !shrinkInFinishedGoodsIds.contains(
                                            entryIdVal,
                                          ) &&
                                          !shrinkInPackedIds.contains(
                                            entryIdVal,
                                          );
                                      // Show finish button for packed items
                                      bool showFinish =
                                          condition == 'shrink' &&
                                          shrinkInPackedIds.contains(
                                            entryIdVal,
                                          );
                                      if (showPacking) {
                                        return IconButton(
                                          icon: Icon(
                                            Icons.inventory_2,
                                            color: Colors.orange.shade700,
                                            size: 24,
                                          ),
                                          tooltip: 'Add Packing & Finish',
                                          onPressed: () {
                                            _showPackingDialog(item);
                                          },
                                        );
                                      }
                                      if (showFinish) {
                                        return IconButton(
                                          icon: Icon(
                                            Icons.check_circle,
                                            color: Colors.green.shade700,
                                            size: 24,
                                          ),
                                          tooltip: 'Add Cut Piece & Finish',
                                          onPressed: () {
                                            _showFinishPackedDialog(item);
                                          },
                                        );
                                      }
                                      return const SizedBox.shrink();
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
        onPressed: _showGreyProcessDialog,
        backgroundColor: Colors.indigo,
        icon: const Icon(Icons.add),
        label: const Text('Add Entry'),
      ),
    );
  }

  void _showGreyProcessDialog() {
    if (_remainingMeter <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No remaining meters available'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('Select Process'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.orange,
                child: Icon(Icons.color_lens, color: Colors.white),
              ),
              title: const Text('Dying'),
              subtitle: const Text('Add dying process'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.pop(dialogContext);
                _showAddDyingEntryDialog();
              },
            ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.purple,
                child: Icon(Icons.grid_on, color: Colors.white),
              ),
              title: const Text('Kari'),
              subtitle: const Text('Add kari process'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.pop(dialogContext);
                _showAddKariEntryDialog();
              },
            ),
            const Divider(),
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
                _showAddPrintEntryDialog();
              },
            ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.red,
                child: Icon(Icons.compress, color: Colors.white),
              ),
              title: const Text('Shrink'),
              subtitle: const Text('Shrink grey cloth directly'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.pop(dialogContext);
                _showGreyShrinkDialog();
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

  void _showGreyShrinkDialog() async {
    double maxMeter = _remainingMeter;
    final originalMeterCtrl = TextEditingController(text: maxMeter.toString());
    final afterShrinkCtrl = TextEditingController();
    double originalMeter = maxMeter;
    double shrinkMeter = 0;
    double shrinkPercentage = 0;

    // Calculate cost per meter from GREY stock (not from process entry)
    double greyPricePerMeter = widget.maxMeter > 0
        ? widget.greyTotalPrice / widget.maxMeter
        : 0;
    // Total grey cost for remaining meters
    double greyTotalForRemaining = greyPricePerMeter * maxMeter;
    double cumulativeCost = greyTotalForRemaining;

    final descriptionCtrl = TextEditingController(text: widget.name);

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
            // Cost stays SAME - shrink doesn't add cost!
            // Only recalculate if using partial meters
            if (originalMeter >= maxMeter) {
              cumulativeCost = greyTotalForRemaining;
            } else {
              cumulativeCost = greyPricePerMeter * originalMeter;
            }
            setDialogState(() {});
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Shrink Grey Cloth'),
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
                  // Cost summary (grey cost only - no process costs)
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
                                  'Grey Cost:',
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
                  const SizedBox(height: 12),
                  // Info about packing
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.blue.shade700,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'After saving, use "Packing" option to add packing cost and send to finished goods.',
                            style: TextStyle(fontSize: 12),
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  if (afterShrinkCtrl.text.isNotEmpty) {
                    double afterShrink =
                        double.tryParse(afterShrinkCtrl.text) ?? 0;
                    String currentDateTime = DateFormat(
                      'yyyy-MM-dd hh:mm a',
                    ).format(DateTime.now());

                    // Generate ptrack for shrink entry (child of grey)
                    String childPtrack = await purchasingVendorList
                        .getNextPtrack(
                          widget.vendorUid,
                          widget.suid,
                          widget.suid, // Parent is grey stock
                        );

                    await purchasingVendorList.addDyingEntry(
                      uid: widget.vendorUid,
                      suid: widget.suid,
                      type: widget.name,
                      condition: 'shrink',
                      dyingVendorName: 'Shrink',
                      dyingVendorUid: '',
                      meter: afterShrink,
                      dyingPricePerMeter: shrinkPercentage,
                      greyCost: originalMeter,
                      dyingCost: cumulativeCost,
                      totalPrice: cumulativeCost,
                      datetime: currentDateTime,
                      ptrack: childPtrack,
                    );

                    Navigator.pop(dialogContext);
                    load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Grey shrink recorded: ${shrinkMeter.toStringAsFixed(2)}m (${shrinkPercentage.toStringAsFixed(1)}%)',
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

  void _showAddKariEntryDialog() {
    if (_remainingMeter <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No remaining meters available'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final meterCtrl = TextEditingController(text: _remainingMeter.toString());
    final perMeterPriceCtrl = TextEditingController();
    double selectedMeter = _remainingMeter;
    double perMeterPrice = 0;
    double kariCost = 0;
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
            kariCost = perMeterPrice * selectedMeter;
            greyClothCost = greyPricePerMeter * selectedMeter;
            totalPrice = greyClothCost + kariCost;
            setDialogState(() {});
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Add Kari Entry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Vendor selection
                  InkWell(
                    onTap: () async {
                      final result = await _selectVendor(dialogContext, 'Kari');
                      if (result != null) {
                        setDialogState(() {
                          selectedVendorName = result['name'];
                          selectedVendorUid = result['uid'];
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person, color: Colors.grey),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedVendorName ?? 'Select Kari Vendor',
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
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: InputDecoration(
                      labelText:
                          'Meter (max: ${_remainingMeter.toStringAsFixed(2)})',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: perMeterPriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: const InputDecoration(
                      labelText: 'Kari Price per Meter',
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Grey Cost:'),
                            Text('₹${greyClothCost.toStringAsFixed(2)}'),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Kari Cost:'),
                            Text('₹${kariCost.toStringAsFixed(2)}'),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '₹${totalPrice.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                onPressed: () async {
                  if (selectedVendorName != null &&
                      perMeterPriceCtrl.text.isNotEmpty) {
                    String childPtrack = await purchasingVendorList
                        .getNextPtrack(
                          widget.vendorUid,
                          widget.suid,
                          widget.suid,
                        );

                    await purchasingVendorList.addDyingEntry(
                      uid: widget.vendorUid,
                      suid: widget.suid,
                      type: widget.name,
                      condition: 'kari',
                      dyingVendorName: selectedVendorName!,
                      dyingVendorUid: selectedVendorUid ?? '',
                      meter: selectedMeter,
                      dyingPricePerMeter: perMeterPrice,
                      greyCost: greyClothCost,
                      dyingCost: kariCost,
                      totalPrice: totalPrice,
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

  void _showAddPrintEntryDialog() {
    if (_remainingMeter <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No remaining meters available'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final meterCtrl = TextEditingController(text: _remainingMeter.toString());
    final perMeterPriceCtrl = TextEditingController();
    double selectedMeter = _remainingMeter;
    double perMeterPrice = 0;
    double printCost = 0;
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
            printCost = perMeterPrice * selectedMeter;
            greyClothCost = greyPricePerMeter * selectedMeter;
            totalPrice = greyClothCost + printCost;
            setDialogState(() {});
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: const Text('Add Print Entry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Vendor selection
                  InkWell(
                    onTap: () async {
                      final result = await _selectVendor(
                        dialogContext,
                        'Print',
                      );
                      if (result != null) {
                        setDialogState(() {
                          selectedVendorName = result['name'];
                          selectedVendorUid = result['uid'];
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person, color: Colors.grey),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedVendorName ?? 'Select Print Vendor',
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
                  TextField(
                    controller: meterCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: InputDecoration(
                      labelText:
                          'Meter (max: ${_remainingMeter.toStringAsFixed(2)})',
                      prefixIcon: const Icon(Icons.straighten),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: perMeterPriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => calculatePrices(),
                    decoration: const InputDecoration(
                      labelText: 'Print Price per Meter',
                      prefixIcon: Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Grey Cost:'),
                            Text('₹${greyClothCost.toStringAsFixed(2)}'),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Print Cost:'),
                            Text('₹${printCost.toStringAsFixed(2)}'),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '₹${totalPrice.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                onPressed: () async {
                  if (selectedVendorName != null &&
                      perMeterPriceCtrl.text.isNotEmpty) {
                    String childPtrack = await purchasingVendorList
                        .getNextPtrack(
                          widget.vendorUid,
                          widget.suid,
                          widget.suid,
                        );

                    await purchasingVendorList.addDyingEntry(
                      uid: widget.vendorUid,
                      suid: widget.suid,
                      type: widget.name,
                      condition: 'print',
                      dyingVendorName: selectedVendorName!,
                      dyingVendorUid: selectedVendorUid ?? '',
                      meter: selectedMeter,
                      dyingPricePerMeter: perMeterPrice,
                      greyCost: greyClothCost,
                      dyingCost: printCost,
                      totalPrice: totalPrice,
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

  Future<Map<String, String>?> _selectVendor(
    BuildContext parentContext,
    String processType,
  ) async {
    return await showDialog<Map<String, String>>(
      context: parentContext,
      builder: (vendorDialogContext) {
        List<Map<String, dynamic>> filteredVendors = List.from(vendorList);
        TextEditingController searchCtrl = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setVendorDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              title: Text('Select $processType Vendor'),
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
                                      'uid': vendor['uid']?.toString() ?? '',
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
                    // Create dying entry with total price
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
