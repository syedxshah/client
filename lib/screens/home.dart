import 'package:client/backend/name.dart';
import 'package:client/screens/setting.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NAME n = NAME();
  String name = '...';

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    String loadedName = await n.read();
    setState(() {
      name = loadedName;
    });
  }

  DateTime startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime endDate = DateTime.now();

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStartDate ? startDate : endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          startDate = picked;
        } else {
          endDate = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Welcome, $name',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.blueGrey[50],
        foregroundColor: Colors.black,
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            mini: true,
            heroTag: "settings_btn",
            backgroundColor: Colors.blueGrey,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const Setting()),
            ),
            child: const Icon(Icons.settings, size: 20),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            mini: true,
            heroTag: "logout_btn",
            backgroundColor: Colors.redAccent,
            onPressed: () => _showLogoutDialog(context),
            child: const Icon(Icons.logout, size: 20),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "FILTER BY DATE RANGE",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.blueGrey,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildDateField(
                  "Start Date",
                  startDate,
                  () => _selectDate(context, true),
                ),
                const SizedBox(width: 16),
                _buildDateField(
                  "End Date",
                  endDate,
                  () => _selectDate(context, false),
                ),
              ],
            ),
            const SizedBox(height: 30),

            // --- STATISTICS ROW ---
            Row(
              children: [
                _buildStatCard(
                  'Total Sale',
                  '0.00',
                  Colors.green,
                  Icons.trending_up,
                ),
                _buildStatCard(
                  'Purchase',
                  '0.00',
                  Colors.blue,
                  Icons.shopping_cart,
                ),
                _buildStatCard(
                  'Total Expense',
                  '0.00',
                  Colors.orange,
                  Icons.money_off,
                ),
                _buildStatCard(
                  'Total Profit',
                  '0.00',
                  Colors.teal,
                  Icons.account_balance,
                ),
              ],
            ),
            const SizedBox(height: 30),
            const Divider(),
            const SizedBox(height: 20),

            // --- NAVIGATION GRID ---
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                childAspectRatio: 4.5,
                children: [
                  _buildNavButton(
                    context,
                    Icons.storefront,
                    'Vendor',
                    Colors.indigo,
                  ),
                  _buildNavButton(
                    context,
                    Icons.people_alt,
                    'Customer',
                    Colors.purple,
                  ),
                  _buildNavButton(
                    context,
                    Icons.add_business,
                    'Purchasing',
                    Colors.blueGrey,
                  ),
                  _buildNavButton(
                    context,
                    Icons.receipt_long,
                    'Selling',
                    Colors.deepOrange,
                  ),
                  _buildNavButton(
                    context,
                    Icons.checkroom,
                    'Cloth',
                    Colors.brown,
                  ),
                  _buildNavButton(
                    context,
                    Icons.menu_book,
                    'Khata',
                    Colors.blue,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateField(String label, DateTime date, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: Colors.grey[50],
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.calendar_month, size: 20),
          ),
          child: Text(DateFormat('dd-MM-yyyy').format(date)),
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Expanded(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavButton(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
  ) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: Colors.white,
        elevation: 0,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: BorderSide(color: color.withOpacity(0.3)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      // --- USING YOUR EXACT TERNARY LOGIC ---
      onPressed: () {
        label == 'Vendor'
            ? Navigator.pushNamed(context, '/vendor')
            : label == 'Customer'
            ? Navigator.pushNamed(context, '/customer')
            : label == 'Purchasing'
            ? Navigator.pushNamed(context, '/purchasing')
            : label == 'Selling'
            ? Navigator.pushNamed(context, '/selling')
            : label == 'Cloth'
            ? Navigator.pushNamed(context, '/cloth')
            : Navigator.pushNamed(context, '/khata');
      },
      icon: Icon(icon, size: 22),
      label: Text(
        label,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Confirm Logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushReplacementNamed(context, '/');
            },
            child: const Text('Yes'),
          ),
        ],
      ),
    );
  }
}
