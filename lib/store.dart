import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

class Breakdown {
  Breakdown({
    required this.catId,
    required this.name,
    required this.icon,
    required this.color,
    required this.amount,
    required this.count,
  });
  final String catId;
  final String name;
  final String icon;
  final String color;
  final int amount;
  final int count;
}

class MonthTotals {
  const MonthTotals(this.expense, this.income);
  final int expense;
  final int income;
  int get net => income - expense;
}

class AssetsSummary {
  const AssetsSummary(this.assets, this.debts);
  final int assets;
  final int debts;
  int get net => assets - debts;
}

/// 某月某账户的流水合计
class AccFlow {
  const AccFlow({
    required this.acc,
    required this.expense,
    required this.income,
    required this.count,
    this.excluded = 0,
  });
  final Acc acc;
  final int expense;
  final int income;

  /// 该范围内用这个账户记的笔数（含不计收支的）
  final int count;

  /// 其中「不计收支」的笔数
  final int excluded;

  int get net => income - expense;

  /// 普通账户跳过的笔数（这些笔只改余额，不进支出/入账）
  int get skipped => acc.notCounted ? 0 : excluded;
}

class Store extends ChangeNotifier {
  Store._();
  static final Store I = Store._();

  final List<Rec> _recs = [];
  final List<Cat> _cats = [];
  final List<Acc> _accs = [];
  final List<Memo> _memos = [];
  final List<MemoCat> _memoCats = [];
  bool _memoEnabled = true;
  String _updateUrl = '';
  bool _loaded = false;
  File? _file;
  Directory? _imgDir;

  List<Rec> get records => List.unmodifiable(_recs);
  List<Cat> get cats => List.unmodifiable(_cats);
  List<Acc> get accs => List.unmodifiable(_accs);
  List<Memo> get memos => List.unmodifiable(_memos);
  List<MemoCat> get memoCats => List.unmodifiable(_memoCats);
  bool get memoEnabled => _memoEnabled;
  String get updateUrl => _updateUrl;
  bool get loaded => _loaded;

  String _id() => '${DateTime.now().microsecondsSinceEpoch}${_seq++}';
  int _seq = 0;

  /* ---------------- 初始化 / 持久化 ---------------- */

