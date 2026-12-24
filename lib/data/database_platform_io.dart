import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
Future<Database> openPlatformDatabase(String databaseName, {required OpenDatabaseOptions options}) async {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    final support = await getApplicationSupportDirectory();
    final directory = Directory(p.join(support.path, 'databases'));
    await directory.create(recursive: true);
    return databaseFactoryFfi.openDatabase(p.join(directory.path, databaseName), options: options);
  }
  final documents = await getApplicationDocumentsDirectory();
  return openDatabase(p.join(documents.path, databaseName), options: options);
}
