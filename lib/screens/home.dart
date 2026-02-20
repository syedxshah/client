import 'package:client/backend/name.dart';
import 'package:client/home/vendor.dart';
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
  String name = '  N/A  ';

  @override
  void initState() {
    super.initState();
    name = n.read().toString();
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

  // Function to pick date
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
      appBar: AppBar(title: Text('Welcome, $name'), centerTitle: true),
      // --- SMALL FLOATING BUTTONS ---
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            mini: true,
            heroTag: "settings_btn",
            backgroundColor: Colors.blueGrey,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => Setting()),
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
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- DATE SELECTION SECTION (TOP & OUTSIDE) ---
            const Text(
              "Filter by Date Range",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildDateField(
                  "Start Date",
                  startDate,
                  () => _selectDate(context, true),
                ),
                const SizedBox(width: 20),
                _buildDateField(
                  "End Date",
                  endDate,
                  () => _selectDate(context, false),
                ),
              ],
            ),
            const SizedBox(height: 25),

            // --- STATISTICS ROW ---
            Row(
              children: [
                _buildStatCard('Total Sale', '0.00', Colors.green),
                _buildStatCard('Purchase', '0.00', Colors.blue),
                _buildStatCard('Total Expense', '0.00', Colors.orange),
                _buildStatCard('Total Profit', '0.00', Colors.teal),
              ],
            ),
            const SizedBox(height: 30),
            const Divider(),

            // --- NAVIGATION GRID ---
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                childAspectRatio: 4,
                children: [
                  _buildNavButton(
                    context,
                    Icons.person,
                    'Vendor',
                    Colors.indigo,
                  ),
                  _buildNavButton(
                    context,
                    Icons.group,
                    'Customer',
                    Colors.purple,
                  ),
                  _buildNavButton(
                    context,
                    Icons.shopping_cart,
                    'Purchasing',
                    Colors.blueGrey,
                  ),
                  _buildNavButton(
                    context,
                    Icons.sell,
                    'Selling',
                    Colors.deepOrange,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget for Date Picking Fields
  Widget _buildDateField(String label, DateTime date, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.calendar_month),
          ),
          child: Text(DateFormat('dd-MM-yyyy').format(date)),
        ),
      ),
    );
  }

  // Remaining UI Helper Methods
  Widget _buildStatCard(String label, String value, Color color) {
    return Expanded(
      child: Card(
        elevation: 4,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: color, width: 5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
        side: BorderSide(color: color),
      ),
      onPressed: () {
        label == 'Vendor'
            ? Navigator.pushNamed(context, '/vendor')
            : label == 'Customer'
            ? Navigator.pushNamed(context, '/customer')
            : label == 'Purchasing'
            ? Navigator.pushNamed(context, '/purchasing')
            : Navigator.pushNamed(context, '/selling');
      },
      icon: Icon(icon),
      label: Text(label),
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
              // Implement your logout logic here
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Logged out successfully!')),
              );
              Navigator.pushReplacementNamed(context, '/');
            },
            child: const Text('Yes'),
          ),
        ],
      ),
    );
  }
}
