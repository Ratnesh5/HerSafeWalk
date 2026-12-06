import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/sos_event.dart';
import '../models/trusted_contact.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static const _dbName = 'hersafewalk.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE trusted_contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT NOT NULL UNIQUE,
            relationship TEXT NOT NULL DEFAULT 'Family',
            is_primary INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE sos_events (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            trigger_source TEXT NOT NULL,
            latitude REAL,
            longitude REAL,
            address TEXT NOT NULL,
            contacts_notified INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<List<TrustedContact>> getContacts() async {
    final db = await database;
    final rows = await db.query(
      'trusted_contacts',
      orderBy: 'is_primary DESC, name ASC',
    );
    return rows.map(TrustedContact.fromMap).toList();
  }

  Future<int> insertContact(TrustedContact contact) async {
    final db = await database;
    return db.insert(
      'trusted_contacts',
      contact.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> updateContact(TrustedContact contact) async {
    final db = await database;
    return db.update(
      'trusted_contacts',
      contact.toMap(),
      where: 'id = ?',
      whereArgs: [contact.id],
    );
  }

  Future<int> deleteContact(int id) async {
    final db = await database;
    return db.delete(
      'trusted_contacts',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<SosEvent>> getSosEvents({int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      'sos_events',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return rows.map(SosEvent.fromMap).toList();
  }

  Future<int> insertSosEvent(SosEvent event) async {
    final db = await database;
    return db.insert('sos_events', event.toMap());
  }

  Future<void> clearSosHistory() async {
    final db = await database;
    await db.delete('sos_events');
  }
}
