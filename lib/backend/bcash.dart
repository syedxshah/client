import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class CashDB {
  static final T_cash = 'T_cash';
  static final C_id = 'id';
  static final C_transactionId = 'transactionId';
  static final C_type = 'type'; // 'income' or 'expense'
  static final C_source = 'source'; // 'sale' or 'purchase'
  static final C_referenceId = 'referenceId'; // invoice ID
  static final C_customerName = 'customerName';
  static final C_amount = 'amount';
  static final C_description = 'description';
  static final C_category = 'category';
  static final C_date = 'date';

  CashDB._();
  static final CashDB getInstance = CashDB._();

  Database? _cashDB;

  Future<Database> getCashDB() async {
    _cashDB ??= await openCashDB();
    return _cashDB!;
  }

  Future<Database> openCashDB() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "cash.db");

    return await openDatabase(
      path,
      version: 1,
      singleInstance: true,
      onConfigure: (db) async {
        // Enable WAL mode for better concurrent access
        await db.execute('PRAGMA journal_mode=WAL');
        // Set busy timeout to 30 seconds to avoid "database is locked" errors
        await db.execute('PRAGMA busy_timeout=30000');
      },
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_cash ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_transactionId TEXT UNIQUE, "
          "$C_type TEXT, "
          "$C_source TEXT, "
          "$C_referenceId TEXT, "
          "$C_customerName TEXT, "
          "$C_amount REAL, "
          "$C_description TEXT, "
          "$C_category TEXT, "
          "$C_date TEXT"
          ")",
        );
      },
    );
  }

  // Add cash transaction
  Future<bool> addCashTransaction({
    required String type,
    required String source,
    required String referenceId,
    required String customerName,
    required double amount,
    required String description,
    String category = 'General',
  }) async {
    try {
      Database db = await getCashDB();
      String transactionId = 'CSH-${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(T_cash, {
        C_transactionId: transactionId,
        C_type: type,
        C_source: source,
        C_referenceId: referenceId,
        C_customerName: customerName,
        C_amount: amount,
        C_description: description,
        C_category: category,
        C_date: DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      print('Error adding cash transaction: $e');
      return false;
    }
  }

  // Get all cash transactions
  Future<List<Map<String, dynamic>>> getAllCashTransactions() async {
    try {
      Database db = await getCashDB();
      List<Map<String, dynamic>> result = await db.query(
        T_cash,
        orderBy: '$C_date DESC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting cash transactions: $e');
      return [];
    }
  }

  // Get total income
  Future<double> getTotalIncome() async {
    try {
      Database db = await getCashDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_amount) as total FROM $T_cash WHERE $C_type = 'income'",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Get total expense
  // Excludes purchase-related expenses (source='purchase' or source='vendor_payment')
  // since purchases are tracked separately in purchasingvendorlist
  Future<double> getTotalExpense() async {
    try {
      Database db = await getCashDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_amount) as total FROM $T_cash WHERE $C_type = 'expense' AND $C_source != 'purchase' AND $C_source != 'vendor_payment'",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Delete cash transaction
  Future<bool> deleteCashTransaction(String transactionId) async {
    try {
      Database db = await getCashDB();
      await db.delete(
        T_cash,
        where: '$C_transactionId = ?',
        whereArgs: [transactionId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  // Clear all cash transactions
  Future<bool> clearAllCashTransactions() async {
    try {
      Database db = await getCashDB();
      await db.delete(T_cash);
      return true;
    } catch (e) {
      print('Error clearing cash transactions: $e');
      return false;
    }
  }

  // Delete cash transactions by reference ID
  Future<bool> deleteByReferenceId(String referenceId) async {
    try {
      Database db = await getCashDB();
      await db.delete(
        T_cash,
        where: '$C_referenceId = ?',
        whereArgs: [referenceId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  // Delete all cash transactions by customer name
  Future<bool> deleteByCustomerName(String customerName) async {
    try {
      Database db = await getCashDB();
      await db.delete(
        T_cash,
        where: '$C_customerName = ?',
        whereArgs: [customerName],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  // Get expense amount by reference ID (for auto-deduct)
  Future<double> getExpenseAmountByReference(String referenceId) async {
    try {
      Database db = await getCashDB();
      List<Map<String, dynamic>> result = await db.query(
        T_cash,
        where: "$C_referenceId = ? AND $C_type = 'expense'",
        whereArgs: [referenceId],
      );
      if (result.isNotEmpty) {
        return (result.first[C_amount] as num?)?.toDouble() ?? 0;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  // Get total income by date range
  Future<double> getTotalIncomeByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      Database db = await getCashDB();
      String start = startDate.toIso8601String().substring(0, 10);
      String end = endDate
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_amount) as total FROM $T_cash WHERE $C_type = 'income' AND $C_date >= ? AND $C_date < ?",
        [start, end],
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Get total expense by date range
  // Excludes purchase-related expenses (source='purchase' or source='vendor_payment')
  // since purchases are tracked separately in purchasingvendorlist
  Future<double> getTotalExpenseByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      Database db = await getCashDB();
      String start = startDate.toIso8601String().substring(0, 10);
      String end = endDate
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_amount) as total FROM $T_cash WHERE $C_type = 'expense' AND $C_source != 'purchase' AND $C_source != 'vendor_payment' AND $C_date >= ? AND $C_date < ?",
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
      String path = join(dirPath.path, "cash.db");
      File dbFile = File(path);
      if (await dbFile.exists()) {
        if (_cashDB != null) {
          await _cashDB!.close();
          _cashDB = null;
        }
        await dbFile.delete();
      }
    } catch (e) {
      print('Error dropping cash tables: $e');
    }
  }
}
