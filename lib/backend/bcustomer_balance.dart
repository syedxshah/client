import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

/// Customer Balance Management System
/// Tracks customer balances: positive = customer has credit (advance payment)
///                          negative = customer owes money (credit/udhaar)
class CustomerBalanceDB {
  static final T_balance = 'T_customer_balance';
  static final C_id = 'id';
  static final C_customerId = 'customerId'; // Links to customer UID
  static final C_customerName = 'customerName';
  static final C_balance = 'balance'; // Positive = advance, Negative = owes
  static final C_lastUpdated = 'lastUpdated';

  // Transaction history table
  static final T_transactions = 'T_balance_transactions';
  static final C_transId = 'transId';
  static final C_transCustomerId = 'customerId';
  static final C_transType = 'type'; // 'purchase', 'payment', 'adjustment'
  static final C_transAmount = 'amount'; // Amount of transaction
  static final C_transBalanceChange =
      'balanceChange'; // Change in balance (+/-)
  static final C_transDescription = 'description';
  static final C_transReferenceId = 'referenceId'; // Invoice ID etc.
  static final C_transDate = 'date';

  CustomerBalanceDB._();
  static final CustomerBalanceDB getInstance = CustomerBalanceDB._();

  Database? _balanceDB;

  Future<Database> getBalanceDB() async {
    _balanceDB ??= await openBalanceDB();
    return _balanceDB!;
  }

  Future<Database> openBalanceDB() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "customer_balance.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // Customer balance summary table
        await db.execute(
          "CREATE TABLE $T_balance ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_customerId TEXT UNIQUE, "
          "$C_customerName TEXT, "
          "$C_balance REAL DEFAULT 0, "
          "$C_lastUpdated TEXT"
          ")",
        );

        // Transaction history table
        await db.execute(
          "CREATE TABLE $T_transactions ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_transId TEXT UNIQUE, "
          "$C_transCustomerId TEXT, "
          "$C_transType TEXT, "
          "$C_transAmount REAL, "
          "$C_transBalanceChange REAL, "
          "$C_transDescription TEXT, "
          "$C_transReferenceId TEXT, "
          "$C_transDate TEXT, "
          "FOREIGN KEY ($C_transCustomerId) REFERENCES $T_balance($C_customerId)"
          ")",
        );

