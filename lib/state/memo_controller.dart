import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/memo_database.dart';
import '../models/memo_models.dart';
import '../theme/monet_theme.dart';

/// 全局状态控制器（连接本地 SQLite 与「新建 · 未分类 · 全部」三大视图）
class MemoController extends ChangeNotifier {
  final MemoDatabase _db;

  List<MemoCategory> _categories = [];
  List<MemoItem> _uncategorizedMemos = [];
  List<MemoItem> _allMemos = [];
  Map<String, List<MemoFollowup>> _followupsByMemo = {};

  String? _selectedCategoryId;
  String _searchQuery = '';
  int _activeTabIndex = 0; // 0: 新建, 1: 未分类, 2: 全部
  int _capturePulse = 0; // 用于触发底栏角标弹性动画

  MemoController(this._db);

  int get activeTabIndex => _activeTabIndex;
  int get capturePulse => _capturePulse;
  List<MemoCategory> get categories => _categories;
  List<MemoItem> get uncategorizedMemos => _uncategorizedMemos;
  List<MemoItem> get allMemos => _allMemos;
  String? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;

  Map<String, MemoCategory> get categoryById => {
    for (final c in _categories) c.id: c,
  };

  MemoItem? memoById(String id) {
    for (final m in _allMemos) {
      if (m.id == id) return m;
    }
    return null;
  }

  List<MemoFollowup> followupsOf(String memoId) =>
      _followupsByMemo[memoId] ?? const [];

  MonetSwatch? swatchForMemo(MemoItem memo) {
    if (memo.categoryId == null) return null;
    return categoryById[memo.categoryId]?.swatch;
  }

  String categoryNameOf(MemoItem memo) {
    if (memo.categoryId == null) return '未分类';
    return categoryById[memo.categoryId]?.name ?? '未分类';
  }

  /// 各分类下的笔记数量
  Map<String, int> get categoryCounts {
    final counts = <String, int>{};
    for (final m in _allMemos) {
      if (m.categoryId != null) {
        counts[m.categoryId!] = (counts[m.categoryId!] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// 「全部」页按当前分类色块与搜索词过滤后的结果（支持搜主内容与追加进展内容）
  List<MemoItem> get visibleMemos {
    final q = _searchQuery.trim().toLowerCase();
    return _allMemos.where((m) {
      if (_selectedCategoryId != null && m.categoryId != _selectedCategoryId) {
        return false;
      }
      if (q.isEmpty) return true;
      if (m.content.toLowerCase().contains(q)) return true;
      final fups = _followupsByMemo[m.id];
      if (fups != null &&
          fups.any((f) => f.content.toLowerCase().contains(q))) {
        return true;
      }
      return false;
    }).toList();
  }

  void setTabIndex(int index) {
    if (_activeTabIndex == index) return;
    _activeTabIndex = index;
    notifyListeners();
  }

  Future<void> refresh() async {
    _categories = await _db.getCategories();
    if (_selectedCategoryId != null &&
        !_categories.any((c) => c.id == _selectedCategoryId)) {
      _selectedCategoryId = null;
    }
    _uncategorizedMemos = await _db.getUncategorizedMemos();
    _allMemos = await _db.getAllMemos();

    final allFollowups = await _db.getAllFollowups();
    final grouped = <String, List<MemoFollowup>>{};
    for (final f in allFollowups) {
      grouped.putIfAbsent(f.memoId, () => []).add(f);
    }
    _followupsByMemo = grouped;
    notifyListeners();
  }

  void setCategoryFilter(String? categoryId) {
    if (_selectedCategoryId == categoryId) return;
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  // ===================== 新建与编辑笔记 =====================

  Future<MemoItem> quickCapture(String content) async {
    final created = await _db.addMemo(content);
    _capturePulse++;
    await refresh();
    return created;
  }

  Future<void> updateContent(String memoId, String content) async {
    await _db.updateMemoContent(memoId, content);
    await refresh();
  }

  Future<void> classifyMemo(String memoId, String? categoryId) async {
    await _db.assignCategory(memoId, categoryId);
    await refresh();
  }

  Future<void> removeMemo(String memoId) async {
    await _db.deleteMemo(memoId);
    await refresh();
  }

  Future<void> restoreDeletedMemo(MemoItem item) async {
    await _db.restoreMemo(item);
    await refresh();
  }

  // ===================== 纵向「追加进展」动作 =====================

  Future<MemoFollowup> addFollowup(String memoId, String content) async {
    final created = await _db.addFollowup(memoId: memoId, content: content);
    await refresh();
    return created;
  }

  Future<void> editFollowup(String followupId, String content) async {
    await _db.updateFollowup(followupId, content);
    await refresh();
  }

  Future<void> removeFollowup(String followupId) async {
    await _db.deleteFollowup(followupId);
    await refresh();
  }

  // ===================== 分类管理动作 =====================

  Future<void> createCategory(String name, int paletteIndex) async {
    await _db.addCategory(name: name, paletteIndex: paletteIndex);
    await refresh();
  }

  Future<void> editCategory(MemoCategory updated) async {
    await _db.updateCategory(updated);
    await refresh();
  }

  Future<void> removeCategory(String categoryId) async {
    await _db.deleteCategory(categoryId);
    await refresh();
  }

  // ===================== 备份导出与恢复 =====================

  Future<String> exportBackupToFileAndShare() async {
    final jsonStr = await _db.exportBackupJson();
    final dir = await getApplicationDocumentsDirectory();
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final filePath = p.join(dir.path, 'memo_backup_$stamp.json');
    final file = File(filePath);
    await file.writeAsString(jsonStr, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath, mimeType: 'application/json')],
        subject: 'MEMO 备份 ($stamp)',
      ),
    );
    return filePath;
  }

  Future<String> getRawBackupJson() => _db.exportBackupJson();

  Future<({int categoriesCount, int memosCount, int followupsCount})?>
  pickAndImportBackup({bool replaceAll = false}) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked.isEmpty) return null;

    final content = utf8.decode(await picked.single.readAsBytes());
    final result = await _db.importBackupJson(content, replaceAll: replaceAll);
    await refresh();
    return result;
  }

  Future<({int categoriesCount, int memosCount, int followupsCount})>
  importRawBackupJson(String jsonContent, {bool replaceAll = false}) async {
    final result = await _db.importBackupJson(
      jsonContent,
      replaceAll: replaceAll,
    );
    await refresh();
    return result;
  }
}
