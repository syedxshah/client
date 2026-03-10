import 'dart:io';
import 'package:client/backend/name.dart';
import 'package:client/backend/password.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/backvender.dart';
import 'package:client/backend/bcustomer.dart';
import 'package:client/backend/bcloth.dart';
import 'package:client/backend/bvenderpurchase.dart';
import 'package:client/routes/routes.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class Setting extends StatefulWidget {
  const Setting({super.key});

  @override
  State<Setting> createState() => _SettingState();
}

class _SettingState extends State<Setting> {
  // Local state for the developer name (ideally this would load from your backend)
  String devName = "Ansar Ali";
  int val = 0;

  @override
  // 1. Name Change Dialog
  void _showNameDialog(BuildContext context) {
    NAME n = NAME();
    final TextEditingController nameController = TextEditingController(
      text: devName,
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Change Display Name'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'Enter Name',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                val = await n.writeName(nameController.text);

                // Note: You should call your backend here to save the name permanently
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: val == 1
                        ? const Text('Name updated successfully!')
                        : const Text('Failed to update name.'),
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  // 2. About Dialog (Updated to show the dynamic name)
  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('About Developer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Developer Information',
                style: TextStyle(decoration: TextDecoration.underline),
              ),
              const SizedBox(height: 10),
              Text.rich(
                TextSpan(
                  text: 'Name: ',
                  children: [
                    TextSpan(
                      text: 'Syed Ansar Ali',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text.rich(
                TextSpan(
                  text: 'Company: ',
                  children: [
                    TextSpan(
                      text: 'Iansar',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Divider(height: 30),
              const Text('Contact me on WhatsApp:'),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final Uri url = Uri.parse("https://wa.me/923197081824");
                  try {
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  } catch (e) {
                    debugPrint("Error: $e");
                  }
                },
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.phone, color: Colors.green),
                      SizedBox(width: 10),
                      Text(
                        '+92 319 7081824',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // 3. Password Dialog (Your existing logic)
  void _showPasswordDialog(BuildContext context) {
    PASS p = PASS();
    final TextEditingController passwordController = TextEditingController();
    bool isObscured = true;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Change Password'),
              content: SizedBox(
                width: 300,
                child: TextField(
                  controller: passwordController,
                  obscureText: isObscured,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(
                        isObscured ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setState(() => isObscured = !isObscured),
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (passwordController.text.isNotEmpty) {
                      int val = await p.writePassword(passwordController.text);
                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(val == 1 ? 'Success!' : 'Failed!'),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Update'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 4. Reset Dialog - Delete all data and go to login
  void _showResetDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
            SizedBox(width: 10),
            Text('Reset All Data'),
          ],
        ),
        content: const Text(
          'This will permanently delete ALL data including:\n\n'
          '• Vendors\n'
          '• Customers\n'
          '• Cloth records\n'
          '• Purchases\n'
          '• All database files\n\n'
          'This action cannot be undone!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx); // Close dialog first

              // Show loading dialog
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (ctx) => const AlertDialog(
                  content: Row(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(width: 20),
                      Text('Deleting all data...'),
                    ],
                  ),
                ),
              );

              try {
                // Delete all database tables
                await PurchasingVendorList.getInstance().dropAllTables();
                await Vender.getInstance.dropAllTables();
                await Customer.getInstance.dropAllTables();
                await Cloth.getInstance.dropAllTables();
                await VenderPurchase.getInstance.dropAllTables();

                // Delete all .db and .txt files in app directory
                final dir = await getApplicationDocumentsDirectory();
                final files = dir.listSync();
                for (var f in files) {
                  try {
                    if (f is File) {
                      String path = f.path.toLowerCase();
                      if (path.endsWith('.db') || path.endsWith('.txt')) {
                        await f.delete();
                      }
                    }
                  } catch (_) {}
                }

                if (context.mounted) {
                  Navigator.pop(context); // Close loading dialog

                  // Show success message
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('All data deleted successfully!'),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 2),
                    ),
                  );

                  // Navigate to login screen and clear all routes
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    Routes.password,
                    (route) => false,
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  Navigator.pop(context); // Close loading dialog
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text(
              'Delete All',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), centerTitle: true),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildTile(
                Icons.info_outline,
                Colors.blue,
                'About',
                'Developer Info',
                () => _showAboutDialog(context),
              ),
              _buildTile(
                Icons.person_pin,
                Colors.teal,
                'Change Name',
                'Update display name',
                () => _showNameDialog(context),
              ),
              _buildTile(
                Icons.password,
                Colors.orange,
                'Change Password',
                'Update security',
                () => _showPasswordDialog(context),
              ),
              _buildTile(
                Icons.cloud_upload_outlined,
                Colors.green,
                'Backup',
                'Sync to cloud',
                () {},
              ),
              _buildTile(
                Icons.settings_backup_restore,
                Colors.purple,
                'Restore',
                'Recover data',
                () {},
              ),
              _buildTile(
                Icons.delete_forever,
                Colors.red,
                'Reset',
                'Delete all data',
                () => _showResetDialog(context),
                isDestructive: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTile(
    IconData icon,
    Color color,
    String title,
    String subtitle,
    VoidCallback onTap, {
    bool isDestructive = false,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: color),
          title: Text(
            title,
            style: TextStyle(color: isDestructive ? Colors.red : null),
          ),
          subtitle: Text(subtitle),
          onTap: onTap,
        ),
        const Divider(),
      ],
    );
  }
}
