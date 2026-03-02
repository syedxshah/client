import 'package:client/backend/bcloth.dart' as clothdb;
import 'package:client/backend/backvender.dart' as venderdb;
import 'package:flutter/material.dart';

class Purchasing extends StatefulWidget {
  Purchasing({super.key});

  @override
  State<Purchasing> createState() => _PurchasingState();
}

class _PurchasingState extends State<Purchasing> {
  // ─── CLOTH DB ───
  clothdb.Cloth clothDB = clothdb.Cloth.getInstance;
  List<String> _clothTypes = [];

  // ─── VENDOR DB ───
  venderdb.Vender venderDB = venderdb.Vender.getInstance;
  List<Map<String, dynamic>> _vendors = [];
  String? _selectedVendor;

  // ─── PURCHASE DATA ───
  String? _selectedClothType;
  final _thanCountCtrl = TextEditingController();
  final _metersPerThanCtrl = TextEditingController();
  final _ratePerMeterCtrl = TextEditingController();

  // ─── ADDITIONAL COSTS ───
  final _transportCostCtrl = TextEditingController();
  final _laborCostCtrl = TextEditingController();
  final _otherExpensesCtrl = TextEditingController();
  final _packingCostCtrl = TextEditingController();

  // ─── PROCESS COSTS ───
  final _dyingCostCtrl = TextEditingController();
  bool _dyingEnabled = false;

  final _shrinkingCostCtrl = TextEditingController();
  bool _shrinkingEnabled = false;

  final _printCostCtrl = TextEditingController();
  bool _printEnabled = false;

  final _kariCostCtrl = TextEditingController();
  bool _kariEnabled = false;

  // ─── SELLING PRICE (for profit calc) ───
  final _sellingRateCtrl = TextEditingController();

  // ─── PURCHASE LIST ───
  List<Map<String, dynamic>> _purchaseItems = [];

  // ─── CALCULATIONS ───
  double get _totalMeters {
    double thans = double.tryParse(_thanCountCtrl.text) ?? 0;
    double metersPerThan = double.tryParse(_metersPerThanCtrl.text) ?? 0;
    return thans * metersPerThan;
  }

  double get _clothCost {
    double rate = double.tryParse(_ratePerMeterCtrl.text) ?? 0;
    return _totalMeters * rate;
  }

  double get _additionalCosts {
    double transport = double.tryParse(_transportCostCtrl.text) ?? 0;
    double labor = double.tryParse(_laborCostCtrl.text) ?? 0;
    double other = double.tryParse(_otherExpensesCtrl.text) ?? 0;
    double packing = double.tryParse(_packingCostCtrl.text) ?? 0;
    return transport + labor + other + packing;
  }

  double get _processCosts {
    double dying = _dyingEnabled
        ? (double.tryParse(_dyingCostCtrl.text) ?? 0)
        : 0;
    double shrinking = _shrinkingEnabled
        ? (double.tryParse(_shrinkingCostCtrl.text) ?? 0)
        : 0;
    double print = _printEnabled
        ? (double.tryParse(_printCostCtrl.text) ?? 0)
        : 0;
    double kari = _kariEnabled ? (double.tryParse(_kariCostCtrl.text) ?? 0) : 0;
    return dying + shrinking + print + kari;
  }

  double get _totalPurchaseCost =>
      _clothCost + _additionalCosts + _processCosts;

  double get _costPerMeter {
    if (_totalMeters <= 0) return 0;
    return _totalPurchaseCost / _totalMeters;
  }

  double get _sellingRate => double.tryParse(_sellingRateCtrl.text) ?? 0;

  double get _profitPerMeter => _sellingRate - _costPerMeter;

  double get _totalProfit => _profitPerMeter * _totalMeters;

  double get _profitMarginPercent {
    if (_costPerMeter <= 0) return 0;
    return (_profitPerMeter / _costPerMeter) * 100;
  }

