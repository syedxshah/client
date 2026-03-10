import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class Customer {
  static final T_customer = 'T_customer';
  static final C_customerid = 'id';
  static final C_customeruid = 'uid';
  static final C_customername = 'name';
  static final C_customerphone = 'phone';
  static final C_customeraddress = 'address';
  static final C_customercity = 'city';

  // Static variable to track next UID
  static int _nextUID = 1;
  static bool _uidInitialized = false;

  Customer._();
  static final Customer getInstance = Customer._();

  Database? _mycustomer;

  Future<Database> getcustomerDB() async {
    _mycustomer ??= await opencustomerDB();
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
      version: 1,
      onOpen: (db) async {
        // Initialize UID counter from database
        await _initializeUIDCounter(db);
      },
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_customer ("
          "$C_customerid INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_customeruid TEXT UNIQUE, "
          "$C_customername TEXT, "
          "$C_customerphone TEXT, "
          "$C_customeraddress TEXT, "
          "$C_customercity TEXT"
          ")",
        );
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

    int res = await db.insert(T_customer, {
      C_customeruid: uid,
      C_customername: name,
      C_customerphone: phone,
      C_customeraddress: address,
      C_customercity: city,
    });
    return res > 0;
  }

  Future<List<Map<String, dynamic>>> Showcustomer() async {
    Database db = await getcustomerDB();
    List<Map<String, dynamic>> res = await db.query(T_customer);
    return res;
  }

  Future<bool> deletecustomer(String uid) async {
    Database db = await getcustomerDB();
    int res = await db.delete(
      T_customer,
      where: "$C_customeruid = ?",
      whereArgs: [uid],
    );

    if (res > 0) {
      print('✓ Customer with ID: $uid was successfully deleted');

      await _initializeUIDCounter(db);
    } else {
      print('✗ Failed to delete customer with ID: $uid');
    }

    return res > 0;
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
