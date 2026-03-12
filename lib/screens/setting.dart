import 'dart:io';
import 'package:client/backend/name.dart';
import 'package:client/backend/password.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/backvender.dart';
import 'package:client/backend/bcustomer.dart';
import 'package:client/backend/bcloth.dart';
import 'package:client/backend/bvenderpurchase.dart';
import 'package:client/backend/bcash.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/backend/bsales.dart';
import 'package:client/backend/bdamage.dart';
import 'package:client/backend/bcustomer_balance.dart';
import 'package:client/backend/bvendor_balance.dart';
import 'package:client/routes/routes.dart';
import 'package:excel/excel.dart' hide TextSpan;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
          '• Vendors & Vendor Balance\n'
          '• Customers & Customer Balance\n'
          '• Cloth & Purchases\n'
          '• Sales & Credits\n'
          '• Cash Transactions\n'
          '• Damage Records\n'
          '• Settings (Name & Password)\n\n'
          'All database files (.db) and config files (.txt) will be deleted.\n\n'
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
                // Delete all database tables using dropAllTables methods
                // This properly closes DB connections before deleting files
                await PurchasingVendorList.getInstance().dropAllTables();
                await Vender.getInstance.dropAllTables();
                await Customer.getInstance.dropAllTables();
                await Cloth.getInstance.dropAllTables();
                await VenderPurchase.getInstance.dropAllTables();
                await CashDB.getInstance.dropAllTables();
                await CreditDB.getInstance.dropAllTables();
                await SalesDB.getInstance.dropAllTables();
                await DamageDB.getInstance.dropAllTables();
                await CustomerBalanceDB.getInstance.dropAllTables();
                await VendorBalanceDB.getInstance.dropAllTables();

                // Delete all remaining .db and .txt files in app directory
                final dir = await getApplicationDocumentsDirectory();
                final files = dir.listSync();

                for (var f in files) {
                  try {
                    if (f is File) {
                      String fileName = f.path
                          .split(Platform.pathSeparator)
                          .last
                          .toLowerCase();
                      // Delete any .db, .txt, and SQLite journal files
                      if (fileName.endsWith('.db') ||
                          fileName.endsWith('.txt') ||
                          fileName.endsWith('.db-wal') ||
                          fileName.endsWith('.db-shm') ||
                          fileName.endsWith('.db-journal')) {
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

  // 5. Backup - Export all data to Excel files
  Future<void> _showBackupDialog(BuildContext context) async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // Pick folder
      String? selectedDirectory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select Backup Folder',
      );

      if (selectedDirectory == null) {
        Navigator.pop(context);
        return;
      }

      // Create backup folder with timestamp
      String timestamp = DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now());
      String backupFolder = '$selectedDirectory/backup_$timestamp';
      await Directory(backupFolder).create(recursive: true);

      // Initialize databases
      Vender venderDB = Vender.getInstance;
      Customer customerDB = Customer.getInstance;
      Cloth clothDB = Cloth.getInstance;
      VenderPurchase venderPurchaseDB = VenderPurchase.getInstance;
      CashDB cashDB = CashDB.getInstance;
      CreditDB creditDB = CreditDB.getInstance;
      SalesDB salesDB = SalesDB.getInstance;
      DamageDB damageDB = DamageDB.getInstance;
      CustomerBalanceDB customerBalanceDB = CustomerBalanceDB.getInstance;
      VendorBalanceDB vendorBalanceDB = VendorBalanceDB.getInstance;

      int filesExported = 0;

      // Export Vendors
      List<Map<String, dynamic>> vendors = await venderDB.Showvender();
      if (vendors.isNotEmpty) {
        await _exportToExcel(vendors, '$backupFolder/vendors.xlsx', 'Vendors');
        filesExported++;
      }

      // Export Customers
      List<Map<String, dynamic>> customers = await customerDB.Showcustomer();
      if (customers.isNotEmpty) {
        await _exportToExcel(
          customers,
          '$backupFolder/customers.xlsx',
          'Customers',
        );
        filesExported++;
      }

      // Export Cloth
      List<Map<String, dynamic>> cloths = await clothDB.Showcloth();
      if (cloths.isNotEmpty) {
        await _exportToExcel(cloths, '$backupFolder/cloth.xlsx', 'Cloth');
        filesExported++;
      }

      // Export Vendor Purchases
      List<Map<String, dynamic>> purchases =
          await venderPurchaseDB.Showvenderpurchase();
      if (purchases.isNotEmpty) {
        await _exportToExcel(
          purchases,
          '$backupFolder/vendor_purchases.xlsx',
          'VendorPurchases',
        );
        filesExported++;
      }

      // Export Cash Transactions
      List<Map<String, dynamic>> cash = await cashDB.getAllCashTransactions();
      if (cash.isNotEmpty) {
        await _exportToExcel(cash, '$backupFolder/cash.xlsx', 'Cash');
        filesExported++;
      }

      // Export Credit Entries
      List<Map<String, dynamic>> credits = await creditDB.getAllCreditEntries();
      if (credits.isNotEmpty) {
        await _exportToExcel(credits, '$backupFolder/credits.xlsx', 'Credits');
        filesExported++;
      }

      // Export Sales
      List<Map<String, dynamic>> sales = await salesDB.getAllSales();
      if (sales.isNotEmpty) {
        await _exportToExcel(sales, '$backupFolder/sales.xlsx', 'Sales');
        filesExported++;
      }

      // Export Damages
      List<Map<String, dynamic>> damages = await damageDB.getAllDamages();
      if (damages.isNotEmpty) {
        await _exportToExcel(damages, '$backupFolder/damages.xlsx', 'Damages');
        filesExported++;
      }

      // Export Customer Balances
      List<Map<String, dynamic>> custBalances = await customerBalanceDB
          .getAllCustomerBalances();
      if (custBalances.isNotEmpty) {
        await _exportToExcel(
          custBalances,
          '$backupFolder/customer_balances.xlsx',
          'CustomerBalances',
        );
        filesExported++;
      }

      // Export Vendor Balances
      List<Map<String, dynamic>> vendorBalances = await vendorBalanceDB
          .getAllVendorBalances();
      if (vendorBalances.isNotEmpty) {
        await _exportToExcel(
          vendorBalances,
          '$backupFolder/vendor_balances.xlsx',
          'VendorBalances',
        );
        filesExported++;
      }

      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ Backup complete! $filesExported files exported to:\n$backupFolder',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backup failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _exportToExcel(
    List<Map<String, dynamic>> data,
    String filePath,
    String sheetName,
  ) async {
    var excel = Excel.createExcel();
    excel.rename('Sheet1', sheetName);
    Sheet sheet = excel[sheetName];

    if (data.isEmpty) return;

    // Add headers
    List<String> headers = data.first.keys.toList();
    for (int i = 0; i < headers.length; i++) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
          .value = TextCellValue(
        headers[i],
      );
    }

    // Add data rows
    for (int row = 0; row < data.length; row++) {
      Map<String, dynamic> rowData = data[row];
      for (int col = 0; col < headers.length; col++) {
        var value = rowData[headers[col]];
        CellValue? cellValue;
        if (value == null) {
          cellValue = TextCellValue('');
        } else if (value is int) {
          cellValue = IntCellValue(value);
        } else if (value is double) {
          cellValue = DoubleCellValue(value);
        } else {
          cellValue = TextCellValue(value.toString());
        }
        sheet
                .cell(
                  CellIndex.indexByColumnRow(
                    columnIndex: col,
                    rowIndex: row + 1,
                  ),
                )
                .value =
            cellValue;
      }
    }

    // Save file
    var bytes = excel.save();
    if (bytes != null) {
      File(filePath).writeAsBytesSync(bytes);
    }
  }

  // 6. Restore - Import data from Excel files
  Future<void> _showRestoreDialog(BuildContext context) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 10),
            Text('Restore Data'),
          ],
        ),
        content: const Text(
          'This will import data from Excel backup files.\n\n'
          'Note: Existing data will be MERGED with backup data.\n'
          'Duplicate entries may be created.\n\n'
          'Select the backup folder containing Excel files.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            onPressed: () async {
              Navigator.pop(context);
              await _performRestore(context);
            },
            child: const Text(
              'Select Folder',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _performRestore(BuildContext context) async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // Pick folder
      String? selectedDirectory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select Backup Folder',
      );

      if (selectedDirectory == null) {
        Navigator.pop(context);
        return;
      }

      // Initialize databases
      Vender venderDB = Vender.getInstance;
      Customer customerDB = Customer.getInstance;
      Cloth clothDB = Cloth.getInstance;
      CashDB cashDB = CashDB.getInstance;
      CreditDB creditDB = CreditDB.getInstance;

      int filesImported = 0;
      int recordsImported = 0;

      // Check for each Excel file and import
      Directory dir = Directory(selectedDirectory);
      List<FileSystemEntity> files = dir.listSync();

      for (var file in files) {
        if (file is File && file.path.endsWith('.xlsx')) {
          String fileName = file.path
              .split(Platform.pathSeparator)
              .last
              .toLowerCase();
          List<Map<String, dynamic>> data = await _importFromExcel(file.path);

          if (data.isEmpty) continue;

          if (fileName == 'vendors.xlsx') {
            for (var row in data) {
              String uid =
                  row['uid']?.toString() ??
                  DateTime.now().millisecondsSinceEpoch.toString();
              await venderDB.addvender(
                uid,
                row['name']?.toString() ?? '',
                row['phone']?.toString() ?? '',
                row['address']?.toString() ?? '',
                row['email']?.toString() ?? '',
              );
              recordsImported++;
            }
            filesImported++;
          } else if (fileName == 'customers.xlsx') {
            for (var row in data) {
              await customerDB.addcustomer(
                row['name']?.toString() ?? '',
                row['phone']?.toString() ?? '',
                row['address']?.toString() ?? '',
                row['city']?.toString() ?? '',
              );
              recordsImported++;
            }
            filesImported++;
          } else if (fileName == 'cloth.xlsx') {
            for (var row in data) {
              await clothDB.addcloth(row['name']?.toString() ?? '');
              recordsImported++;
            }
            filesImported++;
          } else if (fileName == 'cash.xlsx') {
            for (var row in data) {
              await cashDB.addCashTransaction(
                type: row['type']?.toString() ?? 'income',
                source: row['source']?.toString() ?? '',
                referenceId: row['referenceId']?.toString() ?? '',
                customerName: row['customerName']?.toString() ?? '',
                amount: double.tryParse(row['amount']?.toString() ?? '0') ?? 0,
                description: row['description']?.toString() ?? '',
                category: row['category']?.toString() ?? 'General',
              );
              recordsImported++;
            }
            filesImported++;
          } else if (fileName == 'credits.xlsx') {
            for (var row in data) {
              await creditDB.addCreditEntry(
                type: row['type']?.toString() ?? 'receivable',
                source: row['source']?.toString() ?? '',
                referenceId: row['referenceId']?.toString() ?? '',
                customerId: row['customerId']?.toString() ?? '',
                customerName: row['customerName']?.toString() ?? '',
                phone: row['phone']?.toString() ?? '',
                totalAmount:
                    double.tryParse(row['totalAmount']?.toString() ?? '0') ?? 0,
                description: row['description']?.toString() ?? '',
              );
              recordsImported++;
            }
            filesImported++;
          }
          // Add more file handlers as needed
        }
      }

      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ Restore complete! $filesImported files, $recordsImported records imported',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restore failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<List<Map<String, dynamic>>> _importFromExcel(String filePath) async {
    List<Map<String, dynamic>> result = [];

    try {
      var bytes = File(filePath).readAsBytesSync();
      var excel = Excel.decodeBytes(bytes);

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table];
        if (sheet == null || sheet.rows.isEmpty) continue;

        // First row is headers
        List<String> headers = [];
        for (var cell in sheet.rows.first) {
          headers.add(cell?.value?.toString() ?? '');
        }

        // Rest are data rows
        for (int i = 1; i < sheet.rows.length; i++) {
          Map<String, dynamic> rowData = {};
          for (int j = 0; j < headers.length && j < sheet.rows[i].length; j++) {
            var cellValue = sheet.rows[i][j]?.value;
            if (cellValue is IntCellValue) {
              rowData[headers[j]] = cellValue.value;
            } else if (cellValue is DoubleCellValue) {
              rowData[headers[j]] = cellValue.value;
            } else if (cellValue is TextCellValue) {
              rowData[headers[j]] = cellValue.value;
            } else {
              rowData[headers[j]] = cellValue?.toString() ?? '';
            }
          }
          result.add(rowData);
        }
        break; // Only process first sheet
      }
    } catch (e) {
      print('Error importing Excel: $e');
    }

    return result;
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
                'Export data to Excel',
                () => _showBackupDialog(context),
              ),
              _buildTile(
                Icons.settings_backup_restore,
                Colors.purple,
                'Restore',
                'Import from Excel',
                () => _showRestoreDialog(context),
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
