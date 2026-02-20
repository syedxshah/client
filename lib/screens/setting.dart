import 'package:client/backend/password.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class Setting extends StatefulWidget {
  const Setting({super.key});

  @override
  State<Setting> createState() => _SettingState();
}

class _SettingState extends State<Setting> {
  // 1. About Dialog - Fixed for Windows (No ** bolding)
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
              // We use Text.rich or Rows for bolding on Desktop
              const Text.rich(
                TextSpan(
                  text: 'Name: ',
                  children: [
                    TextSpan(
                      text: 'Ansar Ali',
                      style: TextStyle(fontWeight: FontWeight.bold),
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
              const SizedBox(height: 8),
              const Text('Version: 1.0.0'),
              const Divider(height: 30),
              const Text('Contact me on WhatsApp:'),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final Uri url = Uri.parse("https://wa.me/923197081824");
                  try {
                    // Launch directly without checking 'canLaunch'
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  } catch (e) {
                    debugPrint("Error: $e");
                  }
                },
                child: MouseRegion(
                  cursor:
                      SystemMouseCursors.click, // Shows hand cursor on Windows
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.open_in_browser, color: Colors.green),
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

  // 2. Password Dialog with Eye Toggle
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
                width: 300, // Fixed width looks better on Windows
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
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(val == 1 ? 'Success!' : 'Failed!'),
                          ),
                        );
                        Navigator.pop(context);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), centerTitle: true),
      body: Center(
        // Centering the list for better Desktop look
        child: Container(
          constraints: const BoxConstraints(
            maxWidth: 600,
          ), // Limits width on wide screens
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
                () {},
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
