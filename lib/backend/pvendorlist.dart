import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class PurchasingVendorList {
  PurchasingVendorList._();
  static final PurchasingVendorList _getInstance = PurchasingVendorList._();
  static PurchasingVendorList getInstance() => _getInstance;

  String T_purchasingvendorlist = 'purchasingvendorlist';
  String C_id = 'id';
  String C_uid = 'uid';
  String C_name = 'name';
  String C_Price = 'price';
  String C_suid = 'suid';
  String C_type = 'type';
  String C_Condition = 'condition';
  String C_meter = 'meter';
  String C_total = 'total';
  String C_datetime = 'datetime';

  Database? _myPurchasingVendorList;
  String? _currentUid;

  Future<Database> getPurchasingVendorListDB(String uid) async {
    if (_myPurchasingVendorList == null || _currentUid != uid) {
      _currentUid = uid;
      _myPurchasingVendorList = await openPurchasingVendorListDB(uid);
    }
    // Always ensure table name is set for current uid
    T_purchasingvendorlist = 'purchasingvendorlist_$uid';
    return _myPurchasingVendorList!;
  }

  openPurchasingVendorListDB(String uid) async {
    // Windows/Linux initialization logic
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "purchasingvendorlist.db");

    Database db = await openDatabase(path, version: 1);

    // Ensure table name is set before creating table
    T_purchasingvendorlist = 'purchasingvendorlist_$uid';

    await db.execute(
      "CREATE TABLE IF NOT EXISTS $T_purchasingvendorlist ("
      "id INTEGER PRIMARY KEY AUTOINCREMENT, "
      "$C_Condition TEXT, "
      "$C_Price TEXT, "
      "$C_meter TEXT, "
      "$C_type TEXT, "
      "$C_name TEXT, "
      "$C_uid TEXT, "
      "$C_suid TEXT, "
      "$C_total TEXT, "
      "$C_datetime TEXT, "
      "ptrack TEXT"
      ")",
    );

    return db;
  }

  Future<String> getNextSUID(String uid) async {
    Database db = await getPurchasingVendorListDB(uid);
    List<Map<String, dynamic>> result = await db.rawQuery(
      'SELECT MAX(CAST($C_suid AS INTEGER)) as max_suid FROM $T_purchasingvendorlist',
    );

    int nextSUID = 1;
    if (result.isNotEmpty && result[0]['max_suid'] != null) {
      nextSUID = (result[0]['max_suid'] as int) + 1;
    }
    return nextSUID.toString().padLeft(8, '0');
  }

  Future<Map<String, dynamic>> addStock({
    required String uid,
    required String name,
    required String price,
    required String meter,
    required String type,
    required String condition,
    required String datetime,
    String? ptrack,
  }) async {
    Database db = await getPurchasingVendorListDB(uid);
    String suid = await getNextSUID(uid);

    int res = await db.insert(T_purchasingvendorlist, {
      C_uid: uid,
      C_name: name,
      C_Price: price,
      C_meter: meter,
      C_type: type,
      C_Condition: condition,
      C_suid: suid,
      C_total: (double.parse(price) * double.parse(meter)).toString(),
      C_datetime: datetime,
      'ptrack': ptrack ?? suid,
    });
    return {'success': res > 0, 'suid': suid};
  }

  Future<List<Map<String, dynamic>>> getStockList(String uid) async {
    Database db = await getPurchasingVendorListDB(uid);
    // Only return grey entries (not dying entries)
    return await db.query(
      T_purchasingvendorlist,
      where: "LOWER($C_Condition) = 'grey'",
    );
  }

  // Dying Entry Methods - using same table with condition='dying'
  Future<Map<String, dynamic>> addDyingEntry({
    required String uid,
    required String suid,
    required String type,
    required String condition,
    required String dyingVendorName,
    required String dyingVendorUid,
    required double meter,
    required double dyingPricePerMeter,
    required double greyCost,
    required double dyingCost,
    required double totalPrice,
    required String datetime,
    String? ptrack,
  }) async {
    Database db = await getPurchasingVendorListDB(uid);

    int res = await db.insert(T_purchasingvendorlist, {
      C_Condition: condition,
      C_name: dyingVendorName,
      C_uid: dyingVendorUid,
      C_Price: dyingPricePerMeter.toString(),
      C_meter: meter.toString(),
      C_type: type,
      C_suid: suid,
      C_total: totalPrice.toString(),
      C_datetime: datetime,
      'ptrack': ptrack ?? '',
    });
    return {'success': res > 0, 'entryId': res};
  }

  Future<List<Map<String, dynamic>>> getDyingEntries(
    String uid,
    String suid,
  ) async {
    Database db = await getPurchasingVendorListDB(uid);
    // Get all process entries (dying, kari, print, shrink) for this SUID
    List<Map<String, dynamic>> results = await db.query(
      T_purchasingvendorlist,
      where:
          "LOWER($C_Condition) IN ('dying', 'kari', 'print', 'shrink') AND $C_suid = ?",
      whereArgs: [suid],
    );

    // Get original grey entry to calculate greyCost/dyingCost
    List<Map<String, dynamic>> greyEntry = await db.query(
      T_purchasingvendorlist,
      where: "LOWER($C_Condition) = 'grey' AND $C_suid = ?",
      whereArgs: [suid],
    );

    double greyPricePerMeter = 0;
    if (greyEntry.isNotEmpty) {
      double greyPrice =
          double.tryParse(greyEntry[0][C_Price]?.toString() ?? '0') ?? 0;
      double greyMeter =
          double.tryParse(greyEntry[0][C_meter]?.toString() ?? '0') ?? 0;
      if (greyMeter > 0) greyPricePerMeter = greyPrice / greyMeter;
    }

    // Transform results to match expected format
    return results.map((row) {
      double meter = double.tryParse(row[C_meter]?.toString() ?? '0') ?? 0;
      double pricePerMeter =
          double.tryParse(row[C_Price]?.toString() ?? '0') ?? 0;
      double greyCost = greyPricePerMeter * meter;
      double processCost = pricePerMeter * meter;
      double totalPrice = double.tryParse(row[C_total]?.toString() ?? '0') ?? 0;
      String condition = row[C_Condition]?.toString() ?? '';

      return {
        'entryId': row[C_id],
        'suid': row[C_suid],
        'type': row[C_type],
        'condition': condition,
        'dyingVendorName': row[C_name],
        'dyingVendorUid': row[C_uid],
        'meter': meter,
        'dyingPricePerMeter': pricePerMeter,
        'greyCost': greyCost,
        'dyingCost': processCost,
        'totalPrice': totalPrice,
        'datetime': row[C_datetime],
        'ptrack': row['ptrack'] ?? '',
      };
    }).toList();
  }

  // Get child entries for a given parent entry by checking type field for parentId
  Future<List<Map<String, dynamic>>> getChildEntries(
    String uid,
    String suid,
    int parentEntryId,
  ) async {
    Database db = await getPurchasingVendorListDB(uid);
    List<Map<String, dynamic>> results = await db.query(
      T_purchasingvendorlist,
      where: "$C_suid = ? AND $C_type LIKE ?",
      whereArgs: [suid, '%|$parentEntryId'],
    );
    return results;
  }

  // Generate next ptrack for child entry based on parent's ptrack
  Future<String> getNextPtrack(
    String uid,
    String suid,
    String parentPtrack,
  ) async {
    Database db = await getPurchasingVendorListDB(uid);

    // Find all entries with ptrack starting with parentPtrack
    List<Map<String, dynamic>> results = await db.rawQuery(
      "SELECT ptrack FROM $T_purchasingvendorlist WHERE $C_suid = ? AND ptrack LIKE ? ORDER BY ptrack DESC",
      [suid, '$parentPtrack%'],
    );

    if (results.isEmpty || parentPtrack.isEmpty) {
      return '${parentPtrack}A';
    }

    // Find the highest letter at the next level
    String lastPtrack = '';
    int parentLen = parentPtrack.length;

    for (var row in results) {
      String ptrack = row['ptrack']?.toString() ?? '';
      if (ptrack.length == parentLen + 1) {
        if (ptrack.compareTo(lastPtrack) > 0) {
          lastPtrack = ptrack;
        }
      }
    }

    if (lastPtrack.isEmpty) {
      return '${parentPtrack}A';
    }

    // Increment the last letter
    String lastChar = lastPtrack.substring(lastPtrack.length - 1);
    String nextChar = String.fromCharCode(lastChar.codeUnitAt(0) + 1);
    return parentPtrack + nextChar;
  }

  Future<double> getRemainingMeter(String uid, String suid) async {
    Database db = await getPurchasingVendorListDB(uid);

    // Get original grey stock meter (case-insensitive)
    List<Map<String, dynamic>> greyResult = await db.query(
      T_purchasingvendorlist,
      where: "LOWER($C_Condition) = 'grey' AND $C_suid = ?",
      whereArgs: [suid],
    );

    if (greyResult.isEmpty) return 0;

    double originalMeter =
        double.tryParse(greyResult[0][C_meter]?.toString() ?? '0') ?? 0;

    // Get sum of meters used in dying entries (same table, condition='dying')
    List<Map<String, dynamic>> dyingResult = await db.rawQuery(
      "SELECT SUM(CAST($C_meter AS REAL)) as used_meter FROM $T_purchasingvendorlist WHERE LOWER($C_Condition) = 'dying' AND $C_suid = ?",
      [suid],
    );

    double usedMeter = 0;
    if (dyingResult.isNotEmpty && dyingResult[0]['used_meter'] != null) {
      usedMeter = (dyingResult[0]['used_meter'] as num).toDouble();
    }

    return originalMeter - usedMeter;
  }

  // Delete entry by ID
  Future<bool> deleteEntry(String uid, int entryId) async {
    Database db = await getPurchasingVendorListDB(uid);
    int res = await db.delete(
      T_purchasingvendorlist,
      where: '$C_id = ?',
      whereArgs: [entryId],
    );
    return res > 0;
  }

  // Delete grey stock and all related entries by SUID
  Future<bool> deleteGreyStock(String uid, String suid) async {
    Database db = await getPurchasingVendorListDB(uid);
    int res = await db.delete(
      T_purchasingvendorlist,
      where: '$C_suid = ?',
      whereArgs: [suid],
    );
    return res > 0;
  }

  // Get count of entries for a specific SUID
  Future<int> getGreyStockEntryCount(String uid, String suid) async {
    Database db = await getPurchasingVendorListDB(uid);
    List<Map<String, dynamic>> result = await db.rawQuery(
      "SELECT COUNT(*) as count FROM $T_purchasingvendorlist WHERE $C_suid = ?",
      [suid],
    );
    if (result.isNotEmpty) {
      return (result[0]['count'] as num).toInt();
    }
    return 0;
  }

  // Update entry by ID
  Future<bool> updateEntry({
    required String uid,
    required int entryId,
    required String dyingVendorName,
    required String dyingVendorUid,
    required double meter,
    required double pricePerMeter,
    required double totalPrice,
    required String datetime,
  }) async {
    Database db = await getPurchasingVendorListDB(uid);
    int res = await db.update(
      T_purchasingvendorlist,
      {
        C_name: dyingVendorName,
        C_uid: dyingVendorUid,
        C_meter: meter.toString(),
        C_Price: pricePerMeter.toString(),
        C_total: totalPrice.toString(),
        C_datetime: datetime,
      },
      where: '$C_id = ?',
      whereArgs: [entryId],
    );
    return res > 0;
  }

  // Get processes for a specific dying entry (by parentId)
  Future<List<String>> getProcessesForEntry(
    String uid,
    String suid,
    int parentEntryId,
  ) async {
    Database db = await getPurchasingVendorListDB(uid);
    List<Map<String, dynamic>> results = await db.query(
      T_purchasingvendorlist,
      where: "$C_suid = ? AND $C_type LIKE ?",
      whereArgs: [suid, '%|$parentEntryId'],
    );

    return results
        .map((row) => (row[C_Condition]?.toString() ?? '').toLowerCase())
        .toList();
  }

  // Reset all data - drop database file
  Future<void> dropAllTables() async {
    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "purchasingvendorlist.db");
    File dbFile = File(path);
    if (await dbFile.exists()) {
      if (_myPurchasingVendorList != null) {
        await _myPurchasingVendorList!.close();
        _myPurchasingVendorList = null;
        _currentUid = null;
      }
      await dbFile.delete();
    }
  }

  // Delete all entries for a specific vendor (cascade delete)
  Future<bool> deleteAllVendorData(String vendorUid) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      // Delete all finished goods for this vendor
      await _ensureFinishedGoodsTable(db);
      await db.delete(
        T_finishedgoods,
        where: 'vendorUid = ?',
        whereArgs: [vendorUid],
      );
      // Delete all entries from the vendor's table
      await db.delete(T_purchasingvendorlist);
      return true;
    } catch (e) {
      return false;
    }
  }

  // Get count of entries for a vendor (for warning message)
  Future<int> getVendorEntryCount(String vendorUid) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM $T_purchasingvendorlist',
      );
      return result.isNotEmpty ? (result[0]['count'] as int? ?? 0) : 0;
    } catch (e) {
      return 0;
    }
  }

  // ==================== FINISHED GOODS TABLE ====================
  String T_finishedgoods = 'finishedgoods';

  Future<void> _ensureFinishedGoodsTable(Database db) async {
    await db.execute(
      "CREATE TABLE IF NOT EXISTS $T_finishedgoods ("
      "id INTEGER PRIMARY KEY AUTOINCREMENT, "
      "vendorUid TEXT, "
      "suid TEXT, "
      "entryId INTEGER, "
      "name TEXT, "
      "description TEXT, "
      "totalMeter REAL, "
      "totalPrice REAL, "
      "perMeter REAL, "
      "datetime TEXT"
      ")",
    );
  }

  // Add finished goods entry
  Future<Map<String, dynamic>> addFinishedGoods({
    required String vendorUid,
    required String suid,
    required int entryId,
    required String name,
    required String description,
    required double totalMeter,
    required double totalPrice,
    required double perMeter,
    required String datetime,
  }) async {
    Database db = await getPurchasingVendorListDB(vendorUid);
    await _ensureFinishedGoodsTable(db);

    int res = await db.insert(T_finishedgoods, {
      'vendorUid': vendorUid,
      'suid': suid,
      'entryId': entryId,
      'name': name,
      'description': description,
      'totalMeter': totalMeter,
      'totalPrice': totalPrice,
      'perMeter': perMeter,
      'datetime': datetime,
    });

    return {'success': res > 0, 'id': res};
  }

  // Update finished goods entry by entryId
  Future<bool> updateFinishedGoods({
    required String vendorUid,
    required int entryId,
    required String description,
    required double totalMeter,
    required double totalPrice,
    required double perMeter,
    required String datetime,
  }) async {
    Database db = await getPurchasingVendorListDB(vendorUid);
    await _ensureFinishedGoodsTable(db);

    int res = await db.update(
      T_finishedgoods,
      {
        'description': description,
        'totalMeter': totalMeter,
        'totalPrice': totalPrice,
        'perMeter': perMeter,
        'datetime': datetime,
      },
      where: 'entryId = ?',
      whereArgs: [entryId],
    );
    return res > 0;
  }

  // Update finished goods entry by id (primary key)
  Future<bool> updateFinishedGoodsById({
    required int id,
    required double totalMeter,
  }) async {
    try {
      // Windows/Linux initialization
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }

      Directory dirPath = await getApplicationDocumentsDirectory();
      String dbPath = join(dirPath.path, "purchasingvendorlist.db");
      Database db = await openDatabase(dbPath);
      await _ensureFinishedGoodsTable(db);

      int res = await db.update(
        T_finishedgoods,
        {'totalMeter': totalMeter},
        where: 'id = ?',
        whereArgs: [id],
      );
      return res > 0;
    } catch (e) {
      print('Error updating finished goods by id: $e');
      return false;
    }
  }

  // Delete finished goods entry by entryId
  Future<bool> deleteFinishedGoods(String vendorUid, int entryId) async {
    Database db = await getPurchasingVendorListDB(vendorUid);
    await _ensureFinishedGoodsTable(db);

    int res = await db.delete(
      T_finishedgoods,
      where: 'entryId = ?',
      whereArgs: [entryId],
    );
    return res > 0;
  }

  // Delete all finished goods for a vendor
  Future<bool> deleteAllFinishedGoods(String vendorUid) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensureFinishedGoodsTable(db);
      await db.delete(
        T_finishedgoods,
        where: 'vendorUid = ?',
        whereArgs: [vendorUid],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  // Delete finished goods by SUID (when grey stock is deleted)
  Future<bool> deleteFinishedGoodsBySuid(String vendorUid, String suid) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensureFinishedGoodsTable(db);
      await db.delete(T_finishedgoods, where: 'suid = ?', whereArgs: [suid]);
      return true;
    } catch (e) {
      return false;
    }
  }

  // Get all finished goods for a vendor
  Future<List<Map<String, dynamic>>> getFinishedGoods(String vendorUid) async {
    Database db = await getPurchasingVendorListDB(vendorUid);
    await _ensureFinishedGoodsTable(db);

    List<Map<String, dynamic>> results = await db.query(
      T_finishedgoods,
      where: 'vendorUid = ?',
      whereArgs: [vendorUid],
      orderBy: 'datetime DESC',
    );
    return results;
  }

  // Get all finished goods across all vendors
  Future<List<Map<String, dynamic>>> getAllFinishedGoods() async {
    // Windows/Linux initialization
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String dbPath = join(dirPath.path, "purchasingvendorlist.db");

    Database db = await openDatabase(dbPath);
    await _ensureFinishedGoodsTable(db);

    List<Map<String, dynamic>> results = await db.query(
      T_finishedgoods,
      orderBy: 'datetime DESC',
    );
    return results;
  }

  // Build description chain from parent entries
  Future<String> buildDescriptionChain(
    String vendorUid,
    String suid,
    String type,
  ) async {
    Database db = await getPurchasingVendorListDB(vendorUid);

    List<String> chain = [];

    // Parse the type to get parent chain (e.g., "ClothName|1|2|3")
    List<String> parts = type.split('|');
    String clothName = parts.isNotEmpty ? parts[0] : '';

    // Get all entries for this suid to find the chain
    List<Map<String, dynamic>> entries = await db.query(
      T_purchasingvendorlist,
      where: '$C_suid = ?',
      whereArgs: [suid],
    );

    // Create a map of entry ID to condition for quick lookup
    Map<int, String> entryConditions = {};
    for (var entry in entries) {
      int entryId = entry['id'] as int? ?? 0;
      String condition = (entry[C_Condition] ?? '').toString();
      entryConditions[entryId] = condition;
    }

    // Build chain by following parent IDs in order
    for (int i = 1; i < parts.length; i++) {
      int? parentId = int.tryParse(parts[i]);
      if (parentId != null && entryConditions.containsKey(parentId)) {
        String condition = entryConditions[parentId]!;
        if (condition.isNotEmpty && condition.toLowerCase() != 'grey') {
          // Capitalize first letter
          chain.add(
            condition[0].toUpperCase() + condition.substring(1).toLowerCase(),
          );
        }
      }
    }

    // Add cloth name at the end
    if (clothName.isNotEmpty) {
      chain.add(clothName);
    }

    return chain.join(' + ');
  }

  // ==================== DAMAGE TABLE ====================
  String T_damage = 'damage';

  Future<void> _ensureDamageTable(Database db) async {
    await db.execute(
      "CREATE TABLE IF NOT EXISTS $T_damage ("
      "id INTEGER PRIMARY KEY AUTOINCREMENT, "
      "saleId TEXT, "
      "invoiceId TEXT, "
      "itemId INTEGER, "
      "itemName TEXT, "
      "itemDescription TEXT, "
      "thaan INTEGER, "
      "meter REAL, "
      "rate REAL, "
      "total REAL, "
      "reason TEXT, "
      "returnDate TEXT"
      ")",
    );
  }

  // Add damage entry
  Future<bool> addDamageEntry({
    required String saleId,
    required String invoiceId,
    required int itemId,
    required String itemName,
    String itemDescription = '',
    required int thaan,
    required double meter,
    required double rate,
    required double total,
    required String reason,
  }) async {
    try {
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }

      Directory dirPath = await getApplicationDocumentsDirectory();
      String dbPath = join(dirPath.path, "purchasingvendorlist.db");
      Database db = await openDatabase(dbPath);
      await _ensureDamageTable(db);

      int res = await db.insert(T_damage, {
        'saleId': saleId,
        'invoiceId': invoiceId,
        'itemId': itemId,
        'itemName': itemName,
        'itemDescription': itemDescription,
        'thaan': thaan,
        'meter': meter,
        'rate': rate,
        'total': total,
        'reason': reason,
        'returnDate': DateTime.now().toIso8601String(),
      });
      return res > 0;
    } catch (e) {
      print('Error adding damage entry: $e');
      return false;
    }
  }

  // Get all damage entries
  Future<List<Map<String, dynamic>>> getAllDamageEntries() async {
    try {
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }

      Directory dirPath = await getApplicationDocumentsDirectory();
      String dbPath = join(dirPath.path, "purchasingvendorlist.db");
      Database db = await openDatabase(dbPath);
      await _ensureDamageTable(db);

      List<Map<String, dynamic>> results = await db.query(
        T_damage,
        orderBy: 'returnDate DESC',
      );
      return results.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting damage entries: $e');
      return [];
    }
  }

  // Add stock back to finished goods (for exchange returns)
  Future<bool> addStockToFinishedGoods({
    required int itemId,
    required double metersToAdd,
  }) async {
    try {
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }

      Directory dirPath = await getApplicationDocumentsDirectory();
      String dbPath = join(dirPath.path, "purchasingvendorlist.db");
      Database db = await openDatabase(dbPath);
      await _ensureFinishedGoodsTable(db);

      // Get current stock
      List<Map<String, dynamic>> results = await db.query(
        T_finishedgoods,
        where: 'id = ?',
        whereArgs: [itemId],
      );

      if (results.isNotEmpty) {
        double currentMeter =
            (results[0]['totalMeter'] as num?)?.toDouble() ?? 0;
        double newMeter = currentMeter + metersToAdd;

        int res = await db.update(
          T_finishedgoods,
          {'totalMeter': newMeter},
          where: 'id = ?',
          whereArgs: [itemId],
        );
        return res > 0;
      }
      return false;
    } catch (e) {
      print('Error adding stock to finished goods: $e');
      return false;
    }
  }

  // Delete damage entry
  Future<bool> deleteDamageEntry(int id) async {
    try {
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }

      Directory dirPath = await getApplicationDocumentsDirectory();
      String dbPath = join(dirPath.path, "purchasingvendorlist.db");
      Database db = await openDatabase(dbPath);
      await _ensureDamageTable(db);

      int res = await db.delete(T_damage, where: 'id = ?', whereArgs: [id]);
      return res > 0;
    } catch (e) {
      print('Error deleting damage entry: $e');
      return false;
    }
  }
}