        // Create index for faster lookups
        await db.execute(
          "CREATE INDEX idx_customer_id ON $T_transactions ($C_transCustomerId)",
        );
      },
    );
  }

  /// Create balance record for new customer (called when customer is created)
  Future<bool> createCustomerBalance(
    String customerId,
    String customerName,
  ) async {
    try {
      Database db = await getBalanceDB();
      await db.insert(T_balance, {
        C_customerId: customerId,
        C_customerName: customerName,
        C_balance: 0.0,
        C_lastUpdated: DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      print('Error creating customer balance: $e');
      return false;
    }
  }

  /// Get customer balance
  /// Returns: positive = customer has advance/credit
  ///          negative = customer owes money
  Future<double> getCustomerBalance(String customerId) async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        columns: [C_balance],
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );

      if (result.isNotEmpty) {
        return (result[0][C_balance] as num?)?.toDouble() ?? 0.0;
      }
      return 0.0;
    } catch (e) {
      print('Error getting customer balance: $e');
      return 0.0;
    }
  }

  /// Get customer balance info with name
  Future<Map<String, dynamic>?> getCustomerBalanceInfo(
    String customerId,
  ) async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );

      if (result.isNotEmpty) {
        return Map<String, dynamic>.from(result[0]);
      }
      return null;
    } catch (e) {
      print('Error getting customer balance info: $e');
      return null;
    }
  }

  /// Record a sale transaction and update balance
  /// When customer purchases items:
  /// - billAmount: Total bill amount
  /// - paidAmount: Amount customer pays
  /// - If paidAmount > billAmount: excess becomes advance (positive balance)
  /// - If paidAmount < billAmount: difference becomes credit/udhaar (negative balance)
  Future<bool> recordSaleTransaction({
    required String customerId,
    required String customerName,
    required double billAmount,
    required double paidAmount,
    required String referenceId,
    String description = '',
  }) async {
    try {
      Database db = await getBalanceDB();

      // Ensure customer has a balance record
      await _ensureCustomerExists(db, customerId, customerName);

      // Get current balance
      double currentBalance = await getCustomerBalance(customerId);

      // Calculate balance change
      // If paid more than bill = positive change (advance)
      // If paid less than bill = negative change (owes money)
      double balanceChange = paidAmount - billAmount;
      double newBalance = currentBalance + balanceChange;

      // Create transaction record
      String transId = 'BAL-${DateTime.now().millisecondsSinceEpoch}';
      String transDescription = description.isEmpty
          ? 'Sale: Bill $billAmount, Paid $paidAmount'
          : description;

      await db.insert(T_transactions, {
        C_transId: transId,
        C_transCustomerId: customerId,
        C_transType: 'purchase',
        C_transAmount: billAmount,
        C_transBalanceChange: balanceChange,
        C_transDescription: transDescription,
        C_transReferenceId: referenceId,
        C_transDate: DateTime.now().toIso8601String(),
      });

      // Update customer balance
      await db.update(
        T_balance,
        {
          C_balance: newBalance,
          C_lastUpdated: DateTime.now().toIso8601String(),
        },
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );

      return true;
    } catch (e) {
      print('Error recording sale transaction: $e');
      return false;
    }
  }

  /// Record a payment transaction (when customer pays outstanding balance)
  Future<bool> recordPayment({
    required String customerId,
    required String customerName,
    required double paymentAmount,
    String description = 'Balance payment',
  }) async {
    try {
      Database db = await getBalanceDB();

      await _ensureCustomerExists(db, customerId, customerName);

      double currentBalance = await getCustomerBalance(customerId);
      double newBalance =
          currentBalance + paymentAmount; // Payment adds to balance

      String transId = 'PAY-${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(T_transactions, {
        C_transId: transId,
        C_transCustomerId: customerId,
        C_transType: 'payment',
        C_transAmount: paymentAmount,
        C_transBalanceChange: paymentAmount,
        C_transDescription: description,
        C_transReferenceId: '',
        C_transDate: DateTime.now().toIso8601String(),
      });

      await db.update(
        T_balance,
        {
          C_balance: newBalance,
          C_lastUpdated: DateTime.now().toIso8601String(),
        },
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );

      return true;
    } catch (e) {
      print('Error recording payment: $e');
      return false;
    }
  }

  /// Adjust balance (for manual corrections)
  Future<bool> adjustBalance({
    required String customerId,
    required String customerName,
    required double adjustment,
    String description = 'Manual adjustment',
  }) async {
    try {
      Database db = await getBalanceDB();

      await _ensureCustomerExists(db, customerId, customerName);

      double currentBalance = await getCustomerBalance(customerId);
      double newBalance = currentBalance + adjustment;

      String transId = 'ADJ-${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(T_transactions, {
        C_transId: transId,
        C_transCustomerId: customerId,
        C_transType: 'adjustment',
        C_transAmount: adjustment.abs(),
        C_transBalanceChange: adjustment,
        C_transDescription: description,
        C_transReferenceId: '',
        C_transDate: DateTime.now().toIso8601String(),
      });

      await db.update(
        T_balance,
        {
          C_balance: newBalance,
          C_lastUpdated: DateTime.now().toIso8601String(),
        },
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );

      return true;
    } catch (e) {
      print('Error adjusting balance: $e');
      return false;
    }
  }

  /// Get transaction history for a customer
  Future<List<Map<String, dynamic>>> getCustomerTransactions(
    String customerId,
  ) async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_transactions,
        where: '$C_transCustomerId = ?',
        whereArgs: [customerId],
        orderBy: '$C_transDate DESC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting customer transactions: $e');
      return [];
    }
  }

  /// Get all customer balances
  Future<List<Map<String, dynamic>>> getAllCustomerBalances() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        orderBy: '$C_customerName ASC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting all customer balances: $e');
      return [];
    }
  }

  /// Get customers with outstanding credit (negative balance)
  Future<List<Map<String, dynamic>>> getCustomersWithCredit() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        where: '$C_balance < ?',
        whereArgs: [0],
        orderBy: '$C_balance ASC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting customers with credit: $e');
      return [];
    }
  }

  /// Get customers with advance payment (positive balance)
  Future<List<Map<String, dynamic>>> getCustomersWithAdvance() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        where: '$C_balance > ?',
        whereArgs: [0],
        orderBy: '$C_balance DESC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting customers with advance: $e');
      return [];
    }
  }

  /// Get total outstanding credit (sum of negative balances)
  Future<double> getTotalOutstandingCredit() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_balance) as total FROM $T_balance WHERE $C_balance < 0",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0.0;
    } catch (e) {
      print('Error getting total credit: $e');
      return 0.0;
    }
  }

  /// Get total advances (sum of positive balances)
  Future<double> getTotalAdvances() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_balance) as total FROM $T_balance WHERE $C_balance > 0",
      );
      return (result[0]['total'] as num?)?.toDouble() ?? 0.0;
    } catch (e) {
      print('Error getting total advances: $e');
      return 0.0;
    }
  }

  /// Delete customer balance record (when customer is deleted)
  Future<bool> deleteCustomerBalance(String customerId) async {
    try {
      Database db = await getBalanceDB();

      // Delete transaction history
      await db.delete(
        T_transactions,
        where: '$C_transCustomerId = ?',
        whereArgs: [customerId],
      );

      // Delete balance record
      await db.delete(
        T_balance,
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );

      return true;
    } catch (e) {
      print('Error deleting customer balance: $e');
      return false;
    }
  }

  /// Ensure customer exists in balance table (create if not exists)
  Future<void> _ensureCustomerExists(
    Database db,
    String customerId,
    String customerName,
  ) async {
    List<Map<String, dynamic>> existing = await db.query(
      T_balance,
      where: '$C_customerId = ?',
      whereArgs: [customerId],
    );

    if (existing.isEmpty) {
      await db.insert(T_balance, {
        C_customerId: customerId,
        C_customerName: customerName,
        C_balance: 0.0,
        C_lastUpdated: DateTime.now().toIso8601String(),
      });
    }
  }

  /// Update customer name in balance records
  Future<void> updateCustomerName(String customerId, String newName) async {
    try {
      Database db = await getBalanceDB();
      await db.update(
        T_balance,
        {C_customerName: newName},
        where: '$C_customerId = ?',
        whereArgs: [customerId],
      );
    } catch (e) {
      print('Error updating customer name: $e');
    }
  }

  /// Clear all data (for testing/reset)
  Future<void> clearAllData() async {
    try {
      Directory dirPath = await getApplicationDocumentsDirectory();
      String path = join(dirPath.path, "customer_balance.db");
      File dbFile = File(path);
      if (await dbFile.exists()) {
        if (_balanceDB != null) {
          await _balanceDB!.close();
          _balanceDB = null;
        }
        await dbFile.delete();
      }
    } catch (e) {
      print('Error clearing balance data: $e');
    }
  }

  // Drop all tables - delete database file (alias for clearAllData)
  Future<void> dropAllTables() async {
    await clearAllData();
  }
}
