import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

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
}
