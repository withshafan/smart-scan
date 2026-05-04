import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/document.dart';
import '../models/category.dart';

class DatabaseService {
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'smartscan.db');

    return await openDatabase(
      path,
      version: 3, // bumped version
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE documents (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            extractedText TEXT NOT NULL,
            category TEXT NOT NULL,
            imagePath TEXT NOT NULL,
            cloudImageUrl TEXT,
            firestoreId TEXT,
            createdAt TEXT NOT NULL,
            pageCount INTEGER DEFAULT 1,
            tags TEXT DEFAULT '',
            isSynced INTEGER DEFAULT 0,
            userId TEXT,
            isDeleted INTEGER DEFAULT 0,
            deletedAt TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE categories (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            color TEXT NOT NULL,
            documentCount INTEGER DEFAULT 0,
            isDefault INTEGER DEFAULT 0
          )
        ''');

        await _insertDefaultCategories(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE documents ADD COLUMN userId TEXT');
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE documents ADD COLUMN isDeleted INTEGER DEFAULT 0',
          );
          await db.execute('ALTER TABLE documents ADD COLUMN deletedAt TEXT');
        }
      },
    );
  }

  Future<void> _insertDefaultCategories(Database db) async {
    final defaults = [
      Category(
        id: '1',
        name: 'Receipt',
        icon: 'receipt_long',
        color: '#4CAF50',
        isDefault: true,
      ),
      Category(
        id: '2',
        name: 'ID Document',
        icon: 'badge',
        color: '#2196F3',
        isDefault: true,
      ),
      Category(
        id: '3',
        name: 'Form',
        icon: 'description',
        color: '#FF9800',
        isDefault: true,
      ),
      Category(
        id: '4',
        name: 'Letter',
        icon: 'mail',
        color: '#9C27B0',
        isDefault: true,
      ),
      Category(
        id: '5',
        name: 'Other',
        icon: 'folder',
        color: '#607D8B',
        isDefault: true,
      ),
    ];

    for (final cat in defaults) {
      await db.insert(
        'categories',
        cat.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  // ---------- Document CRUD ----------
  Future<void> saveDocument(Document doc) async {
    final db = await database;
    await db.insert(
      'documents',
      doc.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _updateCategoryCount(db, doc.category);
  }

  Future<List<Document>> getDocuments({
    String? category,
    String? searchQuery,
    required String? userId,
    bool includeDeleted = false,
  }) async {
    if (userId == null) return [];

    final db = await database;
    String sql = 'SELECT * FROM documents WHERE userId = ?';
    List<dynamic> whereArgs = [userId];

    if (!includeDeleted) {
      sql += ' AND isDeleted = 0';
    }

    if (category != null && category.isNotEmpty) {
      sql += ' AND category = ?';
      whereArgs.add(category);
    }

    if (searchQuery != null && searchQuery.isNotEmpty) {
      sql += ' AND (title LIKE ? OR extractedText LIKE ?)';
      whereArgs.add('%$searchQuery%');
      whereArgs.add('%$searchQuery%');
    }

    sql += ' ORDER BY createdAt DESC';

    final List<Map<String, dynamic>> maps = await db.rawQuery(sql, whereArgs);
    return maps.map((map) => Document.fromMap(map)).toList();
  }

  Future<List<Document>> getDeletedDocuments(String userId) async {
    final db = await database;
    final maps = await db.query(
      'documents',
      where: 'userId = ? AND isDeleted = 1',
      whereArgs: [userId],
      orderBy: 'deletedAt DESC',
    );
    return maps.map((map) => Document.fromMap(map)).toList();
  }

  Future<Document?> getDocumentById(String id) async {
    final db = await database;
    final maps = await db.query('documents', where: 'id = ?', whereArgs: [id]);
    if (maps.isNotEmpty) return Document.fromMap(maps.first);
    return null;
  }

  Future<void> updateDocument(Document doc) async {
    final db = await database;
    await db.update(
      'documents',
      doc.toMap(),
      where: 'id = ?',
      whereArgs: [doc.id],
    );
    await _updateCategoryCount(db, doc.category);
  }

  /// Soft delete – moves to trash
  Future<void> softDeleteDocument(String id) async {
    final db = await database;
    await db.update(
      'documents',
      {'isDeleted': 1, 'deletedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Restore from trash
  Future<void> restoreDocument(String id) async {
    final db = await database;
    await db.update(
      'documents',
      {'isDeleted': 0, 'deletedAt': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Permanently delete from database
  Future<void> deleteDocumentPermanently(String id) async {
    final db = await database;
    final doc = await getDocumentById(id);
    await db.delete('documents', where: 'id = ?', whereArgs: [id]);
    if (doc != null) await _updateCategoryCount(db, doc.category);
  }

  /// Delete expired trash (older than 30 days)
  Future<void> deleteExpiredTrash() async {
    final db = await database;
    final threshold = DateTime.now().subtract(const Duration(days: 30));
    await db.delete(
      'documents',
      where: 'isDeleted = 1 AND deletedAt < ?',
      whereArgs: [threshold.toIso8601String()],
    );
  }

  /// Returns all documents that belong to a specific user and are NOT synced yet
  Future<List<Document>> getUnsyncedDocuments(String userId) async {
    final db = await database;
    final maps = await db.query(
      'documents',
      where: 'userId = ? AND isSynced = 0',
      whereArgs: [userId],
    );
    return maps.map((map) => Document.fromMap(map)).toList();
  }

  // ---------- Category CRUD (unchanged) ----------
  Future<List<Category>> getCategories() async {
    final db = await database;
    final maps = await db.query('categories');
    return maps.map((map) => Category.fromMap(map)).toList();
  }

  Future<void> addCategory(Category category) async {
    final db = await database;
    await db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateCategory(Category category) async {
    final db = await database;
    await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<void> deleteCategory(String id) async {
    final db = await database;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> _updateCategoryCount(Database db, String categoryName) async {
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM documents WHERE category = ? AND isDeleted = 0',
            [categoryName],
          ),
        ) ??
        0;
    await db.update(
      'categories',
      {'documentCount': count},
      where: 'name = ?',
      whereArgs: [categoryName],
    );
  }
}
