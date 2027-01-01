import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'contact_model.dart';

class ContactsDatabase {
  ContactsDatabase._();

  static final ContactsDatabase instance = ContactsDatabase._();
  Future<Database>? _database;

  Future<Database> get database => _database ??= _initializeDatabase();

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    return openDatabase(
      p.join(databasePath, 'business_contacts.db'),
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            scanId INTEGER,
            userId TEXT NOT NULL,
            deviceContactId TEXT NOT NULL DEFAULT '',
            secondaryDeviceContactId TEXT NOT NULL DEFAULT '',
            name TEXT NOT NULL,
            company TEXT NOT NULL DEFAULT '',
            designation TEXT NOT NULL DEFAULT '',
            phone TEXT NOT NULL DEFAULT '',
            alternatePhone TEXT NOT NULL DEFAULT '',
            landline TEXT NOT NULL DEFAULT '',
            secondaryName TEXT NOT NULL DEFAULT '',
            secondaryDesignation TEXT NOT NULL DEFAULT '',
            secondaryPhone TEXT NOT NULL DEFAULT '',
            priorityPerson INTEGER NOT NULL DEFAULT 1,
            email TEXT NOT NULL DEFAULT '',
            website TEXT NOT NULL DEFAULT '',
            address TEXT NOT NULL DEFAULT '',
            category TEXT NOT NULL DEFAULT 'Other',
            notes TEXT NOT NULL DEFAULT '',
            isFavourite INTEGER NOT NULL DEFAULT 0,
            connectionStatus TEXT NOT NULL DEFAULT 'saved',
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');
        await _createIndexes(db);
        await _createHistory(db);
        await _indexHistory(db);
        await _createProfiles(db);
        await _createScanLinks(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE contacts ADD COLUMN secondaryDeviceContactId TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE contacts ADD COLUMN secondaryName TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE contacts ADD COLUMN secondaryDesignation TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE contacts ADD COLUMN secondaryPhone TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            'ALTER TABLE contacts ADD COLUMN priorityPerson INTEGER NOT NULL DEFAULT 1',
          );
        }
        if (oldVersion < 3) {
          await _createHistory(db);
          await db.execute('ALTER TABLE contacts ADD COLUMN scanId INTEGER');
          // Earlier versions stored just the first saved contact per card.
          await db.execute('''
            UPDATE contacts SET scanId = (
              SELECT MAX(h.id) FROM scan_history h
              WHERE h.userId = contacts.userId AND h.contactId = contacts.id
            )
          ''');
          await _indexHistory(db);
        }
        if (oldVersion < 4) {
          await _createProfiles(db);
        }
        if (oldVersion < 5) await _createScanLinks(db);
        if (oldVersion < 6) {
          await db.execute(
            "ALTER TABLE contacts ADD COLUMN alternatePhone TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE contacts ADD COLUMN landline TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
  }

  Future<void> _createProfiles(DatabaseExecutor db) => db.execute('''
    CREATE TABLE IF NOT EXISTS local_profiles (
      userId TEXT PRIMARY KEY NOT NULL,
      phone TEXT NOT NULL DEFAULT '',
      company TEXT NOT NULL DEFAULT '',
      designation TEXT NOT NULL DEFAULT '',
      photo BLOB
    )
  ''');

  Future<LocalProfile> getProfile(String userId) async {
    final db = await database;
    final rows = await db.query(
      'local_profiles',
      where: 'userId = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return const LocalProfile();
    final row = rows.single;
    return LocalProfile(
      phone: row['phone'] as String,
      company: row['company'] as String,
      designation: row['designation'] as String,
      photo: row['photo'] as Uint8List?,
    );
  }

  Future<void> saveProfile(String userId, LocalProfile profile) async {
    final db = await database;
    await db.insert('local_profiles', {
      'userId': userId,
      'phone': profile.phone,
      'company': profile.company,
      'designation': profile.designation,
      'photo': profile.photo,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getScanCount(String userId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) FROM scan_history WHERE userId = ?',
      [userId],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> _indexHistory(DatabaseExecutor db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS scans_by_user ON scan_history(userId, scannedAt, id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS contacts_by_scan ON contacts(userId, scanId)',
    );
  }

  Future<void> _createIndexes(DatabaseExecutor db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS contacts_user_date ON contacts(userId, createdAt)',
    );
  }

  Future<void> _createHistory(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scan_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT NOT NULL,
        contactId INTEGER,
        name TEXT NOT NULL,
        company TEXT NOT NULL DEFAULT '',
        scannedAt TEXT NOT NULL
      )
    ''');
  }

  // One contact can now be present in multiple scans after a merge.
  Future<void> _createScanLinks(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE scan_people (
        userId TEXT NOT NULL,
        scanId INTEGER NOT NULL,
        contactId INTEGER NOT NULL,
        PRIMARY KEY(userId, scanId, contactId)
      )
    ''');
    await db.execute('''
      INSERT INTO scan_people (userId, scanId, contactId)
      SELECT userId, scanId, id FROM contacts WHERE scanId IS NOT NULL
    ''');
  }

  /// Save one person and return the scan ID to reuse during this review.
  Future<({int contactId, int scanId})> saveScanContact(
    ContactModel contact, {
    int? scanId,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final uid = contact.userId;
      final existing = scanId == null
          ? null
          : await txn.query(
              'scan_history',
              columns: ['id'],
              where: 'id = ? AND userId = ?',
              whereArgs: [scanId, uid],
              limit: 1,
            );
      final isNew = existing == null || existing.isEmpty;
      final groupId = isNew
          ? await txn.insert('scan_history', {
              'userId': uid,
              'name': contact.priorityName,
              'company': contact.company,
              'scannedAt': contact.updatedAt,
            })
          : scanId!;
      final int contactId;
      if (contact.id == null) {
        contactId = await txn.insert('contacts', {
          ...contact.toMap(),
          'scanId': groupId,
        });
      } else {
        contactId = contact.id!;
        final count = await txn.update(
          'contacts',
          {
            'deviceContactId': contact.deviceContactId,
            'name': contact.name,
            'designation': contact.designation,
            'company': contact.company,
            'phone': contact.phone,
            'alternatePhone': contact.alternatePhone,
            'landline': contact.landline,
            'email': contact.email,
            'website': contact.website,
            'address': contact.address,
            'notes': contact.notes,
            'updatedAt': contact.updatedAt,
          },
          where: 'id = ? AND userId = ?',
          whereArgs: [contactId, uid],
        );
        if (count != 1) throw StateError('Merge target missing');
      }
      await txn.insert('scan_people', {
        'userId': uid,
        'scanId': groupId,
        'contactId': contactId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      if (isNew) {
        await txn.update(
          'scan_history',
          {'contactId': contactId},
          where: 'id = ? AND userId = ?',
          whereArgs: [groupId, uid],
        );
      }
      return (contactId: contactId, scanId: groupId);
    });
  }

  Future<List<ContactModel>> getContacts(String userId) async {
    final db = await database;
    final rows = await db.query(
      'contacts',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'createdAt DESC, id DESC',
    );
    return rows.map(ContactModel.fromMap).toList();
  }

  Future<int> updateContact(ContactModel contact) async {
    final db = await database;
    final data = contact.toMap()
      ..remove('id')
      ..remove('userId');
    data['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    return db.update(
      'contacts',
      data,
      where: 'id = ? AND userId = ?',
      whereArgs: [contact.id, contact.userId],
    );
  }

  Future<int> deleteContact(int id, String userId) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.delete(
        'scan_people',
        where: 'contactId = ? AND userId = ?',
        whereArgs: [id, userId],
      );
      return txn.delete(
        'contacts',
        where: 'id = ? AND userId = ?',
        whereArgs: [id, userId],
      );
    });
  }

