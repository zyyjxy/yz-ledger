enum RecKind { expense, income }

/// 分类（两级：parentId 为空 = 大类，否则是子分类）
class Cat {
  Cat({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.kind,
    this.parentId,
    this.sort = 0,
  });

  final String id;
  String name;
  String icon; // 图标名，对应 assets/icost/category/<icon>.webp
  String color; // #rrggbb
  RecKind kind;
  String? parentId;
  int sort;

  bool get isSub => parentId != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'kind': kind.name,
        'parentId': parentId,
        'sort': sort,
      };

  static Cat fromJson(Map<String, dynamic> j) => Cat(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        icon: j['icon'] as String? ?? '其他',
        color: j['color'] as String? ?? '#3fbf7c',
        kind: (j['kind'] as String? ?? 'expense') == 'income' ? RecKind.income : RecKind.expense,
        parentId: j['parentId'] as String?,
        sort: (j['sort'] as num?)?.toInt() ?? 0,
      );
}

/// 资金账户 / 负债
class Acc {
  Acc({
    required this.id,
    required this.name,
    required this.icon,
    required this.liability,
    this.initial = 0,
    this.sort = 0,
    this.notCounted = false,
    this.note = '',
  });

  final String id;
  String name;
  String icon; // 图标名，对应 assets/icost/asset_icons/account_<icon>.webp
  bool liability;
  int initial; // 期初，分
  int sort;

  /// 不计入收支：用这个账户记账时默认「不计收支」，只影响账户余额，不进总额统计
  bool notCounted;

  /// 账户备注（选填，不限字数）
  String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'liability': liability,
        'initial': initial,
        'sort': sort,
        'notCounted': notCounted,
        'note': note,
      };

  static Acc fromJson(Map<String, dynamic> j) => Acc(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        icon: j['icon'] as String? ?? '现金钱包',
        liability: j['liability'] as bool? ?? false,
        initial: (j['initial'] as num?)?.toInt() ?? 0,
        sort: (j['sort'] as num?)?.toInt() ?? 0,
        notCounted: j['notCounted'] as bool? ?? false,
        note: j['note'] as String? ?? '',
      );
}

/// 备忘录分类（两级：parentId 为空 = 大类，否则是小类）
class MemoCat {
  MemoCat({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.parentId,
    this.sort = 0,
  });

  final String id;
  String name;
  String icon;
  String color;
  String? parentId;
  int sort;

  bool get isSub => parentId != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'parentId': parentId,
        'sort': sort,
      };

  static MemoCat fromJson(Map<String, dynamic> j) => MemoCat(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        icon: j['icon'] as String? ?? '其他',
        color: j['color'] as String? ?? '#3fbf7c',
        parentId: j['parentId'] as String?,
        sort: (j['sort'] as num?)?.toInt() ?? 0,
      );
}

/// 一条备忘录
class Memo {
  Memo({
    required this.id,
    this.title = '',
    this.content = '',
    this.catId,
    this.subId,
    this.catName = '',
    this.subName = '',
    this.catIcon = '其他',
    this.catColor = '#3fbf7c',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  String title;
  String content;
  String? catId;
  String? subId;
  String catName;
  String subName;
  String catIcon;
  String catColor;
  DateTime createdAt;
  DateTime updatedAt;

  String get displayName => catName.isEmpty ? '未分类' : (subName.isEmpty ? catName : '$catName · $subName');

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'catId': catId,
        'subId': subId,
        'catName': catName,
        'subName': subName,
        'catIcon': catIcon,
        'catColor': catColor,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
      };

  static Memo fromJson(Map<String, dynamic> j) {
    final created = DateTime.fromMillisecondsSinceEpoch((j['createdAt'] as num?)?.toInt() ?? 0);
    return Memo(
      id: j['id'] as String,
      title: j['title'] as String? ?? '',
      content: j['content'] as String? ?? '',
      catId: j['catId'] as String?,
      subId: j['subId'] as String?,
      catName: j['catName'] as String? ?? '',
      subName: j['subName'] as String? ?? '',
      catIcon: j['catIcon'] as String? ?? '其他',
      catColor: j['catColor'] as String? ?? '#3fbf7c',
      createdAt: created,
      updatedAt: DateTime.fromMillisecondsSinceEpoch((j['updatedAt'] as num?)?.toInt() ?? created.millisecondsSinceEpoch),
    );
  }
}

/// 一笔账
class Rec {
  Rec({
    required this.id,
    required this.kind,
    required this.amount,
    required this.time,
    this.catId,
    this.subId,
    this.catName = '',
    this.subName = '',
    this.catIcon = '其他',
    this.catColor = '#3fbf7c',
    this.accId = '',
    this.accName = '',
    this.note = '',
    this.excluded = false,
    this.images = const <String>[],
  });

  final String id;
  RecKind kind;
  int amount; // 分，恒为正
  String? catId;
  String? subId;
  String catName;
  String subName;
  String catIcon;
  String catColor;
  String accId;
  String accName;
  String note;

  /// 不计入收支统计：仍显示在明细里，但不参与总额 / 图表 / 日均；账户余额照常变化
  bool excluded;

  /// 附件图片：应用文档目录 images/ 下的文件名，最多 6 张
  List<String> images;
  DateTime time;

  String get displayName => subName.isEmpty ? catName : '$catName · $subName';

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'amount': amount,
        'catId': catId,
        'subId': subId,
        'catName': catName,
        'subName': subName,
        'catIcon': catIcon,
        'catColor': catColor,
        'accId': accId,
        'accName': accName,
        'note': note,
        'excluded': excluded,
        'images': images,
        'time': time.millisecondsSinceEpoch,
      };

  static Rec fromJson(Map<String, dynamic> j) => Rec(
        id: j['id'] as String,
        kind: (j['kind'] as String? ?? 'expense') == 'income' ? RecKind.income : RecKind.expense,
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        catId: j['catId'] as String?,
        subId: j['subId'] as String?,
        catName: j['catName'] as String? ?? '',
        subName: j['subName'] as String? ?? '',
        catIcon: j['catIcon'] as String? ?? '其他',
        catColor: j['catColor'] as String? ?? '#3fbf7c',
        accId: j['accId'] as String? ?? '',
        accName: j['accName'] as String? ?? '',
        note: j['note'] as String? ?? '',
        excluded: j['excluded'] as bool? ?? false,
        images: (j['images'] as List?)?.map((e) => e.toString()).toList(growable: true) ?? <String>[],
        time: DateTime.fromMillisecondsSinceEpoch((j['time'] as num?)?.toInt() ?? 0),
      );
}
