import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class Cloth {
  static final T_cloth = 'T_cloth';
  static final C_clothid = 'id';
  static final C_clothuid = 'uid';
  static final C_clothname = 'name';
  static final C_clothstatus = 'status'; // active or blocked

  // Static variable to track next UID (assigned but read is implicit in counter logic)
  // ignore: unused_field
  static int _nextUID = 1;
  static bool _uidInitialized = false;

  Cloth._();
  static final Cloth getInstance = Cloth._();

  Database? _mycloth;

  Future<Database> getclothDB() async {
    _mycloth ??= await openclothDB();
    return _mycloth!;
  }

  Future<Database> openclothDB() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "cloth.db");

    return await openDatabase(
      path,
      version: 2,
      onOpen: (db) async {
        await _initializeUIDCounter(db);
      },
      onCreate: (db, version) async {
        await db.execute(
          "CREATE TABLE $T_cloth ("
          "$C_clothid INTEGER PRIMARY KEY AUTOINCREMENT, "
          "$C_clothuid TEXT UNIQUE, "
          "$C_clothname TEXT, "
          "$C_clothstatus TEXT"
          ")",
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute("DROP TABLE IF EXISTS $T_cloth");
          await db.execute(
            "CREATE TABLE $T_cloth ("
            "$C_clothid INTEGER PRIMARY KEY AUTOINCREMENT, "
            "$C_clothuid TEXT UNIQUE, "
            "$C_clothname TEXT, "
            "$C_clothstatus TEXT"
            ")",
          );
        }
      },
    );
  }

  Future<void> _initializeUIDCounter(Database db) async {
    try {
      List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT MAX(CAST(SUBSTR($C_clothuid, 1, 8) AS INTEGER)) as max_uid FROM $T_cloth',
      );

      if (result.isNotEmpty && result[0]['max_uid'] != null) {
        _nextUID = (result[0]['max_uid'] as int) + 1;
      } else {
        _nextUID = 1;
      }
    } catch (e) {
      _nextUID = 1;
    }
    _uidInitialized = true;
  }

  Future<String> getNextUID() async {
    Database db = await getclothDB();

    int attempts = 0;
    while (!_uidInitialized && attempts < 100) {
      await Future.delayed(Duration(milliseconds: 50));
      attempts++;
    }

    List<Map<String, dynamic>> result = await db.rawQuery(
      'SELECT $C_clothuid FROM $T_cloth ORDER BY CAST($C_clothuid AS INTEGER) ASC',
    );

    Set<int> existingUIDs = {};
    for (var row in result) {
      int uid = int.parse(row[C_clothuid] as String);
      existingUIDs.add(uid);
    }

    int nextUID = 1;
    while (existingUIDs.contains(nextUID)) {
      nextUID++;
    }

    _nextUID = nextUID + 1;
    return nextUID.toString().padLeft(8, '0');
  }

  Future<bool> addcloth(String name) async {
    Database db = await getclothDB();
    String uid = await getNextUID();

    int res = await db.insert(T_cloth, {
      C_clothuid: uid,
      C_clothname: name,
      C_clothstatus: 'active',
    });
    return res > 0;
  }

  Future<List<Map<String, dynamic>>> Showcloth() async {
    Database db = await getclothDB();
    List<Map<String, dynamic>> res = await db.query(T_cloth);
    return res;
  }

  Future<bool> blockcloth(String uid) async {
    Database db = await getclothDB();
    int res = await db.update(
      T_cloth,
      {C_clothstatus: 'blocked'},
      where: "$C_clothuid = ?",
      whereArgs: [uid],
    );
    return res > 0;
  }

  Future<bool> unblockcloth(String uid) async {
    Database db = await getclothDB();
    int res = await db.update(
      T_cloth,
      {C_clothstatus: 'active'},
      where: "$C_clothuid = ?",
      whereArgs: [uid],
    );
    return res > 0;
  }

  Future<bool> deletecloth(String uid) async {
    Database db = await getclothDB();
    int res = await db.delete(
      T_cloth,
      where: "$C_clothuid = ?",
      whereArgs: [uid],
    );

    if (res > 0) {
      await _initializeUIDCounter(db);
    }
    return res > 0;
  }

  // Reset all data - drop database file
  Future<void> dropAllTables() async {
    Directory dirPath = await getApplicationDocumentsDirectory();
    String path = join(dirPath.path, "cloth.db");
    File dbFile = File(path);
    if (await dbFile.exists()) {
      if (_mycloth != null) {
        await _mycloth!.close();
        _mycloth = null;
      }
      await dbFile.delete();
    }
    _nextUID = 1;
    _uidInitialized = false;
  }
}
