import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class VenderPurchase {
  static final T_venderpurchase = 'T_venderpurchase';
  static final C_venderidpurchase = 'idpurchase';
  static final C_venderuidpurchase = 'uidpurchase';
  static final C_vendernamepurchase = 'namepurchase';

  VenderPurchase._();
  static final VenderPurchase getInstance = VenderPurchase._();

  Database? _myvender;

  Future<Database> getvenderpurchaseDB() async {
    _myvender ??= await openvenderpurchaseDB();
    return _myvender!;
  }

  Future<Database> openvenderpurchaseDB() async {
    // 2. Windows/Linux initialization logic
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "venderpurchase.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_venderpurchase ("
          "$C_venderidpurchase INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_venderuidpurchase TEXT, "
          "$C_vendernamepurchase TEXT"
          ")",
        );
      },
    );
  }

  Future<bool> addvenderpurchase(String uid, String name) async {
    Database db = await getvenderpurchaseDB();
    int res = await db.insert(T_venderpurchase, {
      C_venderuidpurchase: uid,
      C_vendernamepurchase: name,
    });
    return res > 0;
  }

  Future<List<Map<String, dynamic>>> Showvenderpurchase() async {
    Database db = await getvenderpurchaseDB();
    List<Map<String, dynamic>> res = await db.query(T_venderpurchase);
    return res;
  }

  Future<bool> isexistvenderpurchase(String uid) async {
    Database db = await getvenderpurchaseDB();
    List<Map<String, dynamic>> res = await db.query(
      T_venderpurchase,
      where: "$C_venderuidpurchase = ?",
      whereArgs: [uid],
    );
    return res.isNotEmpty;
  }

  Future<bool> deletevenderpurchase(String uid) async {
    Database db = await getvenderpurchaseDB();
    int res = await db.delete(
      T_venderpurchase,
      where: "$C_venderuidpurchase = ?",
      whereArgs: [uid],
    );
    return res > 0;
  }

  // Reset all data - drop database file
  Future<void> dropAllTables() async {
    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "venderpurchase.db");
    File dbFile = File(path);
    if (await dbFile.exists()) {
      if (_myvender != null) {
        await _myvender!.close();
        _myvender = null;
      }
      await dbFile.delete();
    }
  }
}
