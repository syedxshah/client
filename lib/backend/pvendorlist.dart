import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:client/backend/bcash.dart';

// Helper to parse custom datetime format "yyyy-MM-dd hh:mm a"
DateTime? _parseCustomDateTime(String? dateStr) {
  if (dateStr == null || dateStr.isEmpty) return null;
  try {
    // Try ISO format first
    return DateTime.parse(dateStr);
  } catch (_) {
    // Try custom format "yyyy-MM-dd hh:mm a" (e.g., "2026-03-12 04:41 PM")
    try {
      final parts = dateStr.split(' ');
      if (parts.length >= 3) {
        final datePart = parts[0].split('-');
        final timePart = parts[1].split(':');
        final amPm = parts[2].toUpperCase();

        int year = int.parse(datePart[0]);
        int month = int.parse(datePart[1]);
        int day = int.parse(datePart[2]);
        int hour = int.parse(timePart[0]);
        int minute = int.parse(timePart[1]);

        // Convert to 24-hour format
        if (amPm == 'PM' && hour != 12) hour += 12;
        if (amPm == 'AM' && hour == 12) hour = 0;

        return DateTime(year, month, day, hour, minute);
      }
    } catch (_) {}
  }
  return null;
}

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
  String C_bilti = 'bilti'; // Transport/bilti khata cost

  Database? _myPurchasingVendorList;
  String? _currentUid;
  Database?
  _globalDb; // Shared database connection for non-uid-specific operations

  // Get a configured database connection (for operations that don't need uid-specific tables)
  Future<Database> _getConfiguredDb() async {
    if (_globalDb != null) return _globalDb!;

    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String dbPath = join(dirPath.path, "purchasingvendorlist.db");

    _globalDb = await openDatabase(
      dbPath,
      version: 1,
      singleInstance: true,
      onConfigure: (db) async {
        await db.execute('PRAGMA journal_mode=WAL');
        await db.execute('PRAGMA busy_timeout=30000');
      },
    );
    return _globalDb!;
  }

  Future<Database> getPurchasingVendorListDB(String uid) async {
    if (_myPurchasingVendorList == null || _currentUid != uid) {
      _currentUid = uid;
      _myPurchasingVendorList = await openPurchasingVendorListDB(uid);
    } else {
      // Even if db is open with same uid, ensure table exists
      // (handles cases where table was never created or deleted)
      T_purchasingvendorlist = 'purchasingvendorlist_$uid';
      await _ensureTableExists(_myPurchasingVendorList!, uid);
    }
    // Always ensure table name is set for current uid
    T_purchasingvendorlist = 'purchasingvendorlist_$uid';
    return _myPurchasingVendorList!;
  }

  // Ensure table exists for given uid
  Future<void> _ensureTableExists(Database db, String uid) async {
    String tableName = 'purchasingvendorlist_$uid';
    await db.execute(
      "CREATE TABLE IF NOT EXISTS $tableName ("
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
      "$C_bilti TEXT DEFAULT '0', "
      "ptrack TEXT, "
      "original_meter TEXT DEFAULT '0'"
      ")",
    );
    await _ensureBiltiColumn(db, tableName);
    await _ensureOriginalMeterColumn(db, tableName);
  }

  openPurchasingVendorListDB(String uid) async {
    // Windows/Linux initialization logic
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "purchasingvendorlist.db");

    Database db = await openDatabase(
      path,
      version: 1,
      singleInstance: true,
      onConfigure: (db) async {
        // Enable WAL mode for better concurrent access
        await db.execute('PRAGMA journal_mode=WAL');
        // Set busy timeout to 30 seconds to avoid "database is locked" errors
        await db.execute('PRAGMA busy_timeout=30000');
      },
    );

    // Ensure table name is set and table exists
    T_purchasingvendorlist = 'purchasingvendorlist_$uid';
    await _ensureTableExists(db, uid);

    return db;
  }

  // Ensure bilti column exists in existing tables
  Future<void> _ensureBiltiColumn(Database db, String tableName) async {
    try {
      List<Map<String, dynamic>> columns = await db.rawQuery(
        "PRAGMA table_info($tableName)",
      );
      bool hasBilti = columns.any((col) => col['name'] == C_bilti);
      if (!hasBilti) {
        await db.execute(
          "ALTER TABLE $tableName ADD COLUMN $C_bilti TEXT DEFAULT '0'",
        );
      }
    } catch (e) {
      // Column might already exist
    }
  }

  // Ensure original_meter column exists for shrink entries
  Future<void> _ensureOriginalMeterColumn(Database db, String tableName) async {
    try {
      List<Map<String, dynamic>> columns = await db.rawQuery(
        "PRAGMA table_info($tableName)",
      );
      bool hasOriginalMeter = columns.any(
        (col) => col['name'] == 'original_meter',
      );
      if (!hasOriginalMeter) {
        await db.execute(
          "ALTER TABLE $tableName ADD COLUMN original_meter TEXT DEFAULT '0'",
        );
      }
    } catch (e) {
      // Column might already exist
    }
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
    String bilti = '0', // Transport/bilti khata cost
  }) async {
    Database db = await getPurchasingVendorListDB(uid);
    String suid = await getNextSUID(uid);

    // Calculate total including bilti
    double clothTotal = double.parse(price) * double.parse(meter);
    double biltiAmount = double.tryParse(bilti) ?? 0;
    double grandTotal = clothTotal + biltiAmount;

    int res = await db.insert(T_purchasingvendorlist, {
      C_uid: uid,
      C_name: name,
      C_Price: price,
      C_meter: meter,
      C_type: type,
      C_Condition: condition,
      C_suid: suid,
      C_total: grandTotal.toString(),
      C_datetime: datetime,
      C_bilti: bilti,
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
      'original_meter': greyCost
          .toString(), // Store original meter for shrink entries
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
      String condition = row[C_Condition]?.toString() ?? '';

      // For shrink entries, use stored original_meter; otherwise calculate
      double greyCost;
      double dyingCost;
      if (condition.toLowerCase() == 'shrink') {
        greyCost =
            double.tryParse(row['original_meter']?.toString() ?? '0') ?? 0;
        // For shrink, use stored total (cumulative cost) not recalculated
        dyingCost = double.tryParse(row[C_total]?.toString() ?? '0') ?? 0;
      } else {
        greyCost = greyPricePerMeter * meter;
        dyingCost = pricePerMeter * meter;
      }
      double totalPrice = double.tryParse(row[C_total]?.toString() ?? '0') ?? 0;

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
        'dyingCost': dyingCost,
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

  /// Delete process entry (dying, kari, print, shrink) and auto-deduct expense
  /// referenceId is the ID used when adding the expense (e.g., DYING-entryId or PROCESS-vendorUid-suid-entryId)
  /// For shrink: also deletes associated packing expense, finished goods, and cut pieces
  Future<Map<String, dynamic>> deleteProcessEntryWithExpense({
    required String uid,
    required int entryId,
    String? referenceId,
  }) async {
    try {
      Database db = await getPurchasingVendorListDB(uid);

      // Get entry details before deletion
      List<Map<String, dynamic>> entries = await db.query(
        T_purchasingvendorlist,
        where: '$C_id = ?',
        whereArgs: [entryId],
      );

      if (entries.isEmpty) {
        return {'success': false, 'error': 'Entry not found'};
      }

      Map<String, dynamic> entry = entries.first;
      String condition = entry[C_Condition]?.toString().toLowerCase() ?? '';
      String suid = entry[C_suid]?.toString() ?? '';

      // Check if this is a process entry
      if (['dying', 'kari', 'print', 'shrink'].contains(condition)) {
        // Try to find and delete the expense record
        CashDB cashDB = CashDB.getInstance;

        // Try multiple reference ID patterns
        List<String> possibleRefs = [
          referenceId ?? '',
          'PROCESS-$uid-$suid-$entryId',
          'DYING-$entryId',
          '${condition.toUpperCase()}-$entryId',
        ];

        double deductedAmount = 0;
        for (String ref in possibleRefs) {
          if (ref.isEmpty) continue;
          double expenseAmount = await cashDB.getExpenseAmountByReference(ref);
          if (expenseAmount > 0) {
            await cashDB.deleteByReferenceId(ref);
            deductedAmount = expenseAmount;
            break;
          }
        }

        // For shrink entries: also delete packing expense, finished goods, cut pieces, and packed items
        if (condition == 'shrink') {
          await _ensureFinishedGoodsTable(db);
          await _ensurePackedTable(db);

          // Find finished goods linked to this shrink entry
          List<Map<String, dynamic>> finishedGoodsList = await db.query(
            T_finishedgoods,
            where: 'entryId = ?',
            whereArgs: [entryId],
          );

          for (var fg in finishedGoodsList) {
            int fgId = fg['id'] as int? ?? 0;

            // Delete packing expense
            String packingRef = 'PACKING-$uid-$suid-$fgId';
            double packingExpense = await cashDB.getExpenseAmountByReference(
              packingRef,
            );
            if (packingExpense > 0) {
              await cashDB.deleteByReferenceId(packingRef);
              deductedAmount += packingExpense;
            }

            // Delete cut pieces linked to this finished goods
            await _ensureCutPieceTable(db);
            await db.delete(
              T_cutpiece,
              where: 'finishedGoodsId = ?',
              whereArgs: [fgId],
            );
          }

          // Delete finished goods entries
          await db.delete(
            T_finishedgoods,
            where: 'entryId = ?',
            whereArgs: [entryId],
          );

          // Delete packed items and their packing expenses
          List<Map<String, dynamic>> packedItems = await db.query(
            T_packed,
            where: 'shrinkEntryId = ?',
            whereArgs: [entryId],
          );

          for (var packed in packedItems) {
            int packedId = packed['id'] as int? ?? 0;
            String packingRef = 'PACKING-$uid-$suid-PACKED-$packedId';
            double packingExpense = await cashDB.getExpenseAmountByReference(
              packingRef,
            );
            if (packingExpense > 0) {
              await cashDB.deleteByReferenceId(packingRef);
              deductedAmount += packingExpense;
            }
          }

          // Delete packed items
          await db.delete(
            T_packed,
            where: 'shrinkEntryId = ?',
            whereArgs: [entryId],
          );
        }

        // Delete the process entry
        int res = await db.delete(
          T_purchasingvendorlist,
          where: '$C_id = ?',
          whereArgs: [entryId],
        );

        return {
          'success': res > 0,
          'deductedAmount': deductedAmount,
          'processType': condition,
        };
      }

      // For non-process entries, just delete
      int res = await db.delete(
        T_purchasingvendorlist,
        where: '$C_id = ?',
        whereArgs: [entryId],
      );

      return {'success': res > 0, 'deductedAmount': 0};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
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
      if (_globalDb != null) {
        await _globalDb!.close();
        _globalDb = null;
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
      "packingCost REAL DEFAULT 0, "
      "datetime TEXT"
      ")",
    );
    // Ensure packingCost column exists for existing tables
    await _ensurePackingCostColumn(db);
  }

  Future<void> _ensurePackingCostColumn(Database db) async {
    try {
      List<Map<String, dynamic>> columns = await db.rawQuery(
        "PRAGMA table_info($T_finishedgoods)",
      );
      bool hasPackingCost = columns.any((col) => col['name'] == 'packingCost');
      if (!hasPackingCost) {
        await db.execute(
          "ALTER TABLE $T_finishedgoods ADD COLUMN packingCost REAL DEFAULT 0",
        );
      }
    } catch (e) {
      // Column might already exist
    }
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
    double packingCost = 0,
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
      'packingCost': packingCost,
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
    double packingCost = 0,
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
        'packingCost': packingCost,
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
      Database db = await _getConfiguredDb();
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
    Database db = await _getConfiguredDb();
    await _ensureFinishedGoodsTable(db);

    List<Map<String, dynamic>> results = await db.query(
      T_finishedgoods,
      orderBy: 'datetime DESC',
    );
    return results;
  }

  // Get finished goods item by ID
  Future<Map<String, dynamic>?> getFinishedGoodsById(int itemId) async {
    Database db = await _getConfiguredDb();
    await _ensureFinishedGoodsTable(db);

    List<Map<String, dynamic>> results = await db.query(
      T_finishedgoods,
      where: 'id = ?',
      whereArgs: [itemId],
    );

    if (results.isNotEmpty) {
      return Map<String, dynamic>.from(results.first);
    }
    return null;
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

  // ==================== PACKED ITEMS TABLE ====================
  // Items that have been packed but not yet sent to finished goods
  // Allows adding cut piece later before finalizing
  String T_packed = 'packeditems';

  Future<void> _ensurePackedTable(Database db) async {
    await db.execute(
      "CREATE TABLE IF NOT EXISTS $T_packed ("
      "id INTEGER PRIMARY KEY AUTOINCREMENT, "
      "vendorUid TEXT, "
      "suid TEXT, "
      "shrinkEntryId INTEGER, "
      "name TEXT, "
      "description TEXT, "
      "totalMeter REAL, "
      "totalPrice REAL, "
      "perMeter REAL, "
      "packingCost REAL DEFAULT 0, "
      "datetime TEXT"
      ")",
    );
  }

  // Add packed item (packing done, pending cut piece / finish)
  Future<Map<String, dynamic>> addPackedItem({
    required String vendorUid,
    required String suid,
    required int shrinkEntryId,
    required String name,
    required String description,
    required double totalMeter,
    required double totalPrice,
    required double perMeter,
    double packingCost = 0,
    required String datetime,
  }) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensurePackedTable(db);

      int res = await db.insert(T_packed, {
        'vendorUid': vendorUid,
        'suid': suid,
        'shrinkEntryId': shrinkEntryId,
        'name': name,
        'description': description,
        'totalMeter': totalMeter,
        'totalPrice': totalPrice,
        'perMeter': perMeter,
        'packingCost': packingCost,
        'datetime': datetime,
      });

      return {'success': res > 0, 'id': res};
    } catch (e) {
      print('Error adding packed item: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // Get packed items by vendor
  Future<List<Map<String, dynamic>>> getPackedItemsByVendor(
    String vendorUid,
  ) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensurePackedTable(db);

      List<Map<String, dynamic>> results = await db.query(
        T_packed,
        where: 'vendorUid = ?',
        whereArgs: [vendorUid],
        orderBy: 'datetime DESC',
      );
      return results.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting packed items: $e');
      return [];
    }
  }

  // Get packed items by suid
  Future<List<Map<String, dynamic>>> getPackedItemsBySuid(
    String vendorUid,
    String suid,
  ) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensurePackedTable(db);

      List<Map<String, dynamic>> results = await db.query(
        T_packed,
        where: 'vendorUid = ? AND suid = ?',
        whereArgs: [vendorUid, suid],
        orderBy: 'datetime DESC',
      );
      return results.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting packed items by suid: $e');
      return [];
    }
  }

  // Get packed item by id
  Future<Map<String, dynamic>?> getPackedItemById(
    String vendorUid,
    int id,
  ) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensurePackedTable(db);

      List<Map<String, dynamic>> results = await db.query(
        T_packed,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (results.isNotEmpty) {
        return Map<String, dynamic>.from(results.first);
      }
      return null;
    } catch (e) {
      print('Error getting packed item: $e');
      return null;
    }
  }

  // Delete packed item
  Future<bool> deletePackedItem(String vendorUid, int id) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensurePackedTable(db);

      int res = await db.delete(T_packed, where: 'id = ?', whereArgs: [id]);
      return res > 0;
    } catch (e) {
      print('Error deleting packed item: $e');
      return false;
    }
  }

  // Delete packed item by shrink entry id (when shrink is deleted)
  Future<bool> deletePackedItemByShrinkId(
    String vendorUid,
    int shrinkEntryId,
  ) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensurePackedTable(db);

      // First get the packed items to delete packing expense
      List<Map<String, dynamic>> packedItems = await db.query(
        T_packed,
        where: 'shrinkEntryId = ?',
        whereArgs: [shrinkEntryId],
      );

      CashDB cashDB = CashDB.getInstance;
      for (var item in packedItems) {
        int packedId = item['id'] as int? ?? 0;
        String suid = item['suid']?.toString() ?? '';
        String packingRef = 'PACKING-$vendorUid-$suid-PACKED-$packedId';
        double packingExpense = await cashDB.getExpenseAmountByReference(
          packingRef,
        );
        if (packingExpense > 0) {
          await cashDB.deleteByReferenceId(packingRef);
        }
      }

      int res = await db.delete(
        T_packed,
        where: 'shrinkEntryId = ?',
        whereArgs: [shrinkEntryId],
      );
      return res > 0;
    } catch (e) {
      print('Error deleting packed item by shrink id: $e');
      return false;
    }
  }

  // ==================== CUT PIECE TABLE ====================
  String T_cutpiece = 'cutpieces';

  Future<void> _ensureCutPieceTable(Database db) async {
    await db.execute(
      "CREATE TABLE IF NOT EXISTS $T_cutpiece ("
      "id INTEGER PRIMARY KEY AUTOINCREMENT, "
      "vendorUid TEXT, "
      "suid TEXT, "
      "finishedGoodsId INTEGER, "
      "name TEXT, "
      "description TEXT, "
      "meter REAL, "
      "totalPrice REAL, "
      "perMeter REAL, "
      "soldMeter REAL DEFAULT 0, "
      "datetime TEXT"
      ")",
    );
  }

  // Add cut piece entry
  Future<Map<String, dynamic>> addCutPiece({
    required String vendorUid,
    required String suid,
    required int finishedGoodsId,
    required String name,
    required String description,
    required double meter,
    required double totalPrice,
    required double perMeter,
    required String datetime,
  }) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensureCutPieceTable(db);

      int res = await db.insert(T_cutpiece, {
        'vendorUid': vendorUid,
        'suid': suid,
        'finishedGoodsId': finishedGoodsId,
        'name': name,
        'description': description,
        'meter': meter,
        'totalPrice': totalPrice,
        'perMeter': perMeter,
        'soldMeter': 0,
        'datetime': datetime,
      });

      return {'success': res > 0, 'id': res};
    } catch (e) {
      print('Error adding cut piece: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // Get all cut pieces (across all vendors)
  Future<List<Map<String, dynamic>>> getAllCutPieces() async {
    try {
      Database db = await _getConfiguredDb();
      await _ensureCutPieceTable(db);

      // Get all vendor databases
      List<Map<String, dynamic>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'purchasingvendorlist_%'",
      );

      List<Map<String, dynamic>> allCutPieces = [];

      // Also check the config db for cut pieces
      try {
        List<Map<String, dynamic>> configCutPieces = await db.query(
          T_cutpiece,
          orderBy: 'datetime DESC',
        );
        allCutPieces.addAll(
          configCutPieces.map((e) => Map<String, dynamic>.from(e)),
        );
      } catch (e) {
        // Table might not exist in config db
      }

      return allCutPieces;
    } catch (e) {
      print('Error getting cut pieces: $e');
      return [];
    }
  }

  // Get cut pieces by vendor
  Future<List<Map<String, dynamic>>> getCutPiecesByVendor(
    String vendorUid,
  ) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensureCutPieceTable(db);

      List<Map<String, dynamic>> results = await db.query(
        T_cutpiece,
        where: 'vendorUid = ?',
        whereArgs: [vendorUid],
        orderBy: 'datetime DESC',
      );
      return results.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting cut pieces by vendor: $e');
      return [];
    }
  }

  // Get available cut pieces (meter > soldMeter)
  Future<List<Map<String, dynamic>>> getAvailableCutPieces() async {
    try {
      Database db = await _getConfiguredDb();
      await _ensureCutPieceTable(db);

      // Get all vendor databases
      List<Map<String, dynamic>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'purchasingvendorlist_%'",
      );

      List<Map<String, dynamic>> allCutPieces = [];
      Set<String> processedVendors = {};

      for (var table in tables) {
        String tableName = table['name'] as String;
        // Extract vendor uid from table name
        String vendorUid = tableName.replaceFirst('purchasingvendorlist_', '');
        if (processedVendors.contains(vendorUid)) continue;
        processedVendors.add(vendorUid);

        try {
          Database vendorDb = await getPurchasingVendorListDB(vendorUid);
          await _ensureCutPieceTable(vendorDb);

          List<Map<String, dynamic>> cutPieces = await vendorDb.rawQuery(
            "SELECT * FROM $T_cutpiece WHERE meter > soldMeter ORDER BY datetime DESC",
          );

          for (var piece in cutPieces) {
            Map<String, dynamic> pieceMap = Map<String, dynamic>.from(piece);
            double remaining = (pieceMap['meter'] as num?)?.toDouble() ?? 0;
            double sold = (pieceMap['soldMeter'] as num?)?.toDouble() ?? 0;
            pieceMap['availableMeter'] = remaining - sold;
            allCutPieces.add(pieceMap);
          }
        } catch (e) {
          // Skip if table doesn't exist
        }
      }

      return allCutPieces;
    } catch (e) {
      print('Error getting available cut pieces: $e');
      return [];
    }
  }

  // Update cut piece sold meter
  Future<bool> updateCutPieceSoldMeter({
    required String vendorUid,
    required int cutPieceId,
    required double soldMeter,
  }) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensureCutPieceTable(db);

      int res = await db.update(
        T_cutpiece,
        {'soldMeter': soldMeter},
        where: 'id = ?',
        whereArgs: [cutPieceId],
      );
      return res > 0;
    } catch (e) {
      print('Error updating cut piece sold meter: $e');
      return false;
    }
  }

  // Delete cut piece
  Future<bool> deleteCutPiece(String vendorUid, int cutPieceId) async {
    try {
      Database db = await getPurchasingVendorListDB(vendorUid);
      await _ensureCutPieceTable(db);

      int res = await db.delete(
        T_cutpiece,
        where: 'id = ?',
        whereArgs: [cutPieceId],
      );
      return res > 0;
    } catch (e) {
      print('Error deleting cut piece: $e');
      return false;
    }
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
      Database db = await _getConfiguredDb();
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
      Database db = await _getConfiguredDb();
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
      Database db = await _getConfiguredDb();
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
      Database db = await _getConfiguredDb();
      await _ensureDamageTable(db);

      int res = await db.delete(T_damage, where: 'id = ?', whereArgs: [id]);
      return res > 0;
    } catch (e) {
      print('Error deleting damage entry: $e');
      return false;
    }
  }

  // Delete damage entry by invoice and item name
  Future<bool> deleteDamageByInvoiceAndItem(
    String invoiceId,
    String itemName,
  ) async {
    try {
      Database db = await _getConfiguredDb();
      await _ensureDamageTable(db);

      int res = await db.delete(
        T_damage,
        where: 'invoiceId = ? AND itemName = ?',
        whereArgs: [invoiceId, itemName],
      );
      return res >= 0;
    } catch (e) {
      print('Error deleting damage entry: $e');
      return false;
    }
  }

  // Clear all damage entries
  Future<bool> clearAllDamageEntries() async {
    try {
      Database db = await _getConfiguredDb();
      await _ensureDamageTable(db);

      int res = await db.delete(T_damage);
      return res >= 0;
    } catch (e) {
      print('Error clearing damage entries: $e');
      return false;
    }
  }

  // Get total purchases across all vendors by date range
  Future<double> getTotalPurchasesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      Database db = await _getConfiguredDb();
      String start = startDate.toIso8601String().substring(0, 10);
      String end = endDate
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);

      // Get all table names that match purchasingvendorlist_*
      List<Map<String, dynamic>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'purchasingvendorlist_%'",
      );

      double totalPurchases = 0;
      for (var table in tables) {
        String tableName = table['name'] as String;
        try {
          List<Map<String, dynamic>> result = await db.rawQuery(
            "SELECT SUM(CAST($C_total AS REAL)) as total FROM $tableName WHERE LOWER($C_Condition) = 'grey' AND $C_datetime >= ? AND $C_datetime < ?",
            [start, end],
          );
          totalPurchases += (result[0]['total'] as num?)?.toDouble() ?? 0;
        } catch (e) {
          // Table might not have the expected columns, skip it
        }
      }
      return totalPurchases;
    } catch (e) {
      print('Error getting total purchases: $e');
      return 0;
    }
  }

  // Get total processing costs (dying/kari/print) across all vendors by date range
  // NOTE: Shrink is excluded because it doesn't add any cost - it only reduces meters
  Future<double> getTotalProcessingCostsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      Database db = await _getConfiguredDb();
      String start = startDate.toIso8601String().substring(0, 10);
      String end = endDate
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);

      // Get all table names that match purchasingvendorlist_*
      List<Map<String, dynamic>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'purchasingvendorlist_%'",
      );

      double totalProcessingCosts = 0;
      for (var table in tables) {
        String tableName = table['name'] as String;
        try {
          // For processing entries, the cost is stored as (price * meter) in the total field
          // But for dying/kari/print, the 'price' column stores the processing price per meter
          // and we need to calculate the processing cost only (not including grey cost)
          // NOTE: Shrink is EXCLUDED because shrink doesn't add any cost
          List<Map<String, dynamic>> result = await db.rawQuery(
            "SELECT SUM(CAST($C_Price AS REAL) * CAST($C_meter AS REAL)) as total FROM $tableName WHERE LOWER($C_Condition) IN ('dying', 'kari', 'print') AND $C_datetime >= ? AND $C_datetime < ?",
            [start, end],
          );
          totalProcessingCosts += (result[0]['total'] as num?)?.toDouble() ?? 0;
        } catch (e) {
          // Table might not have the expected columns, skip it
        }
      }
      return totalProcessingCosts;
    } catch (e) {
      print('Error getting total processing costs: $e');
      return 0;
    }
  }

  // Get all processing entries (dying/kari/print/shrink) as transaction-like list
  // NOTE: Shrink entries show ₹0 cost because shrink doesn't add any expense
  Future<List<Map<String, dynamic>>> getAllProcessingEntries() async {
    try {
      Database db = await _getConfiguredDb();

      // Get all table names that match purchasingvendorlist_*
      List<Map<String, dynamic>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'purchasingvendorlist_%'",
      );

      List<Map<String, dynamic>> allEntries = [];
      for (var table in tables) {
        String tableName = table['name'] as String;
        try {
          List<Map<String, dynamic>> entries = await db.rawQuery(
            "SELECT *, (CAST($C_Price AS REAL) * CAST($C_meter AS REAL)) as processingCost FROM $tableName WHERE LOWER($C_Condition) IN ('dying', 'kari', 'print', 'shrink') ORDER BY $C_datetime DESC",
          );
          for (var entry in entries) {
            String condition = (entry[C_Condition]?.toString() ?? '')
                .toLowerCase();
            String categoryName = condition == 'dying'
                ? 'Dying'
                : condition == 'kari'
                ? 'Kari'
                : condition == 'print'
                ? 'Print'
                : condition == 'shrink'
                ? 'Shrink'
                : 'Processing';

            // Parse custom datetime format
            DateTime parsedDate =
                _parseCustomDateTime(entry[C_datetime]?.toString()) ??
                DateTime.now();

            // Shrink has ₹0 cost - it doesn't add any expense
            double amount = condition == 'shrink'
                ? 0
                : (entry['processingCost'] as num?)?.toDouble() ?? 0;

            allEntries.add({
              'transactionId': 'PROC-${entry[C_id]}',
              'type': 'expense',
              'source': 'processing',
              'referenceId': entry[C_suid] ?? '',
              'customerName': entry[C_name] ?? '',
              'amount': amount,
              'description': condition == 'shrink'
                  ? 'Shrink: ${entry[C_type]} ${entry[C_meter]}m (${entry[C_Price]}% shrink)'
                  : '$categoryName: ${entry[C_type]} ${entry[C_meter]}m @ ${entry[C_Price]}/m',
              'category': categoryName,
              'date': parsedDate.toIso8601String(),
            });
          }
        } catch (e) {
          // Table might not have the expected columns, skip it
        }
      }

      // Sort by date descending
      allEntries.sort((a, b) {
        DateTime dateA =
            DateTime.tryParse(a['date'].toString()) ?? DateTime.now();
        DateTime dateB =
            DateTime.tryParse(b['date'].toString()) ?? DateTime.now();
        return dateB.compareTo(dateA);
      });

      return allEntries;
    } catch (e) {
      print('Error getting processing entries: $e');
      return [];
    }
  }

  // Get total processing costs (all time)
  // NOTE: Shrink is excluded because it doesn't add any cost
  Future<double> getTotalProcessingCosts() async {
    try {
      Database db = await _getConfiguredDb();

      List<Map<String, dynamic>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name LIKE 'purchasingvendorlist_%'",
      );

      double totalProcessingCosts = 0;
      for (var table in tables) {
        String tableName = table['name'] as String;
        try {
          List<Map<String, dynamic>> result = await db.rawQuery(
            "SELECT SUM(CAST($C_Price AS REAL) * CAST($C_meter AS REAL)) as total FROM $tableName WHERE LOWER($C_Condition) IN ('dying', 'kari', 'print')",
          );
          totalProcessingCosts += (result[0]['total'] as num?)?.toDouble() ?? 0;
        } catch (e) {
          // Skip
        }
      }
      return totalProcessingCosts;
    } catch (e) {
      return 0;
    }
  }
}
