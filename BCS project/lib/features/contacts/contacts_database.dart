import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import 'contact_model.dart';

class ContactsDatabase {
  ContactsDatabase._();

  static final ContactsDatabase instance = ContactsDatabase._();

  Future<Database>? _database;

  Future<Database> get database {
    return _database ??= _initializeDatabase();
  }

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();

    final path = p.join(databasePath, 'business_contacts.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            deviceContactId TEXT NOT NULL DEFAULT '',
            name TEXT NOT NULL,
            company TEXT NOT NULL DEFAULT '',
            designation TEXT NOT NULL DEFAULT '',
            phone TEXT NOT NULL DEFAULT '',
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

        await db.execute('''
          CREATE INDEX contacts_user_date
          ON contacts(userId, createdAt)
        ''');

        await db.execute('''
          CREATE TABLE scan_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            contactId INTEGER,
            name TEXT NOT NULL,
            company TEXT NOT NULL DEFAULT '',
            scannedAt TEXT NOT NULL
          )
        ''');
      },
    );
  }

  // Save contact and scan history together
  Future<int> saveContact(ContactModel contact) async {
    final db = await database;

    return db.transaction((txn) async {
      final contactId = await txn.insert('contacts', contact.toMap());

      await txn.insert('scan_history', {
        'userId': contact.userId,
        'contactId': contactId,
        'name': contact.name,
        'company': contact.company,
        'scannedAt': contact.createdAt,
      });

      return contactId;
    });
  }

  // Get current user's contacts
  Future<List<ContactModel>> getContacts(String userId) async {
    final db = await database;

    final result = await db.query(
      'contacts',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'createdAt DESC, id DESC',
    );

    return result.map(ContactModel.fromMap).toList();
  }

  // Update contact
  Future<int> updateContact(ContactModel contact) async {
    final db = await database;

    final data = contact.toMap();
    data.remove('id');
    data.remove('userId');

    data['updatedAt'] = DateTime.now().toUtc().toIso8601String();

    return db.update(
      'contacts',
      data,
      where: 'id = ? AND userId = ?',
      whereArgs: [contact.id, contact.userId],
    );
  }

  // Delete from app only
  Future<int> deleteContact(int id, String userId) async {
    final db = await database;

    return db.delete(
      'contacts',
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
  }

  // Add or remove favourite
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

  // Search contacts
  Future<List<ContactModel>> searchContacts(String userId, String query) async {
    final db = await database;

    final search = '%${query.trim()}%';

    final result = await db.query(
      'contacts',
      where: '''
        userId = ? AND (
          name LIKE ? OR
          company LIKE ? OR
          phone LIKE ? OR
          email LIKE ? OR
          designation LIKE ?
        )
      ''',
      whereArgs: [userId, search, search, search, search, search],
      orderBy: 'name COLLATE NOCASE ASC',
    );

    return result.map(ContactModel.fromMap).toList();
  }

  // Get scan history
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

  // Delete history entry only
  Future<int> deleteHistory(int id, String userId) async {
    final db = await database;

    return db.delete(
      'scan_history',
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
  }

  // Count contacts
  Future<int> getContactCount(String userId) async {
    final db = await database;

    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM contacts WHERE userId = ?',
      [userId],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }
}
