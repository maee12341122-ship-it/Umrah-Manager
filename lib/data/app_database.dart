import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/pilgrim.dart';
import '../services/crypto_service.dart';
import '../utils/id_generator.dart';

class DashboardStats {
  const DashboardStats({
    required this.totalPilgrims,
    required this.newApplications,
    required this.processingApplications,
    required this.completedApplications,
    required this.delayedApplications,
    required this.permits,
    required this.messages,
    required this.todayRecords,
    required this.monthRecords,
  });

  final int totalPilgrims;
  final int newApplications;
  final int processingApplications;
  final int completedApplications;
  final int delayedApplications;
  final int permits;
  final int messages;
  final int todayRecords;
  final int monthRecords;
}

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _database;
  final CryptoService _crypto = CryptoService.instance;

  Future<void> initialize() async {
    if (_database != null) return;
    await _crypto.initialize();
    final documents = await getApplicationDocumentsDirectory();
    final dbPath = p.join(documents.path, 'umrah_manager_local.db');
    _database = await openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createSchema,
    );
    await _seedDemoDataIfEmpty();
  }

  Future<Database> get _db async {
    final db = _database;
    if (db == null) throw StateError('قاعدة البيانات لم تتم تهيئتها.');
    return db;
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE pilgrims (
        id TEXT PRIMARY KEY,
        file_number TEXT NOT NULL UNIQUE,
        full_name TEXT NOT NULL,
        passport_enc TEXT NOT NULL DEFAULT '',
        passport_hash TEXT NOT NULL DEFAULT '',
        nationality TEXT NOT NULL DEFAULT '',
        phone_enc TEXT NOT NULL DEFAULT '',
        phone_hash TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '',
        date_of_birth TEXT NOT NULL DEFAULT '',
        travel_date TEXT NOT NULL DEFAULT '',
        passport_expiry TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        file_status TEXT NOT NULL DEFAULT 'نشط',
        application_status TEXT NOT NULL DEFAULT 'جديد',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_pilgrims_name ON pilgrims(full_name)');
    await db.execute('CREATE INDEX idx_pilgrims_file_number ON pilgrims(file_number)');
    await db.execute('CREATE INDEX idx_pilgrims_passport_hash ON pilgrims(passport_hash)');
    await db.execute('CREATE INDEX idx_pilgrims_phone_hash ON pilgrims(phone_hash)');
    await db.execute('CREATE INDEX idx_pilgrims_status ON pilgrims(application_status)');
    await db.execute('CREATE INDEX idx_pilgrims_travel_date ON pilgrims(travel_date)');

    await db.execute('''
      CREATE TABLE email_accounts (
        id TEXT PRIMARY KEY,
        pilgrim_id TEXT NOT NULL,
        email TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'غير متصل',
        last_message_at TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY(pilgrim_id) REFERENCES pilgrims(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX idx_email_accounts_email ON email_accounts(email)');
    await db.execute('CREATE INDEX idx_email_accounts_pilgrim ON email_accounts(pilgrim_id)');

    await db.execute('''
      CREATE TABLE email_messages (
        id TEXT PRIMARY KEY,
        pilgrim_id TEXT,
        provider_message_id TEXT NOT NULL DEFAULT '',
        sender_name TEXT NOT NULL DEFAULT '',
        sender_email TEXT NOT NULL DEFAULT '',
        subject TEXT NOT NULL DEFAULT '',
        received_at TEXT NOT NULL DEFAULT '',
        original_recipient TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'أخرى',
        snippet TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY(pilgrim_id) REFERENCES pilgrims(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE applications (
        id TEXT PRIMARY KEY,
        pilgrim_id TEXT NOT NULL,
        request_number TEXT NOT NULL DEFAULT '',
        submitted_at TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'جديد',
        employee_notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(pilgrim_id) REFERENCES pilgrims(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('CREATE INDEX idx_applications_pilgrim ON applications(pilgrim_id)');
    await db.execute('CREATE INDEX idx_applications_status ON applications(status)');

    await db.execute('''
      CREATE TABLE permits (
        id TEXT PRIMARY KEY,
        pilgrim_id TEXT NOT NULL,
        permit_reference TEXT NOT NULL DEFAULT '',
        issued_at TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'غير مسجل',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY(pilgrim_id) REFERENCES pilgrims(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        display_name TEXT NOT NULL,
        email TEXT NOT NULL DEFAULT '',
        role TEXT NOT NULL DEFAULT 'موظف',
        active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE audit_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL DEFAULT 'local-admin',
        action TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL DEFAULT '',
        details TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at)');

    await db.execute('''
      CREATE TABLE settings (
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT NOT NULL
      )
    ''');
    await db.insert('settings', {'setting_key': 'last_file_counter', 'setting_value': '0'});
    await db.insert('settings', {'setting_key': 'nusuk_integration_enabled', 'setting_value': '0'});
    await db.insert('settings', {'setting_key': 'gmail_integration_enabled', 'setting_value': '0'});
    await db.insert('settings', {'setting_key': 'demo_data_seeded', 'setting_value': '0'});
    await db.insert('users', {
      'id': 'local-admin',
      'display_name': 'مدير محلي تجريبي',
      'email': '',
      'role': 'مدير',
      'active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _seedDemoDataIfEmpty() async {
    final db = await _db;
    final seedSetting = await db.query(
      'settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['demo_data_seeded'],
      limit: 1,
    );
    if (seedSetting.isNotEmpty && seedSetting.first['setting_value'] == '1') return;

    final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM pilgrims');
    final total = (rows.first['total'] as int?) ?? 0;
    if (total > 0) {
      await db.update(
        'settings',
        {'setting_value': '1'},
        where: 'setting_key = ?',
        whereArgs: ['demo_data_seeded'],
      );
      return;
    }

    final demo = <Map<String, String>>[
      {
        'name': 'أحمد محمد سالم (تجريبي)',
        'passport': 'DEMO-P-000001',
        'nationality': 'يمني',
        'phone': '+00000000001',
        'travel': _dateFromNow(9),
        'status': 'قيد المعالجة',
      },
      {
        'name': 'سارة عبدالله حسن (تجريبي)',
        'passport': 'DEMO-P-000002',
        'nationality': 'مصري',
        'phone': '+00000000002',
        'travel': _dateFromNow(14),
        'status': 'بانتظار التحقق',
      },
      {
        'name': 'خالد علي محمود (تجريبي)',
        'passport': 'DEMO-P-000003',
        'nationality': 'أردني',
        'phone': '+00000000003',
        'travel': _dateFromNow(3),
        'status': 'مكتمل',
      },
      {
        'name': 'مريم صالح عمر (تجريبي)',
        'passport': 'DEMO-P-000004',
        'nationality': 'يمني',
        'phone': '+00000000004',
        'travel': _dateFromNow(20),
        'status': 'يحتاج إلى مراجعة',
      },
    ];

    for (var index = 0; index < demo.length; index++) {
      final item = demo[index];
      await createPilgrim(
        Pilgrim(
          id: '',
          fileNumber: '',
          fullName: item['name']!,
          passportNumber: item['passport']!,
          nationality: item['nationality']!,
          phone: item['phone']!,
          email: '',
          dateOfBirth: '',
          travelDate: item['travel']!,
          passportExpiry: '',
          notes: 'بيانات وهمية للاختبار فقط - لا تمثل شخصاً حقيقياً.',
          fileStatus: 'نشط',
          applicationStatus: item['status']!,
          createdAt: '',
          updatedAt: '',
        ),
        actor: 'seed',
      );
    }
    await db.update(
      'settings',
      {'setting_value': '1'},
      where: 'setting_key = ?',
      whereArgs: ['demo_data_seeded'],
    );
  }

  String _dateFromNow(int days) =>
      DateTime.now().add(Duration(days: days)).toIso8601String().split('T').first;

  Future<String> _nextFileNumber(Transaction txn) async {
    final row = await txn.query(
      'settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['last_file_counter'],
      limit: 1,
    );
    final currentValue = row.isEmpty ? '0' : (row.first['setting_value'] as String? ?? '0');
    final current = int.tryParse(currentValue) ?? 0;
    final next = current + 1;
    await txn.update(
      'settings',
      {'setting_value': next.toString()},
      where: 'setting_key = ?',
      whereArgs: ['last_file_counter'],
    );
    return 'UMR-${next.toString().padLeft(6, '0')}';
  }

  Future<Pilgrim> createPilgrim(Pilgrim pilgrim, {String actor = 'local-admin'}) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final id = newUuid();
    late String fileNumber;
    late String email;

    await db.transaction((txn) async {
      fileNumber = pilgrim.fileNumber.isEmpty
          ? await _nextFileNumber(txn)
          : pilgrim.fileNumber;
      email = pilgrim.email.trim().isEmpty
          ? 'umr-${fileNumber.substring(4).toLowerCase()}@example.invalid'
          : pilgrim.email.trim();

      final passportHash = _crypto.blindIndex('passport', pilgrim.passportNumber);
      final phoneHash = _crypto.blindIndex('phone', pilgrim.phone);
      await txn.insert('pilgrims', {
        'id': id,
        'file_number': fileNumber,
        'full_name': pilgrim.fullName.trim(),
        'passport_enc': await _crypto.encrypt(pilgrim.passportNumber.trim()),
        'passport_hash': passportHash,
        'nationality': pilgrim.nationality.trim(),
        'phone_enc': await _crypto.encrypt(pilgrim.phone.trim()),
        'phone_hash': phoneHash,
        'email': email,
        'date_of_birth': pilgrim.dateOfBirth,
        'travel_date': pilgrim.travelDate,
        'passport_expiry': pilgrim.passportExpiry,
        'notes': pilgrim.notes.trim(),
        'file_status': pilgrim.fileStatus,
        'application_status': pilgrim.applicationStatus,
        'created_at': now,
        'updated_at': now,
      });
      await txn.insert('email_accounts', {
        'id': newUuid(),
        'pilgrim_id': id,
        'email': email,
        'status': _emailStatus(email),
        'last_message_at': '',
        'created_at': now,
      });
      await _insertAudit(
        txn,
        actor: actor,
        action: 'إنشاء ملف',
        entityId: id,
        details: fileNumber,
        createdAt: now,
      );
    });

    return pilgrim.copyWith(
      id: id,
      fileNumber: fileNumber,
      email: email,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<bool> hasDuplicatePassport(String passportNumber, {String? excludeId}) async {
    if (passportNumber.trim().isEmpty) return false;
    final db = await _db;
    final hash = _crypto.blindIndex('passport', passportNumber);
    final rows = await db.query(
      'pilgrims',
      columns: ['id'],
      where: excludeId == null
          ? 'passport_hash = ?'
          : 'passport_hash = ? AND id != ?',
      whereArgs: excludeId == null ? [hash] : [hash, excludeId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> updatePilgrim(Pilgrim pilgrim, {String actor = 'local-admin'}) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final email = pilgrim.email.trim().isEmpty
        ? 'umr-${pilgrim.fileNumber.substring(4).toLowerCase()}@example.invalid'
        : pilgrim.email.trim();
    await db.transaction((txn) async {
      await txn.update(
        'pilgrims',
        {
          'full_name': pilgrim.fullName.trim(),
          'passport_enc': await _crypto.encrypt(pilgrim.passportNumber.trim()),
          'passport_hash': _crypto.blindIndex('passport', pilgrim.passportNumber),
          'nationality': pilgrim.nationality.trim(),
          'phone_enc': await _crypto.encrypt(pilgrim.phone.trim()),
          'phone_hash': _crypto.blindIndex('phone', pilgrim.phone),
          'email': email,
          'date_of_birth': pilgrim.dateOfBirth,
          'travel_date': pilgrim.travelDate,
          'passport_expiry': pilgrim.passportExpiry,
          'notes': pilgrim.notes.trim(),
          'file_status': pilgrim.fileStatus,
          'application_status': pilgrim.applicationStatus,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [pilgrim.id],
      );
      final existingEmail = await txn.query(
        'email_accounts',
        columns: ['id'],
        where: 'pilgrim_id = ?',
        whereArgs: [pilgrim.id],
        limit: 1,
      );
      if (existingEmail.isEmpty) {
        await txn.insert('email_accounts', {
          'id': newUuid(),
          'pilgrim_id': pilgrim.id,
          'email': email,
          'status': _emailStatus(email),
          'created_at': now,
        });
      } else {
        await txn.update(
          'email_accounts',
          {'email': email, 'status': _emailStatus(email)},
          where: 'pilgrim_id = ?',
          whereArgs: [pilgrim.id],
        );
      }
      await _insertAudit(
        txn,
        actor: actor,
        action: 'تعديل ملف',
        entityId: pilgrim.id,
        details: pilgrim.fileNumber,
        createdAt: now,
      );
    });
  }

  Future<void> deletePilgrim(String id, {String actor = 'local-admin'}) async {
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'pilgrims',
        columns: ['file_number'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      final fileNumber = rows.isEmpty ? '' : (rows.first['file_number'] as String? ?? '');
      await txn.delete('pilgrims', where: 'id = ?', whereArgs: [id]);
      await _insertAudit(
        txn,
        actor: actor,
        action: 'حذف ملف',
        entityId: id,
        details: fileNumber,
        createdAt: DateTime.now().toIso8601String(),
      );
    });
  }

  ({String? where, List<Object?>? args}) _buildPilgrimFilter({
    required String search,
    required String status,
  }) {
    final term = search.trim();
    final whereParts = <String>[];
    final args = <Object?>[];

    if (term.isNotEmpty) {
      final like = '%$term%';
      final passportHash = _crypto.blindIndex('passport', term);
      final phoneHash = _crypto.blindIndex('phone', term);
      whereParts.add('''(
        file_number LIKE ? COLLATE NOCASE OR
        full_name LIKE ? COLLATE NOCASE OR
        nationality LIKE ? COLLATE NOCASE OR
        email LIKE ? COLLATE NOCASE OR
        notes LIKE ? COLLATE NOCASE OR
        travel_date LIKE ? OR
        passport_hash = ? OR
        phone_hash = ?
      )''');
      args.addAll([like, like, like, like, like, like, passportHash, phoneHash]);
    }
    if (status != 'الكل') {
      whereParts.add('application_status = ?');
      args.add(status);
    }
    return (
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      args: args.isEmpty ? null : args,
    );
  }

  Future<List<Pilgrim>> getPilgrims({
    String search = '',
    String status = 'الكل',
    int? limit,
    int offset = 0,
  }) async {
    final db = await _db;
    final filter = _buildPilgrimFilter(search: search, status: status);
    final rows = await db.query(
      'pilgrims',
      where: filter.where,
      whereArgs: filter.args,
      orderBy: 'updated_at DESC',
      limit: limit,
      offset: limit == null ? null : offset,
    );

    final result = <Pilgrim>[];
    for (final row in rows) {
      result.add(await _toPilgrim(row));
    }
    return result;
  }

  Future<int> countPilgrims({String search = '', String status = 'الكل'}) async {
    final db = await _db;
    final filter = _buildPilgrimFilter(search: search, status: status);
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM pilgrims'
      '${filter.where == null ? '' : ' WHERE ${filter.where}'}',
      filter.args,
    );
    return (rows.first['total'] as int?) ?? 0;
  }

  Future<List<Pilgrim>> getRecentPilgrims({int limit = 5}) async {
    final db = await _db;
    final rows = await db.query('pilgrims', orderBy: 'created_at DESC', limit: limit);
    final result = <Pilgrim>[];
    for (final row in rows) {
      result.add(await _toPilgrim(row));
    }
    return result;
  }

  Future<Pilgrim> _toPilgrim(Map<String, Object?> row) async {
    return Pilgrim(
      id: row['id'] as String,
      fileNumber: row['file_number'] as String,
      fullName: row['full_name'] as String,
      passportNumber: await _crypto.decrypt(row['passport_enc'] as String? ?? ''),
      nationality: row['nationality'] as String? ?? '',
      phone: await _crypto.decrypt(row['phone_enc'] as String? ?? ''),
      email: row['email'] as String? ?? '',
      dateOfBirth: row['date_of_birth'] as String? ?? '',
      travelDate: row['travel_date'] as String? ?? '',
      passportExpiry: row['passport_expiry'] as String? ?? '',
      notes: row['notes'] as String? ?? '',
      fileStatus: row['file_status'] as String? ?? 'نشط',
      applicationStatus: row['application_status'] as String? ?? 'جديد',
      createdAt: row['created_at'] as String? ?? '',
      updatedAt: row['updated_at'] as String? ?? '',
    );
  }

  Future<DashboardStats> getDashboardStats() async {
    final db = await _db;
    Future<int> count(String sql, [List<Object?>? args]) async {
      final rows = await db.rawQuery(sql, args);
      return (rows.first['total'] as int?) ?? 0;
    }

    final total = await count('SELECT COUNT(*) AS total FROM pilgrims');
    final newCount = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE application_status IN ('جديد','بانتظار التحقق')",
    );
    final processing = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE application_status = 'قيد المعالجة'",
    );
    final completed = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE application_status = 'مكتمل'",
    );
    final delayed = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE application_status IN ('مرفوض','يحتاج إلى مراجعة')",
    );
    final permits = await count("SELECT COUNT(*) AS total FROM permits WHERE status = 'صادر'");
    final messages = await count('SELECT COUNT(*) AS total FROM email_messages');
    final today = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE substr(created_at,1,10) = ?",
      [DateTime.now().toIso8601String().substring(0, 10)],
    );
    final month = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE substr(created_at,1,7) = ?",
      [DateTime.now().toIso8601String().substring(0, 7)],
    );
    return DashboardStats(
      totalPilgrims: total,
      newApplications: newCount,
      processingApplications: processing,
      completedApplications: completed,
      delayedApplications: delayed,
      permits: permits,
      messages: messages,
      todayRecords: today,
      monthRecords: month,
    );
  }

  Future<void> _insertAudit(
    Transaction txn, {
    required String actor,
    required String action,
    required String entityId,
    required String details,
    required String createdAt,
  }) async {
    await txn.insert('audit_logs', {
      'id': newUuid(),
      'user_id': actor,
      'action': action,
      'entity_type': 'pilgrim',
      'entity_id': entityId,
      'details': details,
      'created_at': createdAt,
    });
  }

  String _emailStatus(String email) {
    if (email.endsWith('@example.invalid')) return 'عنوان تجريبي - غير مفعّل';
    return 'عنوان مرتبط يدوياً - التكامل غير مفعّل';
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
