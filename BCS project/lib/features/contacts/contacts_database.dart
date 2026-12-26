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
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            deviceContactId TEXT NOT NULL DEFAULT '',
            secondaryDeviceContactId TEXT NOT NULL DEFAULT '',
            name TEXT NOT NULL,
            company TEXT NOT NULL DEFAULT '',
            designation TEXT NOT NULL DEFAULT '',
            phone TEXT NOT NULL DEFAULT '',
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
      },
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

  Future<int> saveContact(ContactModel contact) async {
    final db = await database;
    return db.transaction((txn) async {
      final contactId = await txn.insert('contacts', contact.toMap());
      await txn.insert('scan_history', {
        'userId': contact.userId,
        'contactId': contactId,
        'name': contact.priorityName,
        'company': contact.company,
        'scannedAt': contact.createdAt,
      });
      return contactId;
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
    return db.delete(
      'contacts',
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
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
      ],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(ContactModel.fromMap).toList();
  }

  Future<List<Map<String, dynamic>>> getHistory(
    String userId, {
    int? limit,
  }) async {
    final db = await database;
    return db.query(
      'scan_history',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'scannedAt DESC, id DESC',
      limit: limit,
    );
  }

  Future<int> deleteHistory(int id, String userId) async {
    final db = await database;
    return db.delete(
      'scan_history',
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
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