  Future<void> init() async {
    if (_loaded) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      _file = File('${dir.path}/ledger_data.json');
      _imgDir = Directory('${dir.path}/images');
      try {
        if (!await _imgDir!.exists()) await _imgDir!.create(recursive: true);
      } catch (e) {
        debugPrint('mkdir images failed: $e');
      }
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        final j = jsonDecode(raw) as Map<String, dynamic>;
        for (final e in (j['cats'] as List? ?? [])) {
          _cats.add(Cat.fromJson(e as Map<String, dynamic>));
        }
        for (final e in (j['accs'] as List? ?? [])) {
          _accs.add(Acc.fromJson(e as Map<String, dynamic>));
        }
        for (final e in (j['recs'] as List? ?? [])) {
          _recs.add(Rec.fromJson(e as Map<String, dynamic>));
        }
        final rawMemoCats = j['memoCats'];
        for (final e in (rawMemoCats as List? ?? const [])) {
          _memoCats.add(MemoCat.fromJson(e as Map<String, dynamic>));
        }
        // 老版本的数据文件没有备忘录字段：首次升级时补一套默认分类；之后即使清空也不再自动补
        _memoCatsSeeded = rawMemoCats != null;
        for (final e in (j['memos'] as List? ?? const [])) {
          _memos.add(Memo.fromJson(e as Map<String, dynamic>));
        }
        _memoEnabled = j['memoEnabled'] as bool? ?? true;
        _updateUrl = j['updateUrl'] as String? ?? '';
      }
    } catch (e) {
      debugPrint('load failed: $e');
      // 文件损坏：改名备份，避免下次启动继续读到坏数据
      try {
        final f = _file;
        if (f != null && await f.exists()) {
          final ts = DateTime.now().millisecondsSinceEpoch;
          await f.rename('${f.path}.corrupt-$ts');
        }
      } catch (e2) {
        debugPrint('rename corrupt failed: $e2');
      }
    }
    if (_cats.isEmpty) _seedCats();
    if (_accs.isEmpty) _seedAccs();
    if (!_memoCatsSeeded) _seedMemoCats();
    if (_recs.isEmpty && !(_file?.existsSync() ?? false)) _seedRecs();
    _loaded = true;
    notifyListeners();
    if (!(_file?.existsSync() ?? false)) await save();
  }

  Future<void> _writeChain = Future<void>.value();

  /// 串行 + 原子写入：先写 .tmp 再 rename，避免并发写导致文件被截断/撕裂
  Future<void> save() {
    final f = _file;
    if (f == null) return Future<void>.value();
    final String payload;
    try {
      final j = {
        'v': 1,
        'cats': _cats.map((e) => e.toJson()).toList(),
        'accs': _accs.map((e) => e.toJson()).toList(),
        'recs': _recs.map((e) => e.toJson()).toList(),
        'memoCats': _memoCats.map((e) => e.toJson()).toList(),
        'memos': _memos.map((e) => e.toJson()).toList(),
        'memoEnabled': _memoEnabled,
        'updateUrl': _updateUrl,
      };
      payload = jsonEncode(j);
    } catch (e) {
      debugPrint('encode failed: $e');
      return Future<void>.value();
    }
    _writeChain = _writeChain.then((_) async {
      try {
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(payload, flush: true);
        await tmp.rename(f.path);
      } catch (e) {
        debugPrint('save failed: $e');
      }
    });
    return _writeChain;
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert({
        'v': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'cats': _cats.map((e) => e.toJson()).toList(),
        'accs': _accs.map((e) => e.toJson()).toList(),
        'recs': _recs.map((e) => e.toJson()).toList(),
        'memoCats': _memoCats.map((e) => e.toJson()).toList(),
        'memos': _memos.map((e) => e.toJson()).toList(),
        'memoEnabled': _memoEnabled,
        'updateUrl': _updateUrl,
      });

  /// 合并导入：按 id 去重
  int importJson(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    var added = 0;
    for (final e in (j['recs'] as List? ?? [])) {
      final r = Rec.fromJson(e as Map<String, dynamic>);
      if (!_recs.any((x) => x.id == r.id)) {
        _recs.add(r);
        added++;
      }
    }
    for (final e in (j['cats'] as List? ?? [])) {
      final c = Cat.fromJson(e as Map<String, dynamic>);
      if (!_cats.any((x) => x.id == c.id)) _cats.add(c);
    }
    for (final e in (j['accs'] as List? ?? [])) {
      final a = Acc.fromJson(e as Map<String, dynamic>);
      if (!_accs.any((x) => x.id == a.id)) _accs.add(a);
    }
    for (final e in (j['memoCats'] as List? ?? const [])) {
      final c = MemoCat.fromJson(e as Map<String, dynamic>);
      if (!_memoCats.any((x) => x.id == c.id)) _memoCats.add(c);
    }
    for (final e in (j['memos'] as List? ?? const [])) {
      final m = Memo.fromJson(e as Map<String, dynamic>);
      if (!_memos.any((x) => x.id == m.id)) _memos.add(m);
    }
    _recs.sort((a, b) => b.time.compareTo(a.time));
    save();
    notifyListeners();
    return added;
  }

  /* ---------------- 记录 ---------------- */

  List<Rec> recsInMonth(int y, int m, {RecKind? kind, String? catId, String? accId, String keyword = ''}) {
    final kw = keyword.trim();
    return _recs.where((r) {
      if (r.time.year != y || r.time.month != m) return false;
      if (kind != null && r.kind != kind) return false;
      if (catId != null && catId.isNotEmpty && r.catId != catId && r.subId != catId) return false;
      if (accId != null && accId.isNotEmpty && r.accId != accId) return false;
      if (kw.isNotEmpty) {
        final hay = '${r.catName}${r.subName}${r.note}${r.accName}';
        if (!hay.contains(kw)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.time.compareTo(a.time));
  }

  MonthTotals totalsInMonth(int y, int m) {
    var exp = 0;
    var inc = 0;
    for (final r in _recs) {
      if (r.excluded) continue;
      if (r.time.year != y || r.time.month != m) continue;
      if (r.kind == RecKind.expense) {
        exp += r.amount;
      } else {
        inc += r.amount;
      }
    }
    return MonthTotals(exp, inc);
  }

  /// 当月单笔金额最大的记录（不含「不计收支」）
  Rec? biggestRecInMonth(int y, int m, RecKind kind) {
    Rec? best;
    for (final r in _recs) {
      if (r.excluded || r.kind != kind) continue;
      if (r.time.year != y || r.time.month != m) continue;
      if (best == null || r.amount > best.amount) best = r;
    }
    return best;
  }

  /* ---------------- 附件图片 ---------------- */

  /// 图片文件；name 是 Rec.images 里存的相对文件名
  File? imageFile(String name) {
    final d = _imgDir;
    if (d == null || name.isEmpty) return null;
    return File('${d.path}/$name');
  }

  /// 把外部选中的图片复制进应用目录，返回文件名
  Future<String?> importImage(File src) async {
    final d = _imgDir;
    if (d == null) return null;
    var ext = '.jpg';
    final dot = src.path.lastIndexOf('.');
    if (dot >= 0 && src.path.length - dot <= 6) ext = src.path.substring(dot).toLowerCase();
    final name = 'img_${DateTime.now().microsecondsSinceEpoch}_${_seq++}$ext';
    try {
      if (!await d.exists()) await d.create(recursive: true);
      await src.copy('${d.path}/$name');
      return name;
    } catch (e) {
      debugPrint('import image failed: $e');
      return null;
    }
  }

  /// 删除图片文件（记录被删 / 编辑时移除）
  Future<void> deleteImages(Iterable<String> names) async {
    for (final n in names) {
      try {
        final f = imageFile(n);
        if (f != null && await f.exists()) await f.delete();
      } catch (e) {
        debugPrint('delete image failed: $e');
      }
    }
  }

  void addRec(Rec r) {
    _recs.add(r);
    _recs.sort((a, b) => b.time.compareTo(a.time));
    save();
    notifyListeners();
  }

  void updateRec(Rec r) {
    final i = _recs.indexWhere((x) => x.id == r.id);
    if (i >= 0) _recs[i] = r;
    _recs.sort((a, b) => b.time.compareTo(a.time));
    save();
    notifyListeners();
  }

  void removeRec(String id) {
    final gone = _recs.where((x) => x.id == id).toList();
    _recs.removeWhere((x) => x.id == id);
    for (final r in gone) {
      if (r.images.isNotEmpty) deleteImages(r.images);
    }
    save();
    notifyListeners();
  }

  Rec? recById(String id) {
    for (final r in _recs) {
      if (r.id == id) return r;
    }
    return null;
  }

  void clearRecs() {
    final all = [for (final r in _recs) ...r.images];
    _recs.clear();
    if (all.isNotEmpty) deleteImages(all);
    save();
    notifyListeners();
  }

  String newRecId() => _id();

  /* ---------------- 统计 ---------------- */

  List<Breakdown> breakdown(int y, int m, RecKind kind) {
    final map = <String, Breakdown>{};
    for (final r in _recs) {
      if (r.excluded) continue;
      if (r.time.year != y || r.time.month != m || r.kind != kind) continue;
      final key = r.catId ?? r.catName;
      final old = map[key];
      map[key] = Breakdown(
        catId: key,
        name: r.catName,
        icon: r.catIcon,
        color: r.catColor,
        amount: (old?.amount ?? 0) + r.amount,
        count: (old?.count ?? 0) + 1,
      );
    }
    final list = map.values.toList()..sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  /// 近 6 个月（含当月）的支出
  List<({String label, int amount, bool isCur})> trend6(int y, int m) {
    final out = <({String label, int amount, bool isCur})>[];
    for (var i = 5; i >= 0; i--) {
      final d = DateTime(y, m - i, 1);
      var sum = 0;
      for (final r in _recs) {
        if (r.kind != RecKind.expense || r.excluded) continue;
        if (r.time.year == d.year && r.time.month == d.month) sum += r.amount;
      }
      out.add((label: '${d.month}月', amount: sum, isCur: i == 0));
    }
    return out;
  }

  /// 当月「不计收支」的笔数：明细里仍然显示，但不进任何汇总
  int excludedCountInMonth(int y, int m, {RecKind? kind}) {
    var n = 0;
    for (final r in _recs) {
      if (!r.excluded) continue;
      if (r.time.year != y || r.time.month != m) continue;
      if (kind != null && r.kind != kind) continue;
      n++;
    }
    return n;
  }

  /// 某月有记账的天数（日均用）
  int daysWithRecords(int y, int m) {
    final set = <int>{};
    for (final r in _recs) {
      if (r.excluded) continue;
      if (r.time.year == y && r.time.month == m) set.add(r.time.day);
    }
    return set.length;
  }

  /* ---------------- 账户 ---------------- */

  int accBalance(Acc a) {
    var bal = a.initial;
    for (final r in _recs) {
      if (r.accId != a.id) continue;
      // 注意：不计收支的记录照样改变余额——钱确实动了，只是不进总额统计
      if (r.kind == RecKind.expense) {
        bal += a.liability ? r.amount : -r.amount;
      } else {
        bal += a.liability ? -r.amount : r.amount;
      }
    }
    return bal;
  }

  /// 某个账户的流水合计。
  ///
  /// 口径分两种：
  /// - 普通账户（notCounted == false）：跳过「不计收支」的条目，这些笔只改余额；
  /// - 账户本身不计收支（notCounted == true）：所有条目都算进支出 / 入账。
  ///
  /// 传 year + month 时只统计该月，不传就是全部记录。
  AccFlow accFlow(Acc a, {int? year, int? month}) {
    var expense = 0;
    var income = 0;
    var count = 0;
    var excluded = 0;
    for (final r in _recs) {
      if (r.accId != a.id) continue;
      if (year != null && month != null && (r.time.year != year || r.time.month != month)) continue;
      count++;
      if (r.excluded) {
        excluded++;
        if (!a.notCounted) continue;
      }
      if (r.kind == RecKind.expense) {
        expense += r.amount;
      } else {
        income += r.amount;
      }
    }
    return AccFlow(acc: a, expense: expense, income: income, count: count, excluded: excluded);
  }

  /// 某月各资金账户的实际流水（只统计该月）
  List<AccFlow> accFlowsInMonth(int y, int m) {
    final out = <AccFlow>[];
    for (final a in _accs) {
      final f = accFlow(a, year: y, month: m);
      if (f.count > 0) out.add(f);
    }
    out.sort((a, b) => b.expense.compareTo(a.expense));
    return out;
  }

  /// 某个账户的全部记录（按时间倒序）
  List<Rec> recsForAcc(String accId) =>
      _recs.where((r) => r.accId == accId).toList()..sort((a, b) => b.time.compareTo(a.time));

  AssetsSummary assetsSummary() {
    var assets = 0;
    var debts = 0;
    for (final a in _accs) {
      final b = accBalance(a);
      if (a.liability) {
        debts += b;
      } else {
        assets += b;
      }
    }
    return AssetsSummary(assets, debts);
  }

  List<Acc> get assetAccs => _accs.where((a) => !a.liability).toList()..sort((a, b) => a.sort.compareTo(b.sort));
  List<Acc> get debtAccs => _accs.where((a) => a.liability).toList()..sort((a, b) => a.sort.compareTo(b.sort));

  void addAcc(Acc a) {
    _accs.add(a);
    save();
    notifyListeners();
  }

  void updateAcc(Acc a) {
    final i = _accs.indexWhere((x) => x.id == a.id);
    if (i >= 0) _accs[i] = a;
    save();
    notifyListeners();
  }

  void removeAcc(String id) {
    _accs.removeWhere((x) => x.id == id);
    save();
    notifyListeners();
  }

  String newAccId() => _id();

  /* ---------------- 分类 ---------------- */

  List<Cat> parents(RecKind kind) =>
      _cats.where((c) => c.parentId == null && c.kind == kind).toList()..sort((a, b) => a.sort.compareTo(b.sort));

  List<Cat> children(String parentId) =>
      _cats.where((c) => c.parentId == parentId).toList()..sort((a, b) => a.sort.compareTo(b.sort));

  Cat? catById(String? id) {
    if (id == null) return null;
    for (final c in _cats) {
      if (c.id == id) return c;
    }
    return null;
  }

  void addCat(Cat c) {
    _cats.add(c);
    save();
    notifyListeners();
  }

  void updateCat(Cat c) {
    final i = _cats.indexWhere((x) => x.id == c.id);
    if (i >= 0) _cats[i] = c;
    save();
    notifyListeners();
  }

  void removeCat(String id) {
    _cats.removeWhere((x) => x.id == id || x.parentId == id);
    save();
    notifyListeners();
  }

  /// 分类批量落库：一次删除 + 一次写入，只触发一次通知。
  /// 删除一个大分类会连同它的子分类一起删掉；被删父类下的新增子类会被忽略。
  int applyCatEdits({
    List<Cat> upserts = const <Cat>[],
    List<String> removeIds = const <String>[],
  }) {
    var changed = 0;
    for (final id in removeIds) {
      final before = _cats.length;
      _cats.removeWhere((x) => x.id == id || x.parentId == id);
      changed += before - _cats.length;
    }
    final gone = removeIds.toSet();
    for (final c in upserts) {
      if (c.parentId != null && gone.contains(c.parentId)) continue;
      final i = _cats.indexWhere((x) => x.id == c.id);
      if (i >= 0) {
        if (_cats[i].name == c.name &&
            _cats[i].icon == c.icon &&
            _cats[i].color == c.color &&
            _cats[i].kind == c.kind &&
            _cats[i].parentId == c.parentId &&
            _cats[i].sort == c.sort) {
          continue;
        }
        _cats[i] = c;
      } else {
        _cats.add(c);
      }
      changed++;
    }
    if (changed > 0) {
      save();
      notifyListeners();
    }
    return changed;
  }

  String newCatId() => _id();

  /* ---------------- 备忘录 ---------------- */

  bool _memoCatsSeeded = false;

  /// 按最近修改时间倒序
  List<Memo> get memosSorted => List<Memo>.from(_memos)..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Memo? memoById(String id) {
    for (final m in _memos) {
      if (m.id == id) return m;
    }
    return null;
  }

  void addMemo(Memo m) {
    _memos.add(m);
    save();
    notifyListeners();
  }

  void updateMemo(Memo m) {
    final i = _memos.indexWhere((x) => x.id == m.id);
    if (i >= 0) _memos[i] = m;
    save();
    notifyListeners();
  }

  void removeMemo(String id) {
    _memos.removeWhere((x) => x.id == id);
    save();
    notifyListeners();
  }

  String newMemoId() => _id();

  /// 关闭只影响底部导航是否显示，已写的备忘录原样保留
  void setMemoEnabled(bool v) {
    if (_memoEnabled == v) return;
    _memoEnabled = v;
    save();
    notifyListeners();
  }

  void setUpdateUrl(String url) {
    final u = url.trim();
    if (_updateUrl == u) return;
    _updateUrl = u;
    save();
    notifyListeners();
  }

  List<MemoCat> memoParents() =>
      _memoCats.where((c) => c.parentId == null).toList()..sort((a, b) => a.sort.compareTo(b.sort));

  List<MemoCat> memoChildren(String parentId) =>
      _memoCats.where((c) => c.parentId == parentId).toList()..sort((a, b) => a.sort.compareTo(b.sort));

  MemoCat? memoCatById(String? id) {
    if (id == null) return null;
    for (final c in _memoCats) {
      if (c.id == id) return c;
    }
    return null;
  }

  String newMemoCatId() => _id();

  /// 备忘录分类批量落库（与记账分类同一套「保存才生效」语义）
  int applyMemoCatEdits({
    List<MemoCat> upserts = const <MemoCat>[],
    List<String> removeIds = const <String>[],
  }) {
    var changed = 0;
    for (final id in removeIds) {
      final before = _memoCats.length;
      _memoCats.removeWhere((x) => x.id == id || x.parentId == id);
      changed += before - _memoCats.length;
    }
    final gone = removeIds.toSet();
    final adding = <String>{for (final c in upserts) if (c.parentId == null) c.id};
    for (final c in upserts) {
      if (c.parentId != null &&
          (gone.contains(c.parentId) ||
              (!adding.contains(c.parentId) && !_memoCats.any((x) => x.id == c.parentId && x.parentId == null)))) {
        continue;
      }
      final i = _memoCats.indexWhere((x) => x.id == c.id);
      if (i >= 0) {
        if (_memoCats[i].name == c.name &&
            _memoCats[i].icon == c.icon &&
            _memoCats[i].color == c.color &&
            _memoCats[i].parentId == c.parentId &&
            _memoCats[i].sort == c.sort) {
          continue;
        }
        _memoCats[i] = c;
      } else {
        _memoCats.add(c);
      }
      changed++;
    }
    if (changed > 0) {
      save();
      notifyListeners();
    }
    return changed;
  }

  /* ---------------- 重置 ---------------- */

  void resetAll() {
    _cats.clear();
    _accs.clear();
    _recs.clear();
    _memoCats.clear();
    _seedCats();
    _seedAccs();
    _seedMemoCats();
    _memoCatsSeeded = true;
    _seedRecs();
    save();
    notifyListeners();
  }

  /* ---------------- 默认数据 ---------------- */

  Cat _cat(String name, String icon, String color, RecKind kind, {String? parent}) {
    final c = Cat(
      id: _id(),
      name: name,
      icon: icon,
      color: color,
      kind: kind,
      parentId: parent,
      sort: _cats.where((e) => e.parentId == parent && e.kind == kind).length,
    );
    _cats.add(c);
    return c;
  }

  void _seedCats() {
    void group(String name, String icon, String color, List<String> subs) {
      final p = _cat(name, icon, color, RecKind.expense);
      for (final s in subs) {
        _cat(s, icon, color, RecKind.expense, parent: p.id);
      }
    }

    group('餐饮', '餐饮', '#3fbf7c', ['三餐', '零食', '饮品', '外卖']);
    group('购物', '购物', '#f5923e', ['淘宝', '京东', '拼多多', '线下门店']);
    group('服饰', '服饰', '#f06595', ['上装', '下装', '鞋帽', '配饰']);
    group('日用', '日用', '#22b8cf', ['洗护', '纸品', '清洁']);
    group('数码', '数码', '#3d8bfd', ['手机', '电脑', '配件']);
    group('交通', '交通', '#20c997', ['公交地铁', '打车', '加油', '停车']);
    group('住房', '住房', '#845ef7', ['房租', '物业', '家具', '水电燃气']);
    group('娱乐', '娱乐', '#7c6cf5', ['电影', '游戏', '会员']);
    group('医疗', '医疗', '#ff6b6b', ['药品', '门诊', '体检']);
    group('教育', '教育', '#495057', ['书籍', '课程', '文具']);
    group('旅行', '旅行', '#3fbf7c', ['机票', '住宿', '门票', '当地玩乐']);
    group('宠物', '宠物', '#f59f00', ['猫粮', '狗粮', '宠物医疗']);
    group('美妆', '美妆', '#f06595', ['护肤', '彩妆', '香水']);
    group('运动', '运动', '#20c997', ['健身', '球类', '装备']);
    group('通讯', '通讯', '#22b8cf', ['话费', '宽带', '流量']);
    group('汽车', '汽车', '#868e96', ['加油', '保养', '停车费']);
    group('社交', '社交', '#7c6cf5', ['请客', '聚会', '份子钱']);
    group('礼物', '礼物', '#f5923e', ['送礼', '红包', '纪念日']);
    group('其他', '其他', '#868e96', ['杂项', '其他']);

    void inc(String name, String icon, String color, List<String> subs) {
      final p = _cat(name, icon, color, RecKind.income);
      for (final s in subs) {
        _cat(s, icon, color, RecKind.income, parent: p.id);
      }
    }

    inc('工资', '工资', '#3fbf7c', ['月薪', '奖金']);
    inc('奖金', '奖金', '#f59f00', ['年终', '绩效']);
    inc('兼职', '兼职', '#22b8cf', ['外快', '接单']);
    inc('投资', '投资', '#3d8bfd', ['利息', '基金']);
    inc('红包', '红包', '#ff6b6b', ['收红包', '礼金']);
    inc('退款', '退款', '#868e96', ['退货', '返现']);
    inc('报销', '报销', '#845ef7', ['差旅', '办公']);
    inc('其他', '其他', '#868e96', ['其他收入']);
  }

  void _seedAccs() {
    void acc(String name, String icon, bool liability) {
      _accs.add(Acc(
        id: _id(),
        name: name,
        icon: icon,
        liability: liability,
        sort: _accs.length,
      ));
    }

    acc('微信', '微信钱包', false);
    acc('支付宝', '支付宝', false);
    acc('银行卡', '储蓄卡', false);
    acc('信用卡', '信用卡', true);
  }

  MemoCat _mcat(String name, String icon, String color, {String? parent}) {
    final c = MemoCat(
      id: _id(),
      name: name,
      icon: icon,
      color: color,
      parentId: parent,
      sort: _memoCats.where((e) => e.parentId == parent).length,
    );
    _memoCats.add(c);
    return c;
  }

  void _seedMemoCats() {
    void group(String name, String icon, String color, List<String> subs) {
      final p = _mcat(name, icon, color);
      for (final s in subs) {
        _mcat(s, icon, color, parent: p.id);
      }
    }

    group('饮食', '餐饮', '#3fbf7c', ['外卖', '堂食', '零食', '饮品']);
    group('日常', '日用', '#22b8cf', ['待办', '购物清单', '家务']);
    group('工作', '工资', '#3d8bfd', ['会议', '待办', '灵感']);
    group('学习', '教育', '#845ef7', ['阅读', '课程', '笔记']);
    group('健康', '医疗', '#ff6b6b', ['运动', '饮食记录', '睡眠']);
    group('其他', '其他', '#868e96', ['随记', '杂项']);
  }

  void _seedRecs() {
    final now = DateTime.now();
    final wechat = _accs.firstWhere((a) => a.name == '微信', orElse: () => _accs.first);
    final alipay = _accs.firstWhere((a) => a.name == '支付宝', orElse: () => _accs.first);
    final bank = _accs.firstWhere((a) => a.name == '银行卡', orElse: () => _accs.first);

    void add(String parent, String? sub, int cents, DateTime t, Acc a, String note) {
      final p = parents(RecKind.expense).firstWhere((c) => c.name == parent, orElse: () => parents(RecKind.expense).first);
      Cat? s;
      if (sub != null) {
        for (final c in children(p.id)) {
          if (c.name == sub) s = c;
        }
      }
      _recs.add(Rec(
        id: _id(),
        kind: RecKind.expense,
        amount: cents,
        time: t,
        catId: p.id,
        subId: s?.id,
        catName: p.name,
        subName: s?.name ?? '',
        catIcon: p.icon,
        catColor: p.color,
        accId: a.id,
        accName: a.name,
        note: note,
      ));
    }

    add('旅行', '机票', 68000, DateTime(now.year, now.month, 3, 10, 12), bank, '周末去杭州');
    add('购物', '淘宝', 12800, DateTime(now.year, now.month, 6, 20, 5), alipay, '日用品补货');
    add('餐饮', '三餐', 3250, DateTime(now.year, now.month, 7, 12, 30), wechat, '午饭');
    add('交通', '公交地铁', 1200, DateTime(now.year, now.month, 7, 8, 40), alipay, '');
    add('日用', '洗护', 4500, DateTime(now.year, now.month, 5, 19, 0), wechat, '洗发水');
    add('医疗', '药品', 5500, DateTime(now.year, now.month, 2, 9, 58), bank, '感冒药');
    _recs.sort((a, b) => b.time.compareTo(a.time));
  }
}
