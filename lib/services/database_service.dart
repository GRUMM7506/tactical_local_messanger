import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models.dart';

class DatabaseService {
  static DatabaseService? _instance;
  static Database? _db;

  DatabaseService._internal();
  factory DatabaseService() {
    _instance ??= DatabaseService._internal();
    return _instance!;
  }

  Future<Database> get db async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'tactical.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE contacts (
        id TEXT PRIMARY KEY,
        callsign TEXT NOT NULL,
        status TEXT DEFAULT 'OFFLINE',
        ipAddress TEXT,
        port INTEGER DEFAULT 8765,
        avatarPath TEXT,
        lastSeen TEXT NOT NULL,
        isConnected INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        contactId TEXT NOT NULL,
        fromId TEXT NOT NULL,
        content TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        type INTEGER DEFAULT 0,
        status INTEGER DEFAULT 1,
        filePath TEXT
      )
    ''');
  }

  // ── CONTACTS ────────────────────────────────────────────────

  Future<void> upsertContact(Contact c) async {
    final database = await db;
    await database.insert(
      'contacts',
      c.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Contact>> getContacts() async {
    final database = await db;
    final rows = await database.query('contacts', orderBy: 'lastSeen DESC');
    return rows.map(Contact.fromMap).toList();
  }

  Future<Contact?> getContact(String id) async {
    final database = await db;
    final rows =
        await database.query('contacts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Contact.fromMap(rows.first);
  }

  Future<void> setContactOnline(String id, bool online) async {
    final database = await db;
    await database.update(
      'contacts',
      {
        'isConnected': online ? 1 : 0,
        'lastSeen': DateTime.now().toIso8601String()
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteContact(String id) async {
    final database = await db;
    await database.delete('contacts', where: 'id = ?', whereArgs: [id]);
    await database.delete('messages', where: 'contactId = ?', whereArgs: [id]);
  }

  // ── MESSAGES ────────────────────────────────────────────────

  Future<void> insertMessage(Message msg) async {
    final database = await db;
    await database.insert(
      'messages',
      msg.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<Message>> getMessages(String contactId, {int limit = 100}) async {
    final database = await db;
    final rows = await database.query(
      'messages',
      where: 'contactId = ?',
      whereArgs: [contactId],
      orderBy: 'timestamp ASC, id ASC',
      limit: limit,
    );
    return rows.map(Message.fromMap).toList();
  }

  Future<Message?> getLastMessage(String contactId) async {
    final database = await db;
    final rows = await database.query(
      'messages',
      where: 'contactId = ?',
      whereArgs: [contactId],
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : Message.fromMap(rows.first);
  }

  Future<void> updateMessageStatus(String msgId, MessageStatus status) async {
    final database = await db;
    await database.update(
      'messages',
      {'status': status.index},
      where: 'id = ?',
      whereArgs: [msgId],
    );
  }

  Future<void> clearConversation(String contactId) async {
    final database = await db;
    await database
        .delete('messages', where: 'contactId = ?', whereArgs: [contactId]);
  }
}
