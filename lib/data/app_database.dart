import 'package:sqflite/sqflite.dart';

import '../models/pilgrim.dart';
import 'database_platform.dart';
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
    _database = await openPlatformDatabase(
      'umrah_manager_local.db',
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _createSchema,
        onUpgrade: _onUpgrade,
      ),
    );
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
        archived_at TEXT,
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
        assigned_to TEXT NOT NULL DEFAULT '',
        archived_at TEXT,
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
        expires_at TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'غير مسجل',
        notes TEXT NOT NULL DEFAULT '',
        archived_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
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
        user_id TEXT NOT NULL DEFAULT 'local',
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
    await db.insert('settings', {'setting_key': 'company_name', 'setting_value': ''});
    await db.insert('settings', {'setting_key': 'company_email', 'setting_value': ''});
    await db.insert('settings', {'setting_key': 'company_phone', 'setting_value': ''});
    await db.insert('settings', {'setting_key': 'sync_cursor', 'setting_value': ''});
    await db.execute('''
      CREATE TABLE workflow_events (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        from_status TEXT NOT NULL DEFAULT '',
        to_status TEXT NOT NULL,
        actor TEXT NOT NULL DEFAULT 'local',
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_workflow_entity ON workflow_events(entity_type, entity_id)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE pilgrims ADD COLUMN archived_at TEXT');
      await db.execute("ALTER TABLE applications ADD COLUMN assigned_to TEXT NOT NULL DEFAULT ''");
      await db.execute('ALTER TABLE applications ADD COLUMN archived_at TEXT');
      await db.execute("ALTER TABLE permits ADD COLUMN expires_at TEXT NOT NULL DEFAULT ''");
      await db.execute('ALTER TABLE permits ADD COLUMN archived_at TEXT');
      await db.execute("ALTER TABLE permits ADD COLUMN updated_at TEXT NOT NULL DEFAULT ''");
      await db.execute('''
        CREATE TABLE workflow_events (
          id TEXT PRIMARY KEY, entity_type TEXT NOT NULL, entity_id TEXT NOT NULL,
          from_status TEXT NOT NULL DEFAULT '', to_status TEXT NOT NULL,
          actor TEXT NOT NULL DEFAULT 'local', note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL
        )
      ''');
      await db.execute('CREATE INDEX idx_workflow_entity ON workflow_events(entity_type, entity_id)');
      await db.update('pilgrims',
        {'archived_at': DateTime.now().toIso8601String(), 'file_status': 'مؤرشف'},
        where: 'full_name LIKE ? AND notes = ?',
        whereArgs: ['%(تجريبي)', 'بيانات وهمية للاختبار فقط - لا تمثل شخصاً حقيقياً.']);
      await db.delete('users', where: 'id = ? AND display_name = ?', whereArgs: ['local-admin', 'مدير محلي تجريبي']);
      await db.update('audit_logs', {'user_id': 'unattributed'}, where: 'user_id = ?', whereArgs: ['local-admin']);
      await db.delete('settings', where: 'setting_key = ?', whereArgs: ['demo_data_seeded']);
    }
  }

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

  Future<Pilgrim> createPilgrim(Pilgrim pilgrim, {String actor = 'local'}) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final id = newUuid();
    late String fileNumber;
    final email = pilgrim.email.trim();

    await db.transaction((txn) async {
      fileNumber = pilgrim.fileNumber.isEmpty
          ? await _nextFileNumber(txn)
          : pilgrim.fileNumber;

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
          ? 'passport_hash = ? AND archived_at IS NULL'
          : 'passport_hash = ? AND id != ? AND archived_at IS NULL',
      whereArgs: excludeId == null ? [hash] : [hash, excludeId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> updatePilgrim(Pilgrim pilgrim, {String actor = 'local'}) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final email = pilgrim.email.trim();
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

  Future<void> deletePilgrim(String id, {String actor = 'local'}) async {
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
      await txn.update('pilgrims',
        {'archived_at': DateTime.now().toIso8601String(), 'file_status': 'مؤرشف', 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ? AND archived_at IS NULL', whereArgs: [id]);
      await _insertAudit(
        txn,
        actor: actor,
        action: 'أرشفة ملف',
        entityId: id,
        details: fileNumber,
        createdAt: DateTime.now().toIso8601String(),
      );
    });
  }

  Future<List<Pilgrim>> getArchivedPilgrims({int limit = 200}) async {
    final db = await _db;
    final rows = await db.query('pilgrims', where: 'archived_at IS NOT NULL', orderBy: 'archived_at DESC', limit: limit);
    final result = <Pilgrim>[];
    for (final row in rows) { result.add(await _toPilgrim(row)); }
    return result;
  }

  Future<void> restorePilgrim(String id, {String actor = 'local'}) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('pilgrims', columns: ['file_number'], where: 'id = ? AND archived_at IS NOT NULL', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('الملف غير موجود في الأرشيف.');
      await txn.update('pilgrims', {'archived_at': null, 'file_status': 'نشط', 'updated_at': now}, where: 'id = ?', whereArgs: [id]);
      await _insertAudit(txn, actor: actor, action: 'استعادة ملف', entityId: id, details: rows.first['file_number'] as String? ?? '', createdAt: now);
    });
  }

  ({String? where, List<Object?>? args}) _buildPilgrimFilter({
    required String search,
    required String status,
  }) {
    final term = search.trim();
    final whereParts = <String>['archived_at IS NULL'];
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
    final rows = await db.query('pilgrims', where: 'archived_at IS NULL', orderBy: 'created_at DESC', limit: limit);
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

    final total = await count('SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL');
    final newCount = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL AND application_status IN ('جديد','بانتظار التحقق')",
    );
    final processing = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL AND application_status = 'قيد المعالجة'",
    );
    final completed = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL AND application_status = 'مكتمل'",
    );
    final delayed = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL AND application_status IN ('مرفوض','يحتاج إلى مراجعة')",
    );
    final permits = await count("SELECT COUNT(*) AS total FROM permits p INNER JOIN pilgrims g ON g.id = p.pilgrim_id WHERE p.status = 'صادر' AND p.archived_at IS NULL AND g.archived_at IS NULL");
    final messages = await count('SELECT COUNT(*) AS total FROM email_messages');
    final today = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL AND substr(created_at,1,10) = ?",
      [DateTime.now().toIso8601String().substring(0, 10)],
    );
    final month = await count(
      "SELECT COUNT(*) AS total FROM pilgrims WHERE archived_at IS NULL AND substr(created_at,1,7) = ?",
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

  Future<List<Map<String, Object?>>> getApplications({String status = 'الكل'}) async {
    final db = await _db;
    return db.rawQuery('''
      SELECT a.*, p.full_name AS pilgrim_name, p.file_number AS pilgrim_file_number
      FROM applications a INNER JOIN pilgrims p ON p.id = a.pilgrim_id
      WHERE a.archived_at IS NULL AND p.archived_at IS NULL
      ${status == 'الكل' ? '' : 'AND a.status = ?'} ORDER BY a.updated_at DESC
    ''', status == 'الكل' ? null : [status]);
  }

  Future<void> createApplication({required String pilgrimId, required String status, String requestNumber = '', String notes = '', String assignedTo = '', String actor = 'local'}) async {
    final db = await _db; final now = DateTime.now().toIso8601String(); final id = newUuid();
    final number = requestNumber.trim().isEmpty ? 'REQ-${DateTime.now().millisecondsSinceEpoch}' : requestNumber.trim();
    await db.transaction((txn) async {
      await txn.insert('applications', {'id': id, 'pilgrim_id': pilgrimId, 'request_number': number, 'submitted_at': now, 'status': status, 'employee_notes': notes.trim(), 'assigned_to': assignedTo.trim(), 'archived_at': null, 'created_at': now, 'updated_at': now});
      await txn.insert('workflow_events', {'id': newUuid(), 'entity_type': 'application', 'entity_id': id, 'from_status': '', 'to_status': status, 'actor': actor, 'note': notes.trim(), 'created_at': now});
      await txn.update('pilgrims', {'application_status': status, 'updated_at': now}, where: 'id = ? AND archived_at IS NULL', whereArgs: [pilgrimId]);
      await _insertAudit(txn, actor: actor, action: 'إنشاء طلب', entityType: 'application', entityId: id, details: number, createdAt: now);
    });
  }

  Future<void> updateApplication({required String id, required String status, required String notes, required String assignedTo, String actor = 'local'}) async {
    final db = await _db; final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('applications', columns: ['status', 'request_number', 'pilgrim_id'], where: 'id = ? AND archived_at IS NULL', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('الطلب غير موجود أو مؤرشف.');
      final previous = rows.first['status'] as String? ?? '';
      await txn.update('applications', {'status': status, 'employee_notes': notes.trim(), 'assigned_to': assignedTo.trim(), 'updated_at': now}, where: 'id = ?', whereArgs: [id]);
      if (previous != status) await txn.insert('workflow_events', {'id': newUuid(), 'entity_type': 'application', 'entity_id': id, 'from_status': previous, 'to_status': status, 'actor': actor, 'note': notes.trim(), 'created_at': now});
      await txn.update('pilgrims', {'application_status': status, 'updated_at': now}, where: 'id = ? AND archived_at IS NULL', whereArgs: [rows.first['pilgrim_id']]);
      await _insertAudit(txn, actor: actor, action: 'تحديث طلب', entityType: 'application', entityId: id, details: '${rows.first['request_number'] ?? ''}: $previous → $status', createdAt: now);
    });
  }

  Future<List<Map<String, Object?>>> getPermits({String status = 'الكل'}) async {
    final db = await _db;
    return db.rawQuery('''
      SELECT p.*, g.full_name AS pilgrim_name, g.file_number AS pilgrim_file_number
      FROM permits p INNER JOIN pilgrims g ON g.id = p.pilgrim_id
      WHERE p.archived_at IS NULL AND g.archived_at IS NULL
      ${status == 'الكل' ? '' : 'AND p.status = ?'} ORDER BY p.created_at DESC
    ''', status == 'الكل' ? null : [status]);
  }

  Future<void> createPermit({required String pilgrimId, required String reference, required String issuedAt, required String expiresAt, required String status, String notes = '', String actor = 'local'}) async {
    final db = await _db; final now = DateTime.now().toIso8601String(); final id = newUuid();
    await db.transaction((txn) async {
      await txn.insert('permits', {'id': id, 'pilgrim_id': pilgrimId, 'permit_reference': reference.trim(), 'issued_at': issuedAt, 'expires_at': expiresAt, 'status': status, 'notes': notes.trim(), 'archived_at': null, 'created_at': now, 'updated_at': now});
      await txn.insert('workflow_events', {'id': newUuid(), 'entity_type': 'permit', 'entity_id': id, 'from_status': '', 'to_status': status, 'actor': actor, 'note': notes.trim(), 'created_at': now});
      await _insertAudit(txn, actor: actor, action: 'تسجيل تصريح', entityType: 'permit', entityId: id, details: reference.trim(), createdAt: now);
    });
  }

  Future<void> updatePermit({required String id, required String reference, required String issuedAt, required String expiresAt, required String status, required String notes, String actor = 'local'}) async {
    final db = await _db; final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('permits', columns: ['status', 'permit_reference'], where: 'id = ? AND archived_at IS NULL', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('التصريح غير موجود أو مؤرشف.');
      final previous = rows.first['status'] as String? ?? '';
      await txn.update('permits', {'permit_reference': reference.trim(), 'issued_at': issuedAt, 'expires_at': expiresAt, 'status': status, 'notes': notes.trim(), 'updated_at': now}, where: 'id = ?', whereArgs: [id]);
      if (previous != status) await txn.insert('workflow_events', {'id': newUuid(), 'entity_type': 'permit', 'entity_id': id, 'from_status': previous, 'to_status': status, 'actor': actor, 'note': notes.trim(), 'created_at': now});
      await _insertAudit(txn, actor: actor, action: 'تحديث تصريح', entityType: 'permit', entityId: id, details: '${rows.first['permit_reference'] ?? ''}: $previous → $status', createdAt: now);
    });
  }

  Future<List<Map<String, Object?>>> getWorkflowHistory(String entityType, String entityId) async {
    final db = await _db;
    return db.query('workflow_events', where: 'entity_type = ? AND entity_id = ?', whereArgs: [entityType, entityId], orderBy: 'created_at DESC');
  }

  Future<List<Map<String, Object?>>> getAuditLogs({int limit = 200}) async {
    final db = await _db;
    return db.query('audit_logs', orderBy: 'created_at DESC', limit: limit);
  }

  Future<Map<String, String>> getCompanySettings() async {
    final db = await _db; final rows = await db.query('settings', where: 'setting_key LIKE ?', whereArgs: ['company_%']);
    return {for (final row in rows) row['setting_key'] as String: row['setting_value'] as String};
  }

  Future<void> saveCompanySettings({required String name, required String email, required String phone}) async {
    final db = await _db;
    final values = {'company_name': name.trim(), 'company_email': email.trim(), 'company_phone': phone.trim()};
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final entry in values.entries) {
        await txn.insert('settings', {'setting_key': entry.key, 'setting_value': entry.value}, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await _insertAudit(txn, actor: 'local', action: 'تحديث بيانات المنشأة', entityType: 'settings', entityId: 'company', details: values['company_name'] ?? '', createdAt: now);
    });
  }

  Future<void> _insertAudit(
    Transaction txn, {
    required String actor,
    required String action,
    String entityType = 'pilgrim',
    required String entityId,
    required String details,
    required String createdAt,
  }) async {
    await txn.insert('audit_logs', {
      'id': newUuid(),
      'user_id': actor,
      'action': action,
      'entity_type': entityType,
      'entity_id': entityId,
      'details': details,
      'created_at': createdAt,
    });
  }


  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
