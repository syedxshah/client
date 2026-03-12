import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class SalesDB {
  static final T_sales = 'T_sales';
  static final C_id = 'id';
  static final C_saleId = 'saleId';
  static final C_invoiceId = 'invoiceId';
  static final C_customerId = 'customerId';
  static final C_customerName = 'customerName';
  static final C_phone = 'phone';
  static final C_itemName = 'itemName';
  static final C_itemDescription = 'itemDescription';
  static final C_itemId = 'itemId';
  static final C_thaan = 'thaan';
  static final C_meter = 'meter';
  static final C_rate = 'rate';
  static final C_total = 'total';
  static final C_paymentMethod = 'paymentMethod';
  static final C_cashAmount = 'cashAmount';
  static final C_creditAmount = 'creditAmount';
  static final C_date = 'date';

  SalesDB._();
  static final SalesDB getInstance = SalesDB._();

  Database? _salesDB;

  Future<Database> getSalesDB() async {
    _salesDB ??= await openSalesDB();
    return _salesDB!;
  }

  Future<Database> openSalesDB() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String dbPath = join(dirPath.path, "sales.db");

    return await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_sales ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_saleId TEXT UNIQUE, "
          "$C_invoiceId TEXT, "
          "$C_customerId TEXT, "
          "$C_customerName TEXT, "
          "$C_phone TEXT, "
          "$C_itemName TEXT, "
          "$C_itemDescription TEXT, "
          "$C_itemId INTEGER, "
          "$C_thaan INTEGER, "
          "$C_meter REAL, "
          "$C_rate REAL, "
          "$C_total REAL, "
          "$C_paymentMethod TEXT, "
          "$C_cashAmount REAL, "
          "$C_creditAmount REAL, "
          "$C_date TEXT"
          ")",
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE $T_sales ADD COLUMN $C_itemDescription TEXT",
          );
        }
      },
    );
  }

  // Add sale entry
  Future<bool> addSaleEntry({
    required String invoiceId,
    required String customerId,
    required String customerName,
    String phone = '',
    required String itemName,
    String itemDescription = '',
    required int itemId,
    required int thaan,
    required double meter,
    required double rate,
    required double total,
    required String paymentMethod,
    required double cashAmount,
    required double creditAmount,
  }) async {
    try {
      Database db = await getSalesDB();
      String saleId = 'SALE-${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(T_sales, {
        C_saleId: saleId,
        C_invoiceId: invoiceId,
        C_customerId: customerId,
        C_customerName: customerName,
        C_phone: phone,
        C_itemName: itemName,
        C_itemDescription: itemDescription,
        C_itemId: itemId,
        C_thaan: thaan,
        C_meter: meter,
        C_rate: rate,
        C_total: total,
        C_paymentMethod: paymentMethod,
        C_cashAmount: cashAmount,
        C_creditAmount: creditAmount,
        C_date: DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      print('Error adding sale entry: $e');
      return false;
    }
  }

  // Get all sales
  Future<List<Map<String, dynamic>>> getAllSales() async {
    try {
      Database db = await getSalesDB();
      List<Map<String, dynamic>> result = await db.query(
        T_sales,
        orderBy: '$C_date DESC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting sales: $e');
      return [];
    }
  }

  // Get sales by invoice
  Future<List<Map<String, dynamic>>> getSalesByInvoice(String invoiceId) async {
    try {
      Database db = await getSalesDB();
      List<Map<String, dynamic>> result = await db.query(
        T_sales,
        where: '$C_invoiceId = ?',
        whereArgs: [invoiceId],
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting sales by invoice: $e');
      return [];
    }
  }

  // Get total sales amount
  Future<double> getTotalSales() async {
    try {
      Database db = await getSalesDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_total) as total FROM $T_sales",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Get today's sales
  Future<double> getTodaySales() async {
    try {
      Database db = await getSalesDB();
      String today = DateTime.now().toIso8601String().substring(0, 10);
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_total) as total FROM $T_sales WHERE $C_date LIKE '$today%'",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Delete sale
  Future<bool> deleteSale(String saleId) async {
    try {
      Database db = await getSalesDB();
      await db.delete(T_sales, where: '$C_saleId = ?', whereArgs: [saleId]);
      return true;
    } catch (e) {
      return false;
    }
  }

  // Clear all sales
  Future<bool> clearAllSales() async {
    try {
      Database db = await getSalesDB();
      await db.delete(T_sales);
      return true;
    } catch (e) {
      print('Error clearing sales: $e');
      return false;
    }
  }

  // Delete all sales by customer ID
  Future<bool> deleteByCustomerId(String customerId) async {
    try {
      Database db = await getSalesDB();
      await db.delete(
        T_sales,
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  // Get all sales for a customer
  Future<List<Map<String, dynamic>>> getSalesByCustomerId(
    String customerId,
  ) async {
    try {
      Database db = await getSalesDB();
      return await db.query(
        T_sales,
        where: '$C_customerId = ?',
        whereArgs: [customerId],
        orderBy: '$C_date DESC',
      );
    } catch (e) {
      return [];
    }
  }

  // Get total sales by date range
  Future<double> getTotalSalesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      Database db = await getSalesDB();
      String start = startDate.toIso8601String().substring(0, 10);
      String end = endDate
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_total) as total FROM $T_sales WHERE $C_date >= ? AND $C_date < ?",
        [start, end],
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Drop all tables - delete database file
  Future<void> dropAllTables() async {
    try {
      Directory dirPath = await getApplicationDocumentsDirectory();
      String path = join(dirPath.path, "sales.db");
      File dbFile = File(path);
      if (await dbFile.exists()) {
        if (_salesDB != null) {
          await _salesDB!.close();
          _salesDB = null;
        }
        await dbFile.delete();
      }
    } catch (e) {
      print('Error dropping sales tables: $e');
    }
  }
}
