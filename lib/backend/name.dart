import 'dart:io';

import 'package:path_provider/path_provider.dart';

class NAME {
  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/name.txt');
  }

  Future<int> writeName(String name) async {
    final file = await _localFile;
    if (await file.exists()) {
      await file.writeAsString(name);
      return 1;
    } else {
      await file.create();
      return 0;
    }
    return 0;
  }

  Future<String> read() async {
    final file = await _localFile;
    if (await file.exists()) {
      String contents = await file.readAsString();

      return contents.trim();
    } else {
      await file.create();
      return 'N/A';
    }
    return 'N/A';
  }
}
