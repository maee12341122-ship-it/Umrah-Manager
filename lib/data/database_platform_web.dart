import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
Future<Database> openPlatformDatabase(String databaseName, {required OpenDatabaseOptions options}) => databaseFactoryFfiWeb.openDatabase(databaseName, options: options);
