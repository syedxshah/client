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
  Future<double> getTotalExpense() async {
    try {
      Database db = await getCashDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_amount) as total FROM $T_cash WHERE $C_type = 'expense'",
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
}
