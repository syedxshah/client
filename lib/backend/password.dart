import 'dart:io';

import 'package:path_provider/path_provider.dart';

class PASS {
  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/password.txt');
  }

  Future<int> readPassword(String password) async {
    try {
      final file = await _localFile;
      String contents = await file.readAsString();
      if (contents.trim() == password) {
        return 1;
      } else {
        return 0;
      }
    } catch (e) {
      return 0;
    }
  }

  Future<int> writePassword(String password) async {
    final file = await _localFile;
    if (await file.exists()) {
      await file.writeAsString(password);
      return 1;
    } else {
      await file.create();
      await file.writeAsString(password);
      return 1;
    }
  }
}
