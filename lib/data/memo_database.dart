import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/memo_models.dart';

/// 本地离线 SQLite 数据库层（v2：移除网状关联表，升级为单卡纵向追加进展表）
class MemoDatabase {
  static MemoDatabase? _instance;
  static bool _ffiInitialized = false;
  final Database _db;
  static final Random _rng = Random();

  MemoDatabase._(this._db);

  static Future<MemoDatabase> instance() async {
    if (_instance != null) return _instance!;
    _ensureDesktopFfi();
    final dbDir = await getDatabasesPath();
    final fullPath = p.join(dbDir, 'memo_personal_v1.db');
    final db = await openDatabase(
      fullPath,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    _instance = MemoDatabase._(db);
    return _instance!;
  }

  /// 供单元测试使用的独立内存数据库入口
  static Future<MemoDatabase> openInMemoryForTest() async {
    _ensureDesktopFfi();
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return MemoDatabase._(db);
  }

  static void _ensureDesktopFfi() {
    if (_ffiInitialized) return;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  static String generateId(String prefix) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final salt = _rng.nextInt(0xFFFFF).toRadixString(16).padLeft(5, '0');
    return '${prefix}_${now}_$salt';
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        palette_index INTEGER NOT NULL,
        sort_order INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE memos (
        id TEXT PRIMARY KEY,
        content TEXT NOT NULL,
        category_id TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_memos_category ON memos(category_id)',
    );
    await db.execute(
      'CREATE INDEX idx_memos_created ON memos(created_at DESC)',
    );

    await _createFollowupsTable(db);

    // 初始化 5 个通俗易懂的默认莫奈分类（用户可随时重命名、改色、增删）
    final now = DateTime.now().millisecondsSinceEpoch;
    final defaults = [
      ('cat_idea', '灵感', 0, 0),
      ('cat_info', '信息', 1, 1),
      ('cat_life', '生活', 2, 2),
      ('cat_todo', '待办', 3, 3),
      ('cat_topic', '专题', 4, 4),
    ];
    final batch = db.batch();
    for (final item in defaults) {
      batch.insert('categories', {
        'id': item.$1,
        'name': item.$2,
        'palette_index': item.$3,
        'sort_order': item.$4,
        'created_at': now,
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('DROP TABLE IF EXISTS memo_edges');
      await _createFollowupsTable(db);
    }
  }

  static Future<void> _createFollowupsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS memo_followups (
        id TEXT PRIMARY KEY,
        memo_id TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_followups_memo ON memo_followups(memo_id, created_at ASC)',
    );
  }

  Future<void> close() async {
    await _db.close();
  }

  // ===================== 分类 CRUD =====================

  Future<List<MemoCategory>> getCategories() async {
    final rows = await _db.query(
      'categories',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(MemoCategory.fromMap).toList();
  }

  Future<MemoCategory> addCategory({
    required String name,
    required int paletteIndex,
  }) async {
    final existing = await getCategories();
    final nextOrder = existing.isEmpty
        ? 0
        : existing.map((c) => c.sortOrder).reduce(max) + 1;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cat = MemoCategory(
      id: generateId('cat'),
      name: name.trim(),
      paletteIndex: paletteIndex,
      sortOrder: nextOrder,
      createdAt: now,
    );
    await _db.insert('categories', cat.toMap());
    return cat;
  }

  Future<void> updateCategory(MemoCategory category) async {
    await _db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  /// 删除分类时，自动将该分类下的笔记退回「未分类」，不丢失任何笔记
  Future<void> deleteCategory(String categoryId) async {
    await _db.transaction((txn) async {
      await txn.update(
        'memos',
        {
          'category_id': null,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'category_id = ?',
        whereArgs: [categoryId],
      );
      await txn.delete(
        'categories',
        where: 'id = ?',
        whereArgs: [categoryId],
      );
    });
  }

  // ===================== 主笔记 CRUD =====================

  Future<MemoItem> addMemo(String content, {String? categoryId}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final item = MemoItem(
      id: generateId('memo'),
      content: content.trim(),
      categoryId: categoryId,
      createdAt: now,
      updatedAt: now,
    );
    await _db.insert('memos', item.toMap());
    return item;
  }

  Future<void> updateMemoContent(String memoId, String newContent) async {
    await _db.update(
      'memos',
      {
        'content': newContent.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [memoId],
    );
  }

  Future<void> assignCategory(String memoId, String? categoryId) async {
    await _db.update(
      'memos',
      {
        'category_id': categoryId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [memoId],
    );
  }

  Future<void> deleteMemo(String memoId) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'memo_followups',
        where: 'memo_id = ?',
        whereArgs: [memoId],
      );
      await txn.delete('memos', where: 'id = ?', whereArgs: [memoId]);
    });
  }

  /// 无损恢复刚刚上划删除的笔记（保留原创建时间与 ID）
  Future<void> restoreMemo(MemoItem item) async {
    await _db.insert(
      'memos',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MemoItem>> getAllMemos() async {
    final rows = await _db.query(
      'memos',
      orderBy: 'updated_at DESC, created_at DESC',
    );
    return rows.map(MemoItem.fromMap).toList();
  }

  Future<List<MemoItem>> getUncategorizedMemos() async {
    final rows = await _db.query(
      'memos',
      where: 'category_id IS NULL',
      orderBy: 'created_at ASC',
    );
    return rows.map(MemoItem.fromMap).toList();
  }

  // ===================== 单条笔记纵向「追加进展」 CRUD =====================

  Future<List<MemoFollowup>> getAllFollowups() async {
    final rows = await _db.query(
      'memo_followups',
      orderBy: 'created_at ASC',
    );
    return rows.map(MemoFollowup.fromMap).toList();
  }

  Future<List<MemoFollowup>> getFollowupsForMemo(String memoId) async {
    final rows = await _db.query(
      'memo_followups',
      where: 'memo_id = ?',
      whereArgs: [memoId],
      orderBy: 'created_at ASC',
    );
    return rows.map(MemoFollowup.fromMap).toList();
  }

  Future<MemoFollowup> addFollowup({
    required String memoId,
    required String content,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final followup = MemoFollowup(
      id: generateId('fup'),
      memoId: memoId,
      content: content.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _db.transaction((txn) async {
      await txn.insert('memo_followups', followup.toMap());
      await txn.update(
        'memos',
        {'updated_at': now},
        where: 'id = ?',
        whereArgs: [memoId],
      );
    });
    return followup;
  }

  Future<void> updateFollowup(String followupId, String newContent) async {
    await _db.update(
      'memo_followups',
      {
        'content': newContent.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [followupId],
    );
  }

  Future<void> deleteFollowup(String followupId) async {
    await _db.delete(
      'memo_followups',
      where: 'id = ?',
      whereArgs: [followupId],
    );
  }

  // ===================== 本地备份导出与导入恢复 (JSON) =====================

  Future<String> exportBackupJson() async {
    final categories = await getCategories();
    final memos = await getAllMemos();
    final followups = await getAllFollowups();

    final payload = {
      'app': 'MEMO',
      'schema_version': 2,
      'exported_at': DateTime.now().toIso8601String(),
      'categories': categories.map((c) => c.toMap()).toList(),
      'memos': memos.map((m) => m.toMap()).toList(),
      'followups': followups.map((f) => f.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<({int categoriesCount, int memosCount, int followupsCount})>
  importBackupJson(String jsonContent, {bool replaceAll = false}) async {
    final dynamic decoded = jsonDecode(jsonContent);
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'MEMO') {
      throw const FormatException('不是有效的 MEMO 备份文件格式');
    }

    final rawCategories = (decoded['categories'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final rawMemos = (decoded['memos'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final rawFollowups = (decoded['followups'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    await _db.transaction((txn) async {
      if (replaceAll) {
        await txn.delete('memo_followups');
        await txn.delete('memos');
        await txn.delete('categories');
      }

      const conflictAlg = ConflictAlgorithm.replace;
      for (final c in rawCategories) {
        await txn.insert(
          'categories',
          MemoCategory.fromMap(c).toMap(),
          conflictAlgorithm: conflictAlg,
        );
      }
      for (final m in rawMemos) {
        await txn.insert(
          'memos',
          MemoItem.fromMap(m).toMap(),
          conflictAlgorithm: conflictAlg,
        );
      }
      for (final f in rawFollowups) {
        await txn.insert(
          'memo_followups',
          MemoFollowup.fromMap(f).toMap(),
          conflictAlgorithm: conflictAlg,
        );
      }
    });

    return (
      categoriesCount: rawCategories.length,
      memosCount: rawMemos.length,
      followupsCount: rawFollowups.length,
    );
  }
}
