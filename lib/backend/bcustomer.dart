import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'package:client/backend/bcustomer_balance.dart';
import 'package:client/backend/bsales.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/backend/bcash.dart';

class Customer {
  static final T_customer = 'T_customer';
  static final C_customerid = 'id';
  static final C_customeruid = 'uid';
  static final C_customername = 'name';
  static final C_customerphone = 'phone';
  static final C_customeraddress = 'address';
  static final C_customercity = 'city';
  static final C_isComplete = 'isComplete'; // 1 = complete, 0 = incomplete

  // Static variable to track next UID (assigned but read is implicit in counter logic)
  // ignore: unused_field
  static int _nextUID = 1;
  static bool _uidInitialized = false;
  static bool _columnChecked = false;

  Customer._();
  static final Customer getInstance = Customer._();

  Database? _mycustomer;

  Future<Database> getcustomerDB() async {
    _mycustomer ??= await opencustomerDB();

    // Ensure column check happens at least once per app session
    if (!_columnChecked) {
      await _ensureIsCompleteColumn(_mycustomer!);
      _columnChecked = true;
    }

    return _mycustomer!;
  }

  Future<Database> opencustomerDB() async {
    // 2. Windows/Linux initialization logic
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "customer.db");

    return await openDatabase(
      path,
      version: 2,
      onOpen: (db) async {
        // Initialize UID counter from database
        await _initializeUIDCounter(db);
        // Ensure isComplete column exists (for existing databases)
        await _ensureIsCompleteColumn(db);
      },
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_customer ("
          "$C_customerid INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_customeruid TEXT UNIQUE, "
          "$C_customername TEXT, "
          "$C_customerphone TEXT, "
          "$C_customeraddress TEXT, "
          "$C_customercity TEXT, "
          "$C_isComplete INTEGER DEFAULT 1"
          ")",
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Add isComplete column to existing table
          await db.execute(
            "ALTER TABLE $T_customer ADD COLUMN $C_isComplete INTEGER DEFAULT 1",
          );
        }
      },
    );
  }

  // Initialize UID counter from existing database records
  Future<void> _initializeUIDCounter(Database db) async {
    try {
      List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT MAX(CAST(SUBSTR($C_customeruid, 1, 8) AS INTEGER)) as max_uid FROM $T_customer',
      );

      if (result.isNotEmpty && result[0]['max_uid'] != null) {
        _nextUID = (result[0]['max_uid'] as int) + 1;
      } else {
        _nextUID = 1;
      }
    } catch (e) {
      _nextUID = 1;
    }
    _uidInitialized = true;
  }

  // Ensure isComplete column exists (for existing databases that weren't upgraded)
  Future<void> _ensureIsCompleteColumn(Database db) async {
    try {
      // Check if column exists by querying table info
      List<Map<String, dynamic>> columns = await db.rawQuery(
        "PRAGMA table_info($T_customer)",
      );

      bool hasIsComplete = columns.any((col) => col['name'] == C_isComplete);

      if (!hasIsComplete) {
        await db.execute(
          "ALTER TABLE $T_customer ADD COLUMN $C_isComplete INTEGER DEFAULT 1",
        );
      }
    } catch (e) {
      // Column might already exist, ignore error
    }
  }

  // Get next available UID (reuse deleted ones)
  Future<String> getNextUID() async {
    Database db = await getcustomerDB();

    // Wait until UID counter is initialized from database
    int attempts = 0;
    while (!_uidInitialized && attempts < 100) {
      await Future.delayed(Duration(milliseconds: 50));
      attempts++;
    }

    // Get all existing UIDs
    List<Map<String, dynamic>> result = await db.rawQuery(
      'SELECT $C_customeruid FROM $T_customer ORDER BY CAST($C_customeruid AS INTEGER) ASC',
    );

    Set<int> existingUIDs = {};
    for (var row in result) {
      int uid = int.parse(row[C_customeruid] as String);
      existingUIDs.add(uid);
    }

    // Find first missing UID
    int nextUID = 1;
    while (existingUIDs.contains(nextUID)) {
      nextUID++;
    }

    _nextUID = nextUID + 1;
    return nextUID.toString().padLeft(8, '0');
  }

  Future<bool> addcustomer(
    String name,
    String phone,
    String address,
    String city,
  ) async {
    Database db = await getcustomerDB();
    String uid = await getNextUID();

    // Check if customer details are complete
    int isComplete =
        (name.isNotEmpty &&
            phone.isNotEmpty &&
            address.isNotEmpty &&
            city.isNotEmpty)
        ? 1
        : 0;

    int res = await db.insert(T_customer, {
      C_customeruid: uid,
      C_customername: name,
      C_customerphone: phone,
      C_customeraddress: address,
      C_customercity: city,
      C_isComplete: isComplete,
    });

    // Create customer balance record
    if (res > 0) {
      CustomerBalanceDB balanceDB = CustomerBalanceDB.getInstance;
      await balanceDB.createCustomerBalance(uid, name);
    }

    return res > 0;
  }

  /// Add customer with partial details (from selling screen)
  /// Returns the customer UID if successful, null otherwise
  Future<String?> addCustomerPartial({
    required String name,
    String phone = '',
    String address = '',
    String city = '',
  }) async {
    Database db = await getcustomerDB();
    String uid = await getNextUID();

    // Check if customer details are complete
    int isComplete =
        (name.isNotEmpty &&
            phone.isNotEmpty &&
            address.isNotEmpty &&
            city.isNotEmpty)
        ? 1
        : 0;

    int res = await db.insert(T_customer, {
      C_customeruid: uid,
      C_customername: name,
      C_customerphone: phone,
      C_customeraddress: address,
      C_customercity: city,
      C_isComplete: isComplete,
    });

    // Create customer balance record
    if (res > 0) {
      CustomerBalanceDB balanceDB = CustomerBalanceDB.getInstance;
      await balanceDB.createCustomerBalance(uid, name);
      return uid;
    }

    return null;
  }

  /// Update customer details and mark as complete if all fields filled
  Future<bool> updateCustomer({
    required String uid,
    required String name,
    required String phone,
    required String address,
    required String city,
  }) async {
    Database db = await getcustomerDB();

    // Check if customer details are complete
    int isComplete =
        (name.isNotEmpty &&
            phone.isNotEmpty &&
            address.isNotEmpty &&
            city.isNotEmpty)
        ? 1
        : 0;

    int res = await db.update(
      T_customer,
      {
        C_customername: name,
        C_customerphone: phone,
        C_customeraddress: address,
        C_customercity: city,
        C_isComplete: isComplete,
      },
      where: '$C_customeruid = ?',
      whereArgs: [uid],
    );

    // Update name in balance record too
    if (res > 0) {
      CustomerBalanceDB balanceDB = CustomerBalanceDB.getInstance;
      await balanceDB.updateCustomerName(uid, name);
    }

    return res > 0;
  }

  /// Get customer by UID
  Future<Map<String, dynamic>?> getCustomerByUid(String uid) async {
    Database db = await getcustomerDB();
    List<Map<String, dynamic>> result = await db.query(
      T_customer,
      where: '$C_customeruid = ?',
      whereArgs: [uid],
    );
    if (result.isNotEmpty) {
      return result.first;
    }
    return null;
  }

  /// Get customer by name (for checking if exists)
  Future<Map<String, dynamic>?> getCustomerByName(String name) async {
    Database db = await getcustomerDB();
    List<Map<String, dynamic>> result = await db.query(
      T_customer,
      where: '$C_customername = ?',
      whereArgs: [name],
    );
    if (result.isNotEmpty) {
      return result.first;
    }
    return null;
  }

  /// Get all incomplete customers
  Future<List<Map<String, dynamic>>> getIncompleteCustomers() async {
    Database db = await getcustomerDB();
    List<Map<String, dynamic>> res = await db.query(
      T_customer,
      where: '$C_isComplete = ?',
      whereArgs: [0],
    );
    return res;
  }

  /// Check if customer has complete details
  bool isCustomerComplete(Map<String, dynamic> customer) {
    return (customer['isComplete'] as int?) == 1;
  }

  Future<List<Map<String, dynamic>>> Showcustomer() async {
    Database db = await getcustomerDB();
    List<Map<String, dynamic>> res = await db.query(T_customer);
    return res;
  }

  Future<bool> deletecustomer(String uid) async {
    Database db = await getcustomerDB();

    // Get customer name for cascade delete
    Map<String, dynamic>? customer = await getCustomerByUid(uid);
    String customerName = customer?['name']?.toString() ?? '';

    int res = await db.delete(
      T_customer,
      where: "$C_customeruid = ?",
      whereArgs: [uid],
    );

    if (res > 0) {
      print('✓ Customer with ID: $uid was successfully deleted');

      // Cascade delete all related records

      // 1. Delete customer balance record
      CustomerBalanceDB balanceDB = CustomerBalanceDB.getInstance;
      await balanceDB.deleteCustomerBalance(uid);

      // 2. Delete all sales for this customer
      SalesDB salesDB = SalesDB.getInstance;
      await salesDB.deleteByCustomerId(uid);

      // 3. Delete all credit entries for this customer
      if (customerName.isNotEmpty) {
        CreditDB creditDB = CreditDB.getInstance;
        await creditDB.deleteByCustomerName(customerName);

        // 4. Delete all cash transactions for this customer
        CashDB cashDB = CashDB.getInstance;
        await cashDB.deleteByCustomerName(customerName);
      }

      await _initializeUIDCounter(db);
    } else {
      print('✗ Failed to delete customer with ID: $uid');
    }

    return res > 0;
  }

  /// Get count of related items for warning message
  Future<Map<String, int>> getRelatedItemsCount(String uid) async {
    Map<String, int> counts = {'sales': 0, 'credits': 0};

    try {
      // Get customer name
      Map<String, dynamic>? customer = await getCustomerByUid(uid);
      String customerName = customer?['name']?.toString() ?? '';

      // Count sales
      SalesDB salesDB = SalesDB.getInstance;
      List<Map<String, dynamic>> sales = await salesDB.getSalesByCustomerId(
        uid,
      );
      counts['sales'] = sales.length;

      // Count credits
      if (customerName.isNotEmpty) {
        CreditDB creditDB = CreditDB.getInstance;
        List<Map<String, dynamic>> credits = await creditDB
            .getAllCreditEntries();
        counts['credits'] = credits
            .where((c) => c['customerName'] == customerName)
            .length;
      }
    } catch (e) {
      print('Error getting related items count: $e');
    }

    return counts;
  }

  // Reset all data - drop database file
  Future<void> dropAllTables() async {
    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "customer.db");
    File dbFile = File(path);
    if (await dbFile.exists()) {
      if (_mycustomer != null) {
        await _mycustomer!.close();
        _mycustomer = null;
      }
      await dbFile.delete();
    }
    _nextUID = 1;
    _uidInitialized = false;
  }
}
