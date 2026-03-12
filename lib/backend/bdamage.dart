import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'package:client/backend/backvender.dart';
import 'package:client/backend/pvendorlist.dart';

class DamageDB {
  static const String T_damage = 'T_damage';
  static const String C_id = 'id';
  static const String C_clothName = 'clothName';
  static const String C_vendorName = 'vendorName';
  static const String C_vendorUid = 'vendorUid';
  static const String C_suid = 'suid';
  static const String C_description = 'description';
  static const String C_meter = 'meter';
  static const String C_value = 'value';
  static const String C_date = 'date';

  DamageDB._();
  static final DamageDB getInstance = DamageDB._();

  Database? _damageDB;

  Future<Database> getDamageDB() async {
    _damageDB ??= await openDamageDB();
    return _damageDB!;
  }

  Future<Database> openDamageDB() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "damage.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_damage ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_clothName TEXT, "
          "$C_vendorName TEXT, "
          "$C_vendorUid TEXT, "
          "$C_suid TEXT, "
          "$C_description TEXT, "
          "$C_meter REAL, "
          "$C_value REAL, "
          "$C_date TEXT"
          ")",
        );
      },
    );
  }

  Future<bool> addDamage({
    required String clothName,
    required String vendorName,
    required String vendorUid,
    required String suid,
    required String description,
    required double meter,
    required double value,
    required String date,
  }) async {
    Database db = await getDamageDB();
    int res = await db.insert(T_damage, {
      C_clothName: clothName,
      C_vendorName: vendorName,
      C_vendorUid: vendorUid,
      C_suid: suid,
      C_description: description,
      C_meter: meter,
      C_value: value,
      C_date: date,
    });
    return res > 0;
  }

  Future<List<Map<String, dynamic>>> getAllDamages() async {
    Database db = await getDamageDB();
    return await db.query(T_damage, orderBy: '$C_date DESC');
  }

  Future<bool> deleteDamage(int id) async {
    Database db = await getDamageDB();

    // First get the item details to delete from pvendorlist
    List<Map<String, dynamic>> items = await db.query(
      T_damage,
      where: '$C_id = ?',
      whereArgs: [id],
    );

    if (items.isNotEmpty) {
      String suid = items.first[C_suid]?.toString() ?? '';
      String clothName = items.first[C_clothName]?.toString() ?? '';

      // Delete from pvendorlist damage table as well
      PurchasingVendorList vendorListDB = PurchasingVendorList.getInstance();
      await vendorListDB.deleteDamageByInvoiceAndItem(suid, clothName);
    }

    int res = await db.delete(T_damage, where: '$C_id = ?', whereArgs: [id]);
    return res > 0;
  }

  Future<bool> clearAllDamages() async {
    Database db = await getDamageDB();

    // Also clear from pvendorlist damage table
    PurchasingVendorList vendorListDB = PurchasingVendorList.getInstance();
    await vendorListDB.clearAllDamageEntries();

    int res = await db.delete(T_damage);
    return res >= 0;
  }

  Future<double> getTotalDamageValue() async {
    Database db = await getDamageDB();
    List<Map<String, dynamic>> result = await db.rawQuery(
      'SELECT SUM($C_value) as total FROM $T_damage',
    );
    if (result.isNotEmpty && result[0]['total'] != null) {
      return (result[0]['total'] as num).toDouble();
    }
    return 0;
  }

  Future<double> getTotalDamageMeter() async {
    Database db = await getDamageDB();
    List<Map<String, dynamic>> result = await db.rawQuery(
      'SELECT SUM($C_meter) as total FROM $T_damage',
    );
    if (result.isNotEmpty && result[0]['total'] != null) {
      return (result[0]['total'] as num).toDouble();
    }
    return 0;
  }

  // Get damages by vendor
  Future<List<Map<String, dynamic>>> getDamagesByVendor(
    String vendorUid,
  ) async {
    Database db = await getDamageDB();
    return await db.query(
      T_damage,
      where: '$C_vendorUid = ?',
      whereArgs: [vendorUid],
      orderBy: '$C_date DESC',
    );
  }

  // Get damages by cloth SUID
  Future<List<Map<String, dynamic>>> getDamagesBySuid(String suid) async {
    Database db = await getDamageDB();
    return await db.query(
      T_damage,
      where: '$C_suid = ?',
      whereArgs: [suid],
      orderBy: '$C_date DESC',
    );
  }

  // Sync old damage entries from pvendorlist damage table
  Future<int> syncOldDamageEntries(
    List<Map<String, dynamic>> oldEntries,
  ) async {
    Database db = await getDamageDB();
    Vender venderDB = Vender.getInstance;
    PurchasingVendorList vendorListDB = PurchasingVendorList.getInstance();
    int synced = 0;

    for (var entry in oldEntries) {
      String invoiceId = entry['invoiceId']?.toString() ?? '';
      String itemName = entry['itemName']?.toString() ?? '';

      // Check if already synced (avoid duplicates)
      List<Map<String, dynamic>> existing = await db.query(
        T_damage,
        where: '$C_suid = ? AND $C_clothName = ?',
        whereArgs: [invoiceId, itemName],
      );

      if (existing.isEmpty) {
        int thaan = (entry['thaan'] as num?)?.toInt() ?? 1;
        double meter = (entry['meter'] as num?)?.toDouble() ?? 0;
        double total = (entry['total'] as num?)?.toDouble() ?? 0;
        String itemDesc = entry['itemDescription']?.toString() ?? '';
        String returnDate =
            entry['returnDate']?.toString() ?? DateTime.now().toIso8601String();
        int itemId = (entry['itemId'] as num?)?.toInt() ?? 0;

        // Try to get grey vendor name from finished goods item
        String greyVendorName = 'Unknown Vendor';
        String vendorUid = '';

        if (itemId > 0) {
          Map<String, dynamic>? finishedItem = await vendorListDB
              .getFinishedGoodsById(itemId);
          if (finishedItem != null) {
            vendorUid = finishedItem['vendorUid']?.toString() ?? '';
            if (vendorUid.isNotEmpty) {
              Map<String, dynamic>? vendor = await venderDB.getVenderByUid(
                vendorUid,
              );
              if (vendor != null) {
                greyVendorName = vendor['name']?.toString() ?? 'Unknown Vendor';
              }
            }
          }
        }

        int res = await db.insert(T_damage, {
          C_clothName: itemName,
          C_vendorName: greyVendorName,
          C_vendorUid: vendorUid,
          C_suid: invoiceId,
          C_description: itemDesc.isNotEmpty
              ? '$itemDesc (${thaan}T x ${meter}m)'
              : 'Sale Return: Invoice $invoiceId (${thaan}T x ${meter}m)',
          C_meter: thaan * meter,
          C_value: total,
          C_date: returnDate,
        });

        if (res > 0) synced++;
      }
    }

    return synced;
  }

  // Drop all tables - delete database file
  Future<void> dropAllTables() async {
    try {
      Directory dirPath = await getApplicationDocumentsDirectory();
      String path = join(dirPath.path, "damage.db");
      File dbFile = File(path);
      if (await dbFile.exists()) {
        if (_damageDB != null) {
          await _damageDB!.close();
          _damageDB = null;
        }
        await dbFile.delete();
      }
    } catch (e) {
      print('Error dropping damage tables: $e');
    }
  }
}
