import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'package:client/backend/pvendorlist.dart';
import 'package:client/backend/bvenderpurchase.dart';
import 'package:client/backend/bdamage.dart';
import 'package:client/backend/bcredit.dart';
import 'package:client/backend/bcash.dart';

class Vender {
  static final T_vender = 'T_vender';
  static final C_venderid = 'id';
  static final C_venderuid = 'uid';
  static final C_vendername = 'name';
  static final C_venderphone = 'phone';
  static final C_venderaddress = 'address';
  static final C_venderemail = 'email';

  Vender._();
  static final Vender getInstance = Vender._();

  Database? _myvender;

  Future<Database> getvenderDB() async {
    _myvender ??= await openvenderDB();
    return _myvender!;
  }

  Future<Database> openvenderDB() async {
    // 2. Windows/Linux initialization logic
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "vender.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_vender ("
          "$C_venderid INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_venderuid TEXT, "
          "$C_vendername TEXT, "
          "$C_venderphone TEXT, "
          "$C_venderaddress TEXT, "
          "$C_venderemail TEXT"
          ")",
        );
      },
    );
  }

  Future<bool> addvender(
    String uid,
    String name,
    String phone,
    String address,
    String email,
  ) async {
    Database db = await getvenderDB();
    int res = await db.insert(T_vender, {
      C_venderuid: uid,
      C_vendername: name,
      C_venderphone: phone,
      C_venderaddress: address,
      C_venderemail: email,
    });
    return res > 0;
  }

  Future<List<Map<String, dynamic>>> Showvender() async {
    Database db = await getvenderDB();
    List<Map<String, dynamic>> res = await db.query(T_vender);
    return res;
  }

  Future<bool> deletevender(String uid) async {
    Database db = await getvenderDB();
    int res = await db.delete(
      T_vender,
      where: "$C_venderuid = ?",
      whereArgs: [uid],
    );
    return res > 0;
  }

  // Get vendor by UID
  Future<Map<String, dynamic>?> getVenderByUid(String uid) async {
    Database db = await getvenderDB();
    List<Map<String, dynamic>> res = await db.query(
      T_vender,
      where: "$C_venderuid = ?",
      whereArgs: [uid],
    );
    if (res.isNotEmpty) {
      return res.first;
    }
    return null;
  }

  // Reset all data - drop database file
  Future<void> dropAllTables() async {
    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "vender.db");
    File dbFile = File(path);
    if (await dbFile.exists()) {
      if (_myvender != null) {
        await _myvender!.close();
        _myvender = null;
      }
      await dbFile.delete();
    }
  }

  /// Cascade delete vendor and all related data
  /// Returns map with success status and count of deleted items
  Future<Map<String, dynamic>> deleteVendorCascade(
    String uid,
    String vendorName,
  ) async {
    int deletedItems = 0;
    try {
      // 1. Delete from vendor purchase list
      VenderPurchase vendorPurchase = VenderPurchase.getInstance;
      if (await vendorPurchase.isexistvenderpurchase(uid)) {
        await vendorPurchase.deletevenderpurchase(uid);
        deletedItems++;
      }

      // 2. Delete all grey cloth purchases and related entries
      PurchasingVendorList plist = PurchasingVendorList.getInstance();
      int entryCount = await plist.getVendorEntryCount(uid);
      if (entryCount > 0) {
        await plist.deleteAllVendorData(uid);
        deletedItems += entryCount;
      }

      // 3. Delete damage records related to this vendor
      DamageDB damageDB = DamageDB.getInstance;
      List<Map<String, dynamic>> damages = await damageDB.getAllDamages();
      for (var damage in damages) {
        if (damage['vendorUid'] == uid) {
          await damageDB.deleteDamage(damage['id'] as int);
          deletedItems++;
        }
      }

      // 4. Delete credit entries (payable) related to this vendor
      CreditDB creditDB = CreditDB.getInstance;
      await creditDB.deleteByCustomerName(vendorName);

      // 5. Delete cash transactions related to this vendor
      CashDB cashDB = CashDB.getInstance;
      await cashDB.deleteByCustomerName(vendorName);

      // 6. Finally delete the vendor
      bool deleted = await deletevender(uid);

      return {'success': deleted, 'deletedItems': deletedItems};
    } catch (e) {
      print('Error in cascade delete: $e');
      return {'success': false, 'deletedItems': 0, 'error': e.toString()};
    }
  }

  /// Get count of all related items for warning message
  Future<int> getRelatedItemsCount(String uid) async {
    int count = 0;
    try {
      // Count grey cloth purchases
      PurchasingVendorList plist = PurchasingVendorList.getInstance();
      count += await plist.getVendorEntryCount(uid);

      // Count damage records
      DamageDB damageDB = DamageDB.getInstance;
      List<Map<String, dynamic>> damages = await damageDB.getAllDamages();
      count += damages.where((d) => d['vendorUid'] == uid).length;

      return count;
    } catch (e) {
      return 0;
    }
  }
}