  // ─── CART TOTALS ───
  double get _cartTotalMeters => _purchaseItems.fold(
    0.0,
    (sum, item) => sum + (item['totalMeters'] as double),
  );

  double get _cartTotalCost => _purchaseItems.fold(
    0.0,
    (sum, item) => sum + (item['totalCost'] as double),
  );

  @override
  void initState() {
    super.initState();
    _loadClothTypes();
    _loadVendors();
  }

  void _loadVendors() async {
    List<Map<String, dynamic>> res = await venderDB.Showvender();
    setState(() {
      _vendors = res;
      if (_selectedVendor != null &&
          !_vendors.any((v) => v['name'] == _selectedVendor)) {
        _selectedVendor = null;
      }
    });
  }

  void _loadClothTypes() async {
    List<Map<String, dynamic>> res = await clothDB.Showcloth();
    setState(() {
      _clothTypes = res
          .where((c) => c['status'] == 'active')
          .map((c) => c['name'] as String)
          .toList();
      if (_selectedClothType != null &&
          !_clothTypes.contains(_selectedClothType)) {
        _selectedClothType = null;
      }
    });
  }

  void _recalculate() => setState(() {});

  void _addToCart() {
    if (_selectedClothType == null) {
      _showSnack('Please select cloth type', Colors.orange);
      return;
    }
    if (_thanCountCtrl.text.isEmpty || _ratePerMeterCtrl.text.isEmpty) {
      _showSnack('Please fill quantity and rate', Colors.orange);
      return;
    }

    setState(() {
      _purchaseItems.add({
        'clothType': _selectedClothType,
        'thans': double.tryParse(_thanCountCtrl.text) ?? 0,
        'metersPerThan': double.tryParse(_metersPerThanCtrl.text) ?? 0,
        'totalMeters': _totalMeters,
        'ratePerMeter': double.tryParse(_ratePerMeterCtrl.text) ?? 0,
        'clothCost': _clothCost,
        'additionalCosts': _additionalCosts,
        'totalCost': _totalPurchaseCost,
        'costPerMeter': _costPerMeter,
      });

      // Clear inputs for next item
      _selectedClothType = null;
      _thanCountCtrl.clear();
      _metersPerThanCtrl.clear();
      _ratePerMeterCtrl.clear();
      _transportCostCtrl.clear();
      _laborCostCtrl.clear();
      _otherExpensesCtrl.clear();
      _sellingRateCtrl.clear();
    });

    _showSnack('Item added to purchase list', Colors.green);
  }

  void _removeFromCart(int index) {
    setState(() {
      _purchaseItems.removeAt(index);
    });
    _showSnack('Item removed', Colors.grey);
  }

