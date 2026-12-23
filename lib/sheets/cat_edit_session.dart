import '../models.dart';
import '../store.dart';

const catColors = <String>[
  '#3fbf7c', '#f5923e', '#f06595', '#22b8cf', '#3d8bfd', '#845ef7',
  '#20c997', '#ff6b6b', '#f59f00', '#7c6cf5', '#868e96', '#495057',
];

/// 分类草稿：弹层里改的都只是草稿，点「保存」才写回 Store
class CatDraft {
  CatDraft({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.kind,
    this.parentId,
    this.sort = 0,
    this.isNew = false,
    this.deleted = false,
  });

  final String id;
  String name;
  String icon;
  String color;
  RecKind kind;
  String? parentId;
  int sort;
  bool isNew;
  bool deleted;

  static CatDraft fromCat(Cat c) => CatDraft(
        id: c.id,
        name: c.name,
        icon: c.icon,
        color: c.color,
        kind: c.kind,
        parentId: c.parentId,
        sort: c.sort,
      );

  static CatDraft fresh({required RecKind kind, String? parentId, int sort = 0}) => CatDraft(
        id: Store.I.newCatId(),
        name: '',
        icon: '其他',
        color: catColors.first,
        kind: kind,
        parentId: parentId,
        sort: sort,
        isNew: true,
      );

  CatDraft copy() => CatDraft(
        id: id,
        name: name,
        icon: icon,
        color: color,
        kind: kind,
        parentId: parentId,
        sort: sort,
        isNew: isNew,
        deleted: deleted,
      );

  String get sig => '$id|$name|$icon|$color|${kind.name}|$parentId|$deleted';

  Cat toCat() => Cat(id: id, name: name, icon: icon, color: color, kind: kind, parentId: parentId, sort: sort);
}

/// 分类编辑会话：一次弹层里的全部改动都留在草稿里，
/// 只有 [commit] 才一次性写回 Store（增/删/改都按「保存」生效）。
class CatEditSession {
  CatEditSession({
    required CatDraft root,
    List<CatDraft> children = const <CatDraft>[],
    required this.topLevel,
  })  : _root = root.copy(),
        _kids = children.map((e) => e.copy()).toList() {
    _initial = signature;
  }

  final CatDraft _root;
  final List<CatDraft> _kids;

  /// true = 顶级编辑（保存时写回 Store）；false = 子分类编辑（保存时把草稿交回父级）
  final bool topLevel;

  late final String _initial;

  CatDraft get root => _root;

  /// 含已标记删除的子分类（按原顺序，UI 用下标定位）
  List<CatDraft> get kids => List<CatDraft>.unmodifiable(_kids);

  /// 未删除的子分类（界面展示用）
  List<CatDraft> get visibleKids => _kids.where((e) => !e.deleted).toList();

  int get visibleChildCount => _kids.where((e) => !e.deleted).length;

  bool get isSub => _root.parentId != null;
  bool get isEdit => !_root.isNew;
  bool get rootDeleted => _root.deleted;

  String get signature => <String>[_root.sig, ..._kids.map((e) => e.sig)].join('||');

  bool get dirty => signature != _initial;

  void markRootDeleted() => _root.deleted = true;

  void undoRootDeleted() => _root.deleted = false;

  void rename(String v) => _root.name = v;

  /// 应用子分类弹层的结果；返回 true 表示草稿发生了变化。
  bool applyChildEdit(int i, CatDraft? r) {
    if (i < 0 || i >= _kids.length) return false;
    if (r == null) return false; // 取消 / 未保存
    final d = _kids[i];
    if (r.deleted) {
      // 新增但还没落库的子分类：直接从草稿里拿掉，别留下幽灵条目
      if (d.isNew) {
        _kids.removeAt(i);
      } else {
        d.deleted = true;
      }
      return true;
    }
    d
      ..name = r.name
      ..icon = r.icon
      ..color = r.color
      ..kind = r.kind
      ..sort = r.sort
      ..deleted = false;
    return true;
  }

  bool addChild(CatDraft d) {
    if (d.deleted || d.name.trim().isEmpty) return false;
    d.name = d.name.trim();
    d.sort = _kids.length;
    _kids.add(d);
    return true;
  }

  /// 点子分类 chip 上的 ×：草稿里先隐藏，保存时才真正删除
  bool dropChild(int i) {
    if (i < 0 || i >= _kids.length) return false;
    final d = _kids[i];
    if (d.isNew) {
      _kids.removeAt(i);
    } else {
      d.deleted = true;
    }
    return true;
  }

  /// 草稿落库。返回真正写入的分类条数（0 = 无变化）。
  int commit() {
    if (!topLevel) return 0;
    final store = Store.I;
    final upserts = <Cat>[];
    final removes = <String>[];

    if (_root.deleted) {
      if (!_root.isNew) removes.add(_root.id);
    } else {
      _root.name = _root.name.trim();
      if (_root.name.isNotEmpty) upserts.add(_root.toCat());
    }

    // 大分类被删掉时，子分类跟着一起走，不再单独提交
    if (!_root.deleted && !isSub) {
      var order = 0;
      for (final k in _kids) {
        if (k.deleted) {
          if (!k.isNew) removes.add(k.id);
          continue;
        }
        k.name = k.name.trim();
        if (k.name.isEmpty) continue;
        k.sort = order++;
        upserts.add(k.toCat());
      }
    }

    return store.applyCatEdits(upserts: upserts, removeIds: removes);
  }
}