  Future<int> toggleFavourite(int id, String userId, bool isFavourite) async {
    final db = await database;
    return db.update(
      'contacts',
      {
        'isFavourite': isFavourite ? 1 : 0,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
  }

  Future<List<ContactModel>> searchContacts(String userId, String query) async {
    final db = await database;
    final search = '%${query.trim()}%';
    final rows = await db.query(
      'contacts',
      where: '''
        userId = ? AND (
          name LIKE ? OR secondaryName LIKE ? OR company LIKE ? OR
          phone LIKE ? OR secondaryPhone LIKE ? OR email LIKE ? OR
          alternatePhone LIKE ? OR landline LIKE ? OR
          designation LIKE ? OR secondaryDesignation LIKE ?
        )
      ''',
      whereArgs: [
        userId,
        search,
        search,
        search,
        search,
        search,
        search,
        search,
        search,
        search,
        search,
      ],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(ContactModel.fromMap).toList();
  }

  Future<List<ScanEntry>> getHistory(String userId, {int? limit}) async {
    final db = await database;
    // Apply the home screen limit to cards before joining their people.
    final rows = await db.rawQuery(
      '''
      SELECT h.id AS historyId, h.name AS scannedName, h.company AS scannedCompany,
             h.scannedAt, c.*
      FROM (
        SELECT * FROM scan_history WHERE userId = ?
        ORDER BY scannedAt DESC, id DESC LIMIT ?
      ) h
      LEFT JOIN scan_people sp ON sp.userId = h.userId AND sp.scanId = h.id
      LEFT JOIN contacts c ON c.userId = h.userId AND c.id = sp.contactId
      ORDER BY h.scannedAt DESC, h.id DESC, c.id
    ''',
      [userId, limit ?? -1],
    );
    final scans = <int, ScanEntry>{};
    for (final row in rows) {
      final id = row['historyId'] as int;
      final entry = scans.putIfAbsent(
        id,
        () => ScanEntry(
          id: id,
          userId: userId,
          name: row['scannedName'] as String,
          company: row['scannedCompany'] as String,
          date: DateTime.tryParse(row['scannedAt'] as String)?.toLocal(),
        ),
      );
      if (row['id'] != null) entry.people.add(ContactModel.fromMap(row));
    }
    return scans.values.toList();
  }

  Future<int> deleteHistory(int id, String userId) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.update(
        'contacts',
        {'scanId': null},
        where: 'scanId = ? AND userId = ?',
        whereArgs: [id, userId],
      );
      await txn.delete(
        'scan_people',
        where: 'scanId = ? AND userId = ?',
        whereArgs: [id, userId],
      );
      return txn.delete(
        'scan_history',
        where: 'id = ? AND userId = ?',
        whereArgs: [id, userId],
      );
    });
  }

  Future<int> getContactCount(String userId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) FROM contacts WHERE userId = ?',
      [userId],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }
}

class LocalProfile {
  const LocalProfile({
    this.phone = '',
    this.company = '',
    this.designation = '',
    this.photo,
  });

  final String phone;
  final String company;
  final String designation;
  final Uint8List? photo;
}

class ScanEntry {
  ScanEntry({
    required this.id,
    required this.userId,
    required this.name,
    required this.company,
    required this.date,
  });
  final int id;
  final String userId;
  final String name;
  final String company;
  final DateTime? date;
  final List<ContactModel> people = [];

  String get title =>
      people.isEmpty ? name : people.map((c) => c.name).join(' & ');
  String get organization => people.isEmpty ? company : people.first.company;
  bool matches(String query) => [
    name,
    company,
    for (final c in people) ...[
      c.name,
      c.secondaryName,
      c.company,
      c.phone,
      c.alternatePhone,
      c.landline,
      c.secondaryPhone,
      c.email,
    ],
  ].any((field) => field.toLowerCase().contains(query.trim().toLowerCase()));
}