  void _clearAll() {
    setState(() {
      _selectedClothType = null;
      _selectedVendor = null;
      _thanCountCtrl.clear();
      _metersPerThanCtrl.clear();
      _ratePerMeterCtrl.clear();
      _transportCostCtrl.clear();
      _laborCostCtrl.clear();
      _otherExpensesCtrl.clear();
      _packingCostCtrl.clear();
      _dyingCostCtrl.clear();
      _dyingEnabled = false;
      _shrinkingCostCtrl.clear();
      _shrinkingEnabled = false;
      _printCostCtrl.clear();
      _printEnabled = false;
      _kariCostCtrl.clear();
      _kariEnabled = false;
      _sellingRateCtrl.clear();
      _purchaseItems.clear();
    });
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _thanCountCtrl.dispose();
    _metersPerThanCtrl.dispose();
    _ratePerMeterCtrl.dispose();
    _transportCostCtrl.dispose();
    _laborCostCtrl.dispose();
    _otherExpensesCtrl.dispose();
    _packingCostCtrl.dispose();
    _dyingCostCtrl.dispose();
    _shrinkingCostCtrl.dispose();
    _printCostCtrl.dispose();
    _kariCostCtrl.dispose();
    _sellingRateCtrl.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════
  // UI COMPONENTS
  // ═══════════════════════════════════════════════════════

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? suffix,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _recalculate(),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, size: 20, color: Colors.grey[600]),
          suffixText: suffix,
          suffixStyle: TextStyle(
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Colors.indigo, width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultRow(
    String label,
    String value, {
    Color? color,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
              fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 16 : 14,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  // ─── SEARCHABLE DROPDOWN ───
  void _showSearchableDropdown({
    required String title,
    required List<String> items,
    required String? currentValue,
    required Function(String) onSelect,
    required Color accentColor,
  }) {
    String searchQuery = '';
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            List<String> filteredItems = items
                .where(
                  (item) =>
                      item.toLowerCase().contains(searchQuery.toLowerCase()),
                )
                .toList();

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Icon(Icons.search_rounded, color: accentColor),
                  const SizedBox(width: 10),
                  Text(title),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                height: 350,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Search...',
                        prefixIcon: Icon(Icons.search, color: Colors.grey[500]),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: accentColor, width: 2),
                        ),
                        filled: true,
                        fillColor: Colors.grey[50],
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (val) {
                        setDialogState(() => searchQuery = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredItems.isEmpty
                          ? Center(
                              child: Text(
                                'No results found',
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            )
                          : ListView.builder(
                              itemCount: filteredItems.length,
                              itemBuilder: (context, index) {
                                final item = filteredItems[index];
                                final isSelected = item == currentValue;
                                return ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  tileColor: isSelected
                                      ? accentColor.withOpacity(0.1)
                                      : null,
                                  leading: isSelected
                                      ? Icon(
                                          Icons.check_circle,
                                          color: accentColor,
                                        )
                                      : Icon(
                                          Icons.circle_outlined,
                                          color: Colors.grey[400],
                                        ),
                                  title: Text(
                                    item,
                                    style: TextStyle(
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: isSelected
                                          ? accentColor
                                          : Colors.black87,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    onSelect(item);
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
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSearchableField({
    required String label,
    required String? value,
    required String hint,
    required IconData icon,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, size: 20, color: Colors.grey[600]),
          suffixIcon: Icon(Icons.arrow_drop_down, color: Colors.grey[600]),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: accentColor, width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        child: Text(
          value ?? hint,
          style: TextStyle(
            color: value != null ? Colors.black87 : Colors.grey[500],
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Purchase Entry'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.indigo[700],
        foregroundColor: Colors.white,
        actions: [
          if (_purchaseItems.isNotEmpty)
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.receipt_long_rounded),
                  tooltip: 'Purchase List',
                  onPressed: () => _showPurchaseListDialog(),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${_purchaseItems.length}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Clear All',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: const Text('Clear All?'),
                  content: const Text(
                    'This will clear all entered data and purchase list.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _clearAll();
                        _showSnack('All data cleared', Colors.grey);
                      },
                      child: const Text(
                        'Clear',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 8, bottom: 100),
        child: Column(
          children: [
            // ═════════════════════════════════════════════
            // VENDOR INFO
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Vendor Information',
              icon: Icons.store_rounded,
              color: Colors.teal,
              children: [
                _buildSearchableField(
                  label: 'Vendor / Supplier Name',
                  value: _selectedVendor,
                  hint: 'Select vendor',
                  icon: Icons.person_rounded,
                  accentColor: Colors.teal,
                  onTap: () => _showSearchableDropdown(
                    title: 'Select Vendor',
                    items: _vendors.map((v) => v['name'] as String).toList(),
                    currentValue: _selectedVendor,
                    accentColor: Colors.teal,
                    onSelect: (val) => setState(() => _selectedVendor = val),
                  ),
                ),
              ],
            ),

            // ═════════════════════════════════════════════
            // CLOTH DETAILS
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Cloth Details',
              icon: Icons.inventory_2_rounded,
              color: Colors.indigo,
              children: [
                // Cloth Type Dropdown with Search
                _buildSearchableField(
                  label: 'Cloth Type',
                  value: _selectedClothType,
                  hint: 'Select cloth type',
                  icon: Icons.category_rounded,
                  accentColor: Colors.indigo,
                  onTap: () => _showSearchableDropdown(
                    title: 'Select Cloth Type',
                    items: _clothTypes,
                    currentValue: _selectedClothType,
                    accentColor: Colors.indigo,
                    onSelect: (val) => setState(() => _selectedClothType = val),
                  ),
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        controller: _thanCountCtrl,
                        label: 'No. of Thaan',
                        icon: Icons.layers_rounded,
                        hint: 'e.g. 10',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInputField(
                        controller: _metersPerThanCtrl,
                        label: 'Meters/Thaan',
                        icon: Icons.straighten_rounded,
                        suffix: 'm',
                        hint: 'e.g. 100',
                      ),
                    ),
                  ],
                ),

                _buildInputField(
                  controller: _ratePerMeterCtrl,
                  label: 'Rate per Meter',
                  icon: Icons.payments_rounded,
                  suffix: 'PKR',
                  hint: 'Purchase price per meter',
                ),

                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 4),

                _buildResultRow(
                  'Total Meters',
                  '${_totalMeters.toStringAsFixed(2)} m',
                ),
                _buildResultRow(
                  'Cloth Cost',
                  'PKR ${_clothCost.toStringAsFixed(2)}',
                  color: Colors.indigo[700],
                  bold: true,
                ),
              ],
            ),

            // ═════════════════════════════════════════════
            // ADDITIONAL COSTS
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Additional Costs',
              icon: Icons.add_circle_outline_rounded,
              color: Colors.orange,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField(
                        controller: _transportCostCtrl,
                        label: 'Transport',
                        icon: Icons.local_shipping_rounded,
                        suffix: 'PKR',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInputField(
                        controller: _laborCostCtrl,
                        label: 'Labor',
                        icon: Icons.engineering_rounded,
                        suffix: 'PKR',
                      ),
                    ),
                  ],
                ),
                _buildInputField(
                  controller: _otherExpensesCtrl,
                  label: 'Other Expenses',
                  icon: Icons.more_horiz_rounded,
                  suffix: 'PKR',
                ),

                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 4),

                _buildResultRow(
                  'Additional Costs',
                  'PKR ${_additionalCosts.toStringAsFixed(2)}',
                  color: Colors.orange[700],
                ),
              ],
            ),

            // ═════════════════════════════════════════════
            // DYING PROCESS
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Dying Process',
              icon: Icons.opacity_rounded,
              color: Colors.purple,
              children: [
                Row(
                  children: [
                    Checkbox(
                      value: _dyingEnabled,
                      onChanged: (val) =>
                          setState(() => _dyingEnabled = val ?? false),
                      activeColor: Colors.purple,
                    ),
                    Expanded(
                      child: Text(
                        'Include Dying Cost',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_dyingEnabled) ...[
                  const SizedBox(height: 8),
                  _buildInputField(
                    controller: _dyingCostCtrl,
                    label: 'Dying Cost per Meter',
                    icon: Icons.opacity_rounded,
                    suffix: 'PKR/m',
                  ),
                ],
              ],
            ),

            // ═════════════════════════════════════════════
            // SHRINKING PROCESS
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Shrinking',
              icon: Icons.compress_rounded,
              color: Colors.blue,
              children: [
                Row(
                  children: [
                    Checkbox(
                      value: _shrinkingEnabled,
                      onChanged: (val) =>
                          setState(() => _shrinkingEnabled = val ?? false),
                      activeColor: Colors.blue,
                    ),
                    Expanded(
                      child: Text(
                        'Include Shrinking Cost',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_shrinkingEnabled) ...[
                  const SizedBox(height: 8),
                  _buildInputField(
                    controller: _shrinkingCostCtrl,
                    label: 'Shrinking Cost per Meter',
                    icon: Icons.compress_rounded,
                    suffix: 'PKR/m',
                  ),
                ],
              ],
            ),

            // ═════════════════════════════════════════════
            // PRINT & KARI
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Print & Kari',
              icon: Icons.palette_rounded,
              color: Colors.amber,
              children: [
                Column(
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: _printEnabled,
                          onChanged: (val) =>
                              setState(() => _printEnabled = val ?? false),
                          activeColor: Colors.amber,
                        ),
                        Expanded(
                          child: Text(
                            'Include Print Cost',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_printEnabled) ...[
                      const SizedBox(height: 8),
                      _buildInputField(
                        controller: _printCostCtrl,
                        label: 'Print Cost per Meter',
                        icon: Icons.palette_rounded,
                        suffix: 'PKR/m',
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
                const Divider(),
                Column(
                  children: [
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Checkbox(
                          value: _kariEnabled,
                          onChanged: (val) =>
                              setState(() => _kariEnabled = val ?? false),
                          activeColor: Colors.amber,
                        ),
                        Expanded(
                          child: Text(
                            'Include Kari Cost',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_kariEnabled) ...[
                      const SizedBox(height: 8),
                      _buildInputField(
                        controller: _kariCostCtrl,
                        label: 'Kari Cost per Meter',
                        icon: Icons.handyman_rounded,
                        suffix: 'PKR/m',
                      ),
                    ],
                  ],
                ),
              ],
            ),

            // ═════════════════════════════════════════════
            // PACKING COST
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Packing Cost',
              icon: Icons.local_shipping_rounded,
              color: Colors.pink,
              children: [
                _buildInputField(
                  controller: _packingCostCtrl,
                  label: 'Packing Cost per Meter',
                  icon: Icons.local_shipping_rounded,
                  suffix: 'PKR/m',
                ),
              ],
            ),

            // ═════════════════════════════════════════════
            // TOTAL & PROFIT CALCULATOR
            // ═════════════════════════════════════════════
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.indigo[700]!, Colors.indigo[900]!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.indigo.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calculate_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'PURCHASE SUMMARY',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _buildSummaryRow(
                    'Cloth Cost',
                    'PKR ${_clothCost.toStringAsFixed(2)}',
                  ),
                  _buildSummaryRow(
                    'Additional Costs (Transport + Labor)',
                    'PKR ${_additionalCosts.toStringAsFixed(2)}',
                  ),
                  if (_dyingEnabled)
                    _buildSummaryRow(
                      'Dying Cost',
                      'PKR ${(_dyingEnabled ? (double.tryParse(_dyingCostCtrl.text) ?? 0) : 0) * _totalMeters}',
                    ),
                  if (_shrinkingEnabled)
                    _buildSummaryRow(
                      'Shrinking Cost',
                      'PKR ${(_shrinkingEnabled ? (double.tryParse(_shrinkingCostCtrl.text) ?? 0) : 0) * _totalMeters}',
                    ),
                  if (_printEnabled)
                    _buildSummaryRow(
                      'Print Cost',
                      'PKR ${(_printEnabled ? (double.tryParse(_printCostCtrl.text) ?? 0) : 0) * _totalMeters}',
                    ),
                  if (_kariEnabled)
                    _buildSummaryRow(
                      'Kari Cost',
                      'PKR ${(_kariEnabled ? (double.tryParse(_kariCostCtrl.text) ?? 0) : 0) * _totalMeters}',
                    ),

                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    height: 1,
                    color: Colors.white24,
                  ),

                  _buildSummaryRow(
                    'Total Purchase',
                    'PKR ${_totalPurchaseCost.toStringAsFixed(2)}',
                    bold: true,
                  ),

                  const SizedBox(height: 12),

                  // Cost per meter highlight
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'COST PER METER',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1,
                              ),
                            ),
                            Text(
                              '(Including all expenses)',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'PKR ${_costPerMeter.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ═════════════════════════════════════════════
            // PROFIT CALCULATOR
            // ═════════════════════════════════════════════
            _buildCard(
              title: 'Profit Calculator',
              icon: Icons.trending_up_rounded,
              color: Colors.green,
              children: [
                _buildInputField(
                  controller: _sellingRateCtrl,
                  label: 'Expected Selling Rate',
                  icon: Icons.sell_rounded,
                  suffix: 'PKR/m',
                  hint: 'Your selling price per meter',
                ),

                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 4),

                _buildResultRow(
                  'Cost per Meter',
                  'PKR ${_costPerMeter.toStringAsFixed(2)}',
                ),
                _buildResultRow(
                  'Selling Rate',
                  'PKR ${_sellingRate.toStringAsFixed(2)}',
                ),
                _buildResultRow(
                  'Profit per Meter',
                  'PKR ${_profitPerMeter.toStringAsFixed(2)}',
                  color: _profitPerMeter >= 0
                      ? Colors.green[700]
                      : Colors.red[700],
                  bold: true,
                ),
                _buildResultRow(
                  'Total Profit',
                  'PKR ${_totalProfit.toStringAsFixed(2)}',
                  color: _totalProfit >= 0
                      ? Colors.green[700]
                      : Colors.red[700],
                  bold: true,
                ),
                _buildResultRow(
                  'Profit Margin',
                  '${_profitMarginPercent.toStringAsFixed(1)}%',
                  color: _profitMarginPercent >= 0
                      ? Colors.green[700]
                      : Colors.red[700],
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ADD TO LIST BUTTON
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo[700],
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  icon: const Icon(
                    Icons.add_shopping_cart_rounded,
                    color: Colors.white,
                  ),
                  label: const Text(
                    'Add to Purchase List',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: _addToCart,
                ),
              ),
            ),

            // PURCHASE LIST SUMMARY (if items exist)
            if (_purchaseItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green[200]!),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: Colors.green[700],
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_purchaseItems.length} item(s) in purchase list',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[800],
                            ),
                          ),
                          Text(
                            'Total: ${_cartTotalMeters.toStringAsFixed(0)}m • PKR ${_cartTotalCost.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _showPurchaseListDialog,
                      child: Text(
                        'View',
                        style: TextStyle(
                          color: Colors.green[700],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white70,
              fontSize: bold ? 14 : 13,
              fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontSize: bold ? 16 : 14,
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  void _showPurchaseListDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.receipt_long_rounded, color: Colors.indigo[700]),
            const SizedBox(width: 10),
            const Text('Purchase List'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_purchaseItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No items in purchase list'),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _purchaseItems.length,
                    itemBuilder: (context, index) {
                      final item = _purchaseItems[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.indigo[100],
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: Colors.indigo[700],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            item['clothType'],
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${item['totalMeters'].toStringAsFixed(0)}m @ PKR ${item['costPerMeter'].toStringAsFixed(2)}/m',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'PKR ${item['totalCost'].toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.indigo[700],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  _removeFromCart(index);
                                  Navigator.pop(ctx);
                                  if (_purchaseItems.isNotEmpty) {
                                    _showPurchaseListDialog();
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (_purchaseItems.isNotEmpty) ...[
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'GRAND TOTAL',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'PKR ${_cartTotalCost.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo[700],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (_purchaseItems.isNotEmpty)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo[700],
              ),
              icon: const Icon(
                Icons.save_rounded,
                color: Colors.white,
                size: 18,
              ),
              label: const Text(
                'Save Purchase',
                style: TextStyle(color: Colors.white),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _showSnack('Purchase saved successfully!', Colors.green);
              },
            ),
        ],
      ),
    );
  }
}
