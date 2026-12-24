import 'package:sqflite/sqflite.dart';
import 'database_platform_io.dart' if (dart.library.html) 'database_platform_web.dart' as platform;
Future<Database> openPlatformDatabase(String databaseName, {required OpenDatabaseOptions options}) => platform.openPlatformDatabase(databaseName, options: options);
