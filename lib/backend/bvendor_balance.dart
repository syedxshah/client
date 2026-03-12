import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

/// Vendor Balance Management System
/// Tracks vendor balances: positive = we have advance paid to vendor
///                         negative = we owe money to vendor (pending payment)
class VendorBalanceDB {
  static final T_balance = 'T_vendor_balance';
  static final C_id = 'id';
  static final C_vendorId = 'vendorId'; // Links to vendor UID
  static final C_vendorName = 'vendorName';
  static final C_balance =
      'balance'; // Positive = advance paid, Negative = we owe
  static final C_lastUpdated = 'lastUpdated';

  // Transaction history table
  static final T_transactions = 'T_vendor_balance_transactions';
  static final C_transId = 'transId';
  static final C_transVendorId = 'vendorId';
  static final C_transType = 'type'; // 'purchase', 'payment', 'adjustment'
  static final C_transAmount = 'amount'; // Amount of transaction
  static final C_transBalanceChange =
      'balanceChange'; // Change in balance (+/-)
  static final C_transDescription = 'description';
  static final C_transReferenceId = 'referenceId'; // Invoice ID etc.
  static final C_transDate = 'date';

  VendorBalanceDB._();
  static final VendorBalanceDB getInstance = VendorBalanceDB._();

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
    String path = join(dirPath.path, "vendor_balance.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // Vendor balance summary table
        await db.execute(
          "CREATE TABLE $T_balance ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_vendorId TEXT UNIQUE, "
          "$C_vendorName TEXT, "
          "$C_balance REAL DEFAULT 0, "
          "$C_lastUpdated TEXT"
          ")",
        );

        // Transaction history table
        await db.execute(
          "CREATE TABLE $T_transactions ("
          "$C_id INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_transId TEXT UNIQUE, "
          "$C_transVendorId TEXT, "
          "$C_transType TEXT, "
          "$C_transAmount REAL, "
          "$C_transBalanceChange REAL, "
          "$C_transDescription TEXT, "
          "$C_transReferenceId TEXT, "
          "$C_transDate TEXT, "
          "FOREIGN KEY ($C_transVendorId) REFERENCES $T_balance($C_vendorId)"
          ")",
        );

        // Create index for faster lookups
        await db.execute(
          "CREATE INDEX idx_vendor_id ON $T_transactions ($C_transVendorId)",
        );
      },
    );
  }

  /// Create balance record for vendor
  Future<bool> createVendorBalance(String vendorId, String vendorName) async {
    try {
      Database db = await getBalanceDB();
      await db.insert(T_balance, {
        C_vendorId: vendorId,
        C_vendorName: vendorName,
        C_balance: 0.0,
        C_lastUpdated: DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      print('Error creating vendor balance: $e');
      return false;
    }
  }

  /// Ensure vendor exists in balance table
  Future<void> _ensureVendorExists(
    Database db,
    String vendorId,
    String vendorName,
  ) async {
    List<Map<String, dynamic>> result = await db.query(
      T_balance,
      where: '$C_vendorId = ?',
      whereArgs: [vendorId],
    );

    if (result.isEmpty) {
      await db.insert(T_balance, {
        C_vendorId: vendorId,
        C_vendorName: vendorName,
        C_balance: 0.0,
        C_lastUpdated: DateTime.now().toIso8601String(),
      });
    }
  }

  /// Get vendor balance
  /// Returns: positive = we have advance with vendor
  ///          negative = we owe money to vendor
  Future<double> getVendorBalance(String vendorId) async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        columns: [C_balance],
        where: '$C_vendorId = ?',
        whereArgs: [vendorId],
      );

      if (result.isNotEmpty) {
        return (result[0][C_balance] as num?)?.toDouble() ?? 0.0;
      }
      return 0.0;
    } catch (e) {
      print('Error getting vendor balance: $e');
      return 0.0;
    }
  }

  /// Get vendor balance info with name
  Future<Map<String, dynamic>?> getVendorBalanceInfo(String vendorId) async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        where: '$C_vendorId = ?',
        whereArgs: [vendorId],
      );

      if (result.isNotEmpty) {
        return Map<String, dynamic>.from(result[0]);
      }
      return null;
    } catch (e) {
      print('Error getting vendor balance info: $e');
      return null;
    }
  }

  /// Record a purchase transaction from vendor and update balance
  /// When we purchase items from vendor:
  /// - purchaseAmount: Total purchase amount
  /// - paidAmount: Amount we pay to vendor
  /// - If paidAmount > purchaseAmount: excess becomes advance (positive balance)
  /// - If paidAmount < purchaseAmount: difference becomes payable (negative balance)
  Future<bool> recordPurchaseTransaction({
    required String vendorId,
    required String vendorName,
    required double purchaseAmount,
    required double paidAmount,
    required String referenceId,
    String description = '',
  }) async {
    try {
      Database db = await getBalanceDB();

      // Ensure vendor has a balance record
      await _ensureVendorExists(db, vendorId, vendorName);

      // Get current balance
      double currentBalance = await getVendorBalance(vendorId);

      // Calculate balance change
      // If paid more than purchase = positive change (advance)
      // If paid less than purchase = negative change (we owe money)
      double balanceChange = paidAmount - purchaseAmount;
      double newBalance = currentBalance + balanceChange;

      // Create transaction record
      String transId = 'VBAL-${DateTime.now().millisecondsSinceEpoch}';
      String transDescription = description.isEmpty
          ? 'Purchase: Bill $purchaseAmount, Paid $paidAmount'
          : description;

      await db.insert(T_transactions, {
        C_transId: transId,
        C_transVendorId: vendorId,
        C_transType: 'purchase',
        C_transAmount: purchaseAmount,
        C_transBalanceChange: balanceChange,
        C_transDescription: transDescription,
        C_transReferenceId: referenceId,
        C_transDate: DateTime.now().toIso8601String(),
      });

      // Update vendor balance
      await db.update(
        T_balance,
        {
          C_balance: newBalance,
          C_lastUpdated: DateTime.now().toIso8601String(),
        },
        where: '$C_vendorId = ?',
        whereArgs: [vendorId],
      );

      return true;
    } catch (e) {
      print('Error recording purchase transaction: $e');
      return false;
    }
  }

  /// Record a payment to vendor (when we pay outstanding balance)
  Future<bool> recordPayment({
    required String vendorId,
    required String vendorName,
    required double paymentAmount,
    String description = 'Balance payment',
  }) async {
    try {
      Database db = await getBalanceDB();

      await _ensureVendorExists(db, vendorId, vendorName);

      double currentBalance = await getVendorBalance(vendorId);
      double newBalance =
          currentBalance +
          paymentAmount; // Payment adds to balance (reduces debt)

      String transId = 'VPAY-${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(T_transactions, {
        C_transId: transId,
        C_transVendorId: vendorId,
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
        where: '$C_vendorId = ?',
        whereArgs: [vendorId],
      );

      return true;
    } catch (e) {
      print('Error recording payment: $e');
      return false;
    }
  }

  /// Adjust balance (for manual corrections)
  Future<bool> adjustBalance({
    required String vendorId,
    required String vendorName,
    required double adjustment,
    String description = 'Manual adjustment',
  }) async {
    try {
      Database db = await getBalanceDB();

      await _ensureVendorExists(db, vendorId, vendorName);

      double currentBalance = await getVendorBalance(vendorId);
      double newBalance = currentBalance + adjustment;

      String transId = 'VADJ-${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(T_transactions, {
        C_transId: transId,
        C_transVendorId: vendorId,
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
        where: '$C_vendorId = ?',
        whereArgs: [vendorId],
      );

      return true;
    } catch (e) {
      print('Error adjusting balance: $e');
      return false;
    }
  }

  /// Get transaction history for a vendor
  Future<List<Map<String, dynamic>>> getVendorTransactions(
    String vendorId,
  ) async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_transactions,
        where: '$C_transVendorId = ?',
        whereArgs: [vendorId],
        orderBy: '$C_transDate DESC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting vendor transactions: $e');
      return [];
    }
  }

  /// Get all vendor balances
  Future<List<Map<String, dynamic>>> getAllVendorBalances() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.query(
        T_balance,
        orderBy: '$C_vendorName ASC',
      );
      return result.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error getting all vendor balances: $e');
      return [];
    }
  }

  /// Get vendors we owe money to (negative balance)
  Future<List<Map<String, dynamic>>> getVendorsWithPayable() async {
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
      print('Error getting vendors with payable: $e');
      return [];
    }
  }

  /// Get vendors with advance (positive balance)
  Future<List<Map<String, dynamic>>> getVendorsWithAdvance() async {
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
      print('Error getting vendors with advance: $e');
      return [];
    }
  }

  /// Get total payable (sum of negative balances)
  Future<double> getTotalPayable() async {
    try {
      Database db = await getBalanceDB();
      List<Map<String, dynamic>> result = await db.rawQuery(
        "SELECT SUM($C_balance) as total FROM $T_balance WHERE $C_balance < 0",
      );
      return (result[0]['total'] as num?)?.toDouble().abs() ?? 0.0;
    } catch (e) {
      print('Error getting total payable: $e');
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

  /// Delete vendor balance record
  Future<bool> deleteVendorBalance(String vendorId) async {
    try {
      Database db = await getBalanceDB();

      // Delete transactions
      await db.delete(
        T_transactions,
        where: '$C_transVendorId = ?',
        whereArgs: [vendorId],
      );

      // Delete balance record
      await db.delete(
        T_balance,
        where: '$C_vendorId = ?',
        whereArgs: [vendorId],
      );

      return true;
    } catch (e) {
      print('Error deleting vendor balance: $e');
      return false;
    }
  }

  /// Clear all vendor balances
  Future<bool> clearAllVendorBalances() async {
    try {
      Database db = await getBalanceDB();
      await db.delete(T_transactions);
      await db.delete(T_balance);
      return true;
    } catch (e) {
      print('Error clearing vendor balances: $e');
      return false;
    }
  }

  // Drop all tables - delete database file
  Future<void> dropAllTables() async {
    try {
      Directory dirPath = await getApplicationDocumentsDirectory();
      String path = join(dirPath.path, "vendor_balance.db");
      File dbFile = File(path);
      if (await dbFile.exists()) {
        if (_balanceDB != null) {
          await _balanceDB!.close();
          _balanceDB = null;
        }
        await dbFile.delete();
      }
    } catch (e) {
      print('Error dropping vendor balance tables: $e');
    }
  }
}
