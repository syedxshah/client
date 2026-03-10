import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class CreditDB {
  static final T_credit = 'T_credit';
  static final C_id = 'id';
  static final C_creditId = 'creditId';
  static final C_type =
      'type'; // 'receivable' (customer owes us) or 'payable' (we owe vendor)
  static final C_source = 'source'; // 'sale' or 'purchase'
  static final C_referenceId = 'referenceId'; // invoice ID
  static final C_customerName = 'customerName';
  static final C_phone = 'phone';
  static final C_totalAmount = 'totalAmount';
  static final C_paidAmount = 'paidAmount';
  static final C_description = 'description';
  static final C_dueDate = 'dueDate';
  static final C_status = 'status'; // 'pending' or 'paid'
  static final C_date = 'date';

  CreditDB._();
  static final CreditDB getInstance = CreditDB._();

  Database? _creditDB;

  Future<Database> getCreditDB() async {
    _creditDB ??= await openCreditDB();
    return _creditDB!;
  }

  Future<Database> openCreditDB() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "credit.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_credit ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_creditId TEXT UNIQUE, "
          "$C_type TEXT, "
          "$C_source TEXT, "
          "$C_referenceId TEXT, "
          "$C_customerName TEXT, "
          "$C_phone TEXT, "
          "$C_totalAmount REAL, "
          "$C_paidAmount REAL DEFAULT 0, "
          "$C_description TEXT, "
          "$C_dueDate TEXT, "
          "$C_status TEXT DEFAULT 'pending', "
          "$C_date TEXT"
          ")",
        );
      },
    );
  }

  // Add credit entry
  Future<bool> addCreditEntry({
    required String type,
    required String source,
    required String referenceId,
    required String customerName,
    String phone = '',
    required double totalAmount,
    required String description,
    DateTime? dueDate,
  }) async {
    try {
      Database db = await getCreditDB();
      String creditId = 'CR-${DateTime.now().millisecondsSinceEpoch}';
      DateTime due = dueDate ?? DateTime.now().add(const Duration(days: 30));

      await db.insert(T_credit, {
        C_creditId: creditId,
        C_type: type,
        C_source: source,
        C_referenceId: referenceId,
        C_customerName: customerName,
        C_phone: phone,
        C_totalAmount: totalAmount,
        C_paidAmount: 0,
        C_description: description,
        C_dueDate: due.toIso8601String(),
        C_status: 'pending',
        C_date: DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      print('Error adding credit entry: $e');
      return false;
    }
  }

  // Record payment against credit
  Future<bool> recordPayment(String creditId, double amount) async {
    try {
      Database db = await getCreditDB();

      // Get current credit info
      List<Map<String, dynamic>> result = await db.query(
        T_credit,
        where: '$C_creditId = ?',
        whereArgs: [creditId],
      );

      if (result.isEmpty) return false;

      double currentPaid = (result[0][C_paidAmount] as num).toDouble();
      double totalAmount = (result[0][C_totalAmount] as num).toDouble();
      double newPaid = currentPaid + amount;
      String newStatus = newPaid >= totalAmount ? 'paid' : 'pending';

      await db.update(
        T_credit,
        {C_paidAmount: newPaid, C_status: newStatus},
        where: '$C_creditId = ?',
        whereArgs: [creditId],
      );
      return true;
    } catch (e) {
      print('Error recording payment: $e');
      return false;
    }
  }

  // Get all credit entries
  Future<List<Map<String, dynamic>>> getAllCreditEntries() async {
    try {
      Database db = await getCreditDB();
      List<Map<String, dynamic>> result = await db.query(
        T_credit,
        orderBy: '$C_date DESC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting credit entries: $e');
      return [];
    }
  }

  // Get total credit (receivable - what customers owe us)
  Future<double> getTotalReceivable() async {
    try {
      Database db = await getCreditDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_totalAmount - $C_paidAmount) as total FROM $T_credit WHERE $C_type = 'receivable' AND $C_status = 'pending'",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Get total payable (what we owe vendors)
  Future<double> getTotalPayable() async {
    try {
      Database db = await getCreditDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_totalAmount - $C_paidAmount) as total FROM $T_credit WHERE $C_type = 'payable' AND $C_status = 'pending'",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Get total received payments
  Future<double> getTotalReceived() async {
    try {
      Database db = await getCreditDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_paidAmount) as total FROM $T_credit WHERE $C_type = 'receivable'",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Get pending count
  Future<int> getPendingCount() async {
    try {
      Database db = await getCreditDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT COUNT(*) as count FROM $T_credit WHERE $C_status = 'pending'",
      );
      return (result[0]['count'] as int?) ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // Delete credit entry
  Future<bool> deleteCreditEntry(String creditId) async {
    try {
      Database db = await getCreditDB();
      await db.delete(
        T_credit,
        where: '$C_creditId = ?',
        whereArgs: [creditId],
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  // Clear all credit entries
  Future<bool> clearAllCreditEntries() async {
    try {
      Database db = await getCreditDB();
      await db.delete(T_credit);
      return true;
    } catch (e) {
      print('Error clearing credit entries: $e');
      return false;
    }
  }
}
