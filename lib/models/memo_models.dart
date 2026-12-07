import '../theme/monet_theme.dart';

/// 莫奈色块分类模型（内置 8 款色板，支持自由增删改）
class MemoCategory {
  final String id;
  final String name;
  final int paletteIndex;
  final int sortOrder;
  final int createdAt;

  const MemoCategory({
    required this.id,
    required this.name,
    required this.paletteIndex,
    required this.sortOrder,
    required this.createdAt,
  });

  MonetSwatch get swatch => MonetPalette.of(paletteIndex);

  MemoCategory copyWith({
    String? id,
    String? name,
    int? paletteIndex,
    int? sortOrder,
    int? createdAt,
  }) {
    return MemoCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      paletteIndex: paletteIndex ?? this.paletteIndex,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'palette_index': paletteIndex,
    'sort_order': sortOrder,
    'created_at': createdAt,
  };

  factory MemoCategory.fromMap(Map<String, dynamic> map) {
    return MemoCategory(
      id: map['id'] as String,
      name: map['name'] as String,
      paletteIndex: (map['palette_index'] as num).toInt(),
      sortOrder: (map['sort_order'] as num).toInt(),
      createdAt: (map['created_at'] as num).toInt(),
    );
  }
}

/// 单条主笔记模型
/// 当 [categoryId] 为 null 时，代表处于「未分类」状态
class MemoItem {
  final String id;
  final String content;
  final String? categoryId;
  final int createdAt;
  final int updatedAt;

  const MemoItem({
    required this.id,
    required this.content,
    required this.categoryId,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isUncategorized => categoryId == null;

  MemoItem copyWith({
    String? id,
    String? content,
    String? categoryId,
    bool clearCategory = false,
    int? createdAt,
    int? updatedAt,
  }) {
    return MemoItem(
      id: id ?? this.id,
      content: content ?? this.content,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'content': content,
    'category_id': categoryId,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory MemoItem.fromMap(Map<String, dynamic> map) {
    return MemoItem(
      id: map['id'] as String,
      content: map['content'] as String,
      categoryId: map['category_id'] as String?,
      createdAt: (map['created_at'] as num).toInt(),
      updatedAt: (map['updated_at'] as num).toInt(),
    );
  }
}

/// 单条笔记下的「纵向追加进展」模型（按时间先后挂接在主笔记下方）
class MemoFollowup {
  final String id;
  final String memoId;
  final String content;
  final int createdAt;
  final int updatedAt;

  const MemoFollowup({
    required this.id,
    required this.memoId,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
  });

  MemoFollowup copyWith({
    String? id,
    String? memoId,
    String? content,
    int? createdAt,
    int? updatedAt,
  }) {
    return MemoFollowup(
      id: id ?? this.id,
      memoId: memoId ?? this.memoId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'memo_id': memoId,
    'content': content,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory MemoFollowup.fromMap(Map<String, dynamic> map) {
    return MemoFollowup(
      id: map['id'] as String,
      memoId: map['memo_id'] as String,
      content: map['content'] as String,
      createdAt: (map['created_at'] as num).toInt(),
      updatedAt: (map['updated_at'] as num).toInt(),
    );
  }
}
