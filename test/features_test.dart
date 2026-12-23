import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_app/models.dart';
import 'package:ledger_app/sheets/cat_edit_session.dart';
import 'package:ledger_app/store.dart';
import 'package:ledger_app/updater.dart';

Rec _rec(
  String id,
  int amount, {
  bool excluded = false,
  RecKind kind = RecKind.expense,
  String catId = 'c_shop',
  String subId = '',
  String catName = '购物',
  String subName = '',
  int day = 5,
  int hour = 12,
}) =>
    Rec(
      id: id,
      kind: kind,
      amount: amount,
      time: DateTime(2024, 3, day, hour),
      catId: catId,
      subId: subId,
      catName: catName,
      subName: subName,
      accId: 'a_wx',
      accName: '微信',
    )..excluded = excluded;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  final store = Store.I;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('ledger_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tmp.path,
    );
    await store.init();
  });

  tearDownAll(() async {
    try {
      await store.save(); // 等排队中的写盘跑完，再删临时目录
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  group('不计收支', () {
    setUp(() {
      for (final r in store.recsInMonth(2024, 3)) {
        store.removeRec(r.id);
      }
      // 100 + 1500 计入；9999 标记为不计收支
      store.addRec(_rec('t1', 10000, subName: '日用品', day: 3));
      store.addRec(_rec('t2', 150000, subId: 'c_pdd', subName: '拼多多', day: 8));
      store.addRec(_rec('t3', 999900, subName: '退货', excluded: true, day: 9));
    });

    test('总额跳过不计收支', () {
      final t = store.totalsInMonth(2024, 3);
      expect(t.expense, 160000);
      expect(store.excludedCountInMonth(2024, 3), 1);
      expect(store.recsInMonth(2024, 3).length, 3); // 明细里仍然看得到
    });

    test('最大一笔是单笔记录而不是分类合计', () {
      final big = store.biggestRecInMonth(2024, 3, RecKind.expense);
      expect(big, isNotNull);
      expect(big!.id, 't2');
      expect(big.amount, 150000);
      expect(big.displayName, '购物 · 拼多多');
      // 不计收支的大额不能抢占「最大一笔」
      expect(big.amount, isNot(999900));
    });

    test('分类占比不含不计收支', () {
      final segs = store.breakdown(2024, 3, RecKind.expense);
      expect(segs.fold<int>(0, (p, s) => p + s.amount), 160000);
      expect(segs.first.amount, 160000);
      expect(segs.first.count, 2);
    });
  });

  group('分类删除跟着保存生效', () {
    test('删掉大分类会连子分类一起消失', () {
      store.addCat(Cat(id: 'p1', name: '测试大1', icon: '其他', color: '#3fbf7c', kind: RecKind.expense));
      store.addCat(Cat(
        id: 'p1a',
        name: '测试子1',
        icon: '其他',
        color: '#3fbf7c',
        kind: RecKind.expense,
        parentId: 'p1',
      ));
      expect(store.children('p1').length, 1);

      store.removeCat('p1');
      expect(store.catById('p1'), isNull);
      expect(store.catById('p1a'), isNull, reason: '子分类要跟着大分类一起删');
    });

    test('被删父类下的新增子类不会落库', () {
      store.addCat(Cat(id: 'p2', name: '测试大2', icon: '其他', color: '#3fbf7c', kind: RecKind.expense));
      store.addCat(Cat(
        id: 'p2a',
        name: '测试子2',
        icon: '其他',
        color: '#3fbf7c',
        kind: RecKind.expense,
        parentId: 'p2',
      ));

      // 同一次保存里：删父类 + 给父类加新子类 → 新子类不能留下
      store.applyCatEdits(
        removeIds: ['p2'],
        upserts: [
          Cat(id: 'p2b', name: '孤儿', icon: '其他', color: '#3fbf7c', kind: RecKind.expense, parentId: 'p2'),
        ],
      );
      expect(store.catById('p2'), isNull);
      expect(store.catById('p2a'), isNull);
      expect(store.catById('p2b'), isNull);
    });
  });

  group('CatEditSession 草稿语义', () {
    test('新增子分类后删除，不留下幽灵条目', () {
      final s = CatEditSession(
        root: CatDraft.fresh(kind: RecKind.expense, sort: 0),
        topLevel: true,
      );
      s.rename('新大类');
      final child = CatDraft.fresh(kind: RecKind.expense, parentId: s.root.id)..name = '新子类';
      expect(s.addChild(child), isTrue);
      expect(s.visibleKids.length, 1);

      // 在子分类面板里点删除：应当直接从草稿里移除，而不是留下一条
      expect(s.applyChildEdit(0, child.copy()..deleted = true), isTrue);
      expect(s.visibleKids, isEmpty);
      expect(s.kids, isEmpty);
      expect(s.dirty, isTrue);
    });

    test('已存在的子分类标记删除，保存前不动 Store', () {
      store.addCat(Cat(id: 'p3', name: '测试大3', icon: '其他', color: '#3fbf7c', kind: RecKind.expense));
      store.addCat(Cat(
        id: 'p3a',
        name: '测试子3',
        icon: '其他',
        color: '#3fbf7c',
        kind: RecKind.expense,
        parentId: 'p3',
      ));
      final s = CatEditSession(
        root: CatDraft.fromCat(store.catById('p3')!),
        children: [CatDraft.fromCat(store.catById('p3a')!)],
        topLevel: true,
      );
      expect(s.visibleKids.length, 1);

      final removed = s.visibleKids.first.copy()..deleted = true;
      s.applyChildEdit(0, removed);
      expect(s.visibleKids, isEmpty);
      expect(store.catById('p3a'), isNotNull, reason: '没点保存不能删');

      s.commit();
      expect(store.catById('p3a'), isNull);
      expect(store.catById('p3'), isNotNull);
    });

    test('删除大分类：保存前仍在，保存后才消失', () {
      store.addCat(Cat(id: 'p4', name: '测试大4', icon: '其他', color: '#3fbf7c', kind: RecKind.expense));
      final s = CatEditSession(root: CatDraft.fromCat(store.catById('p4')!), topLevel: true);

      s.markRootDeleted();
      expect(s.dirty, isTrue);
      expect(store.catById('p4'), isNotNull, reason: '未点保存不应落库');

      s.undoRootDeleted();
      expect(s.dirty, isFalse);
      expect(store.catById('p4'), isNotNull);

      s.markRootDeleted();
      s.commit();
      expect(store.catById('p4'), isNull);
    });

    test('改名要保存才生效', () {
      store.addCat(Cat(id: 'p5', name: '旧名', icon: '其他', color: '#3fbf7c', kind: RecKind.expense));
      final s = CatEditSession(root: CatDraft.fromCat(store.catById('p5')!), topLevel: true);

      s.rename('新名');
      expect(s.dirty, isTrue);
      expect(store.catById('p5')!.name, '旧名');

      s.commit();
      expect(store.catById('p5')!.name, '新名');
    });

    test('子分类编辑会话不直接落库', () {
      store.addCat(Cat(id: 'p6', name: '父', icon: '其他', color: '#3fbf7c', kind: RecKind.expense));
      store.addCat(Cat(
        id: 'p6a',
        name: '子',
        icon: '其他',
        color: '#3fbf7c',
        kind: RecKind.expense,
        parentId: 'p6',
      ));
      final s = CatEditSession(root: CatDraft.fromCat(store.catById('p6a')!), topLevel: false);
      s.rename('子改名');
      expect(s.commit(), 0);
      expect(store.catById('p6a')!.name, '子');
    });
  });

  group('账户不计收支与流水', () {
    Rec accRec(
      String id,
      int amount,
      String accId,
      String accName, {
      bool income = false,
      bool excluded = false,
      int day = 6,
    }) =>
        Rec(
          id: id,
          kind: income ? RecKind.income : RecKind.expense,
          amount: amount,
          time: DateTime(2024, 3, day, 9),
          catId: 'c_shop',
          catName: '购物',
          accId: accId,
          accName: accName,
        )..excluded = excluded;

    setUp(() {
      for (final r in store.recsInMonth(2024, 3)) {
        store.removeRec(r.id);
      }
      for (final a in List<Acc>.of(store.accs)) {
        store.removeAcc(a.id);
      }
      store.addAcc(Acc(
        id: 'accA',
        name: 'A账户',
        icon: '现金',
        liability: false,
        initial: 0,
        sort: 90,
        notCounted: true,
      ));
      store.addAcc(Acc(
        id: 'accB',
        name: 'B账户',
        icon: '银行卡',
        liability: false,
        initial: 0,
        sort: 91,
      ));
    });

    test('不计收支的账户：余额照常变化，总额不变', () {
      store.addRec(accRec('r1', 10000, 'accA', 'A账户', income: true, excluded: true));
      store.addRec(accRec('r2', 5000, 'accA', 'A账户', excluded: true, day: 7));

      final a = store.accs.firstWhere((x) => x.id == 'accA');
      expect(store.accBalance(a), 5000, reason: '收入100 - 支出50 = 50');
      final t = store.totalsInMonth(2024, 3);
      expect(t.expense, 0);
      expect(t.income, 0);
    });

    test('账户流水按月汇总支出与收入', () {
      store.addRec(accRec('r1', 10000, 'accA', 'A账户', income: true, excluded: true));
      store.addRec(accRec('r2', 5000, 'accA', 'A账户', excluded: true, day: 7));
      store.addRec(accRec('r3', 3000, 'accB', 'B账户', day: 8));

      final flows = store.accFlowsInMonth(2024, 3);
      expect(flows.length, 2);
      final a = flows.firstWhere((f) => f.acc.id == 'accA');
      expect(a.expense, 5000);
      expect(a.income, 10000);
      expect(a.count, 2);
      final b = flows.firstWhere((f) => f.acc.id == 'accB');
      expect(b.expense, 3000);
      expect(b.income, 0);
      expect(b.count, 1);
    });

    test('普通账户：不计收支的条目不进支出/入账，但改余额', () {
      store.addRec(accRec('r1', 10000, 'accB', 'B账户', income: true, excluded: true));
      store.addRec(accRec('r2', 5000, 'accB', 'B账户', excluded: true, day: 7));

      final b = store.accs.firstWhere((x) => x.id == 'accB');
      final f = store.accFlow(b, year: 2024, month: 3);
      expect(f.expense, 0, reason: '普通账户不计「不计收支」的支出');
      expect(f.income, 0, reason: '普通账户不计「不计收支」的入账');
      expect(f.count, 2, reason: '笔数仍然统计');
      expect(f.excluded, 2);
      expect(f.skipped, 2);
      expect(store.accBalance(b), 5000, reason: '余额照样是 收入100 - 支出50');
    });

    test('账户本身不计收支：所有条目都进支出/入账', () {
      store.addRec(accRec('r1', 10000, 'accA', 'A账户', income: true, excluded: true));
      store.addRec(accRec('r2', 5000, 'accA', 'A账户', excluded: true, day: 7));

      final a = store.accs.firstWhere((x) => x.id == 'accA');
      final f = store.accFlow(a, year: 2024, month: 3);
      expect(f.expense, 5000);
      expect(f.income, 10000);
      expect(f.count, 2);
      expect(f.excluded, 2);
      expect(f.skipped, 0, reason: '本账户不计收支，没有需要跳过的');
      expect(store.accBalance(a), 5000);
    });

    test('统计页账户流水只看对应月份', () {
      store.addRec(accRec('r1', 5000, 'accB', 'B账户'));
      store.addRec(Rec(
        id: 'r9',
        kind: RecKind.expense,
        amount: 7000,
        time: DateTime(2024, 4, 2, 9),
        catId: 'c_shop',
        catName: '购物',
        accId: 'accB',
        accName: 'B账户',
      ));

      final march = store.accFlowsInMonth(2024, 3);
      expect(march.single.expense, 5000, reason: '4 月的 70 不进 3 月');
      final april = store.accFlowsInMonth(2024, 4);
      expect(april.single.expense, 7000);

      // 资产页用全量
      final b = store.accs.firstWhere((x) => x.id == 'accB');
      expect(store.accFlow(b).expense, 12000);
    });

    test('明细可以同时按账户和类别筛选', () {
      store.addRec(accRec('r1', 10000, 'accA', 'A账户'));
      store.addRec(accRec('r2', 5000, 'accA', 'A账户', day: 7));
      store.addRec(accRec('r3', 3000, 'accB', 'B账户', day: 8));

      expect(store.recsInMonth(2024, 3, accId: 'accA').length, 2);
      expect(store.recsInMonth(2024, 3, accId: 'accA', catId: 'c_shop').length, 2);
      expect(store.recsInMonth(2024, 3, accId: 'accA', catId: 'c_food').length, 0);
      expect(store.recsInMonth(2024, 3, accId: 'accB', catId: 'c_shop').length, 1);
    });

    test('账户流水按时间倒序', () {
      store.addRec(accRec('r1', 10000, 'accA', 'A账户', day: 3));
      store.addRec(accRec('r2', 5000, 'accA', 'A账户', day: 9));
      final list = store.recsForAcc('accA');
      expect(list.map((r) => r.id).toList(), ['r2', 'r1']);
    });

    test('notCounted 会写进 JSON 并读回来', () {
      final a = store.accs.firstWhere((x) => x.id == 'accA');
      expect(a.notCounted, isTrue);
      final back = Acc.fromJson(a.toJson());
      expect(back.notCounted, isTrue);
      expect(back.name, 'A账户');
    });
  });

  group('账户备注与备忘录', () {
    test('账户备注写进 JSON 并读回来，旧数据没有 note 字段时为空', () {
      final a = Acc(id: 'accN', name: '工资卡', icon: 'bank', liability: false, initial: 0, sort: 0, note: '尾号 1234');
      final back = Acc.fromJson(a.toJson());
      expect(back.note, '尾号 1234');
      final old = Map<String, dynamic>.from(a.toJson())..remove('note');
      expect(Acc.fromJson(old).note, '');
    });

    test('备忘录：新增、编辑、删除、按更新时间倒序', () {
      final m = Memo(
        id: store.newMemoId(),
        title: '午饭',
        content: '和同事吃外卖',
        catId: 'mc_food',
        subId: 'mc_takeout',
        catName: '饮食',
        subName: '外卖',
        catIcon: '餐饮',
        catColor: '#3fbf7c',
        createdAt: DateTime(2024, 3, 1, 12),
        updatedAt: DateTime(2024, 3, 1, 12),
      );
      expect(m.displayName, '饮食 · 外卖');
      store.addMemo(m);
      final m2 = Memo(
        id: store.newMemoId(),
        title: '待办',
        content: '交水电费',
        createdAt: DateTime(2024, 3, 2, 9),
        updatedAt: DateTime(2024, 3, 2, 9),
      );
      store.addMemo(m2);
      expect(m2.displayName, '未分类');
      expect(store.memosSorted.first.id, m2.id);
      expect(store.memoById(m.id)!.content, '和同事吃外卖');

      m2.content = '交水电费和话费';
      m2.updatedAt = DateTime(2024, 3, 2, 10);
      store.updateMemo(m2);
      expect(store.memoById(m2.id)!.content, '交水电费和话费');

      store.removeMemo(m.id);
      expect(store.memoById(m.id), isNull);
      expect(store.memos.length, 1);
    });

    test('备忘录分类：默认带两级分类，删父类连带子类，被删父类下的新子类不落库', () {
      final parents = store.memoParents();
      expect(parents.any((c) => c.name == '饮食'), isTrue);
      final food = parents.firstWhere((c) => c.name == '饮食');
      expect(store.memoChildren(food.id).any((c) => c.name == '外卖'), isTrue);

      final before = store.memoCats.length;
      final changed = store.applyMemoCatEdits(removeIds: [food.id]);
      expect(changed, greaterThan(0));
      expect(store.memoCatById(food.id), isNull);
      expect(store.memoCats.any((c) => c.parentId == food.id), isFalse, reason: '子类应一起删掉');
      expect(store.memoCats.length, lessThan(before));

      final orphan = MemoCat(id: store.newMemoCatId(), name: '幽灵', icon: '其他', color: '#3fbf7c', parentId: food.id, sort: 0);
      final added = store.applyMemoCatEdits(upserts: [orphan]);
      expect(added, 0);
      expect(store.memoCatById(orphan.id), isNull);

      final top = MemoCat(id: store.newMemoCatId(), name: '旅行', icon: '旅行', color: '#ff922b', parentId: null, sort: 9);
      expect(store.applyMemoCatEdits(upserts: [top]), 1);
      final child = MemoCat(id: store.newMemoCatId(), name: '机票', icon: '旅行', color: '#ff922b', parentId: top.id, sort: 0);
      expect(store.applyMemoCatEdits(upserts: [child]), 1);
      expect(store.memoChildren(top.id).single.name, '机票');
      expect(store.memoCatById(child.id)!.isSub, isTrue);

      // 同一个批次里新建大类 + 小类，要一起落库
      final np = MemoCat(id: store.newMemoCatId(), name: '新大类', icon: '其他', color: '#3fbf7c', parentId: null, sort: 10);
      final nc = MemoCat(id: store.newMemoCatId(), name: '新小类', icon: '其他', color: '#3fbf7c', parentId: np.id, sort: 0);
      expect(store.applyMemoCatEdits(upserts: [np, nc]), 2);
      expect(store.memoChildren(np.id).single.name, '新小类');
    });

    test('关闭备忘录不删除内容，开关/备注/更新源都能存盘再读回', () async {
      final memoCount = store.memos.length;
      store.addMemo(Memo(
        id: 'memo_keep',
        title: '保留',
        content: '关闭后还在',
        createdAt: DateTime(2024, 3, 3),
        updatedAt: DateTime(2024, 3, 3),
      ));
      store.setMemoEnabled(false);
      expect(store.memoEnabled, isFalse);
      expect(store.memoById('memo_keep'), isNotNull);
      expect(store.memos.length, memoCount + 1);

      final a = Acc(id: 'acc_note', name: '备注账户', icon: 'bank', liability: false, initial: 0, sort: 0, note: '工资卡');
      store.addAcc(a);
      store.setUpdateUrl('https://example.invalid/updates');
      await store.save();

      final raw = await File('${tmp.path}/ledger_data.json').readAsString();
      expect(raw.contains('memo_keep'), isTrue);
      expect(raw.contains('"memoEnabled":false'), isTrue);
      expect(raw.contains('工资卡'), isTrue);
      expect(raw.contains('https://example.invalid/updates'), isTrue);

      // 导出 / 导入 同样带上
      final exported = store.exportJson();
      expect(exported.contains('memo_keep'), isTrue);
      expect(exported.contains('"memoEnabled": false'), isTrue);
      expect(exported.contains('备注账户'), isTrue);

      store.setMemoEnabled(true);
      expect(store.memoEnabled, isTrue);
    });
  });

  group('应用内更新', () {
    test('版本号比较', () {
      expect(Updater.compareVersions('2.6.0', '2.5.0'), greaterThan(0));
      expect(Updater.compareVersions('v2.5.0', '2.5.0'), 0);
      expect(Updater.compareVersions('2.5.0+8', '2.5.0'), 0);
      expect(Updater.compareVersions('2.5.1', '2.5.0'), greaterThan(0));
      expect(Updater.compareVersions('2.10.0', '2.9.9'), greaterThan(0));
      expect(Updater.compareVersions('2.4.9', '2.5.0'), lessThan(0));
    });

    test('判断是否有新版本：版本号优先，相同再看构建号', () {
      UpdateInfo info(String v, int code) => UpdateInfo(version: v, versionCode: code, apkUrl: 'https://x/a.apk', notes: '', size: 0);
      expect(Updater.isNewer(info('2.6.0', 0), current: '2.5.0', currentCode: 8), isTrue);
      expect(Updater.isNewer(info('2.5.0', 9), current: '2.5.0', currentCode: 8), isTrue);
      expect(Updater.isNewer(info('2.5.0', 8), current: '2.5.0', currentCode: 8), isFalse);
      expect(Updater.isNewer(info('2.4.9', 99), current: '2.5.0', currentCode: 8), isFalse);
    });

    test('解析 GitHub Release JSON：取 tag、说明与第一个 APK 附件', () {
      const body = '''
{"tag_name":"v2.6.0","version_code":9,"body":"修复若干问题\\n新增备份","assets":[
 {"name":"checksums.txt","browser_download_url":"https://x/checksums.txt","size":10},
 {"name":"YZ记账本-2.6.0-arm64.apk","browser_download_url":"https://x/app.apk","size":29900000}
]}''';
      final info = Updater.parseRelease(body);
      expect(info.version, '2.6.0');
      expect(info.versionCode, 9);
      expect(info.apkUrl, 'https://x/app.apk');
      expect(info.name, 'YZ记账本-2.6.0-arm64.apk');
      expect(info.size, 29900000);
      expect(info.notes, contains('修复若干问题'));
      expect(Updater.isNewer(info, current: kAppVersion, currentCode: kAppVersionCode), isTrue);
    });

    test('解析 Release 附带的 latest.json 清单：版本、文件名、大小与说明都在顶层', () {
      const body = '''
{"version":"2.6.0","version_code":9,"apk_name":"YZLedger-2.6.0-arm64.apk","apk_url":"https://github.com/zyyjxy/yz-ledger/releases/download/v2.6.0/YZLedger-2.6.0-arm64.apk","size":30407779,"sha256":"abc","notes":"清单说明"}''';
      final info = Updater.parseRelease(body);
      expect(info.version, '2.6.0');
      expect(info.versionCode, 9);
      expect(info.name, 'YZLedger-2.6.0-arm64.apk');
      expect(info.size, 30407779);
      expect(info.sha256, 'abc');
      expect(info.apkUrl, contains('/releases/download/v2.6.0/'));
      expect(info.notes, '清单说明');
      expect(Updater.isNewer(info, current: kAppVersion, currentCode: kAppVersionCode), isTrue);
    });

    test('没有 APK 附件的版本与格式错误都会给出提示', () {
      expect(() => Updater.parseRelease('{"tag_name":"v9.0.0","assets":[]}'), throwsA(isA<UpdateException>()));
      expect(() => Updater.parseRelease('not json'), throwsA(isA<FormatException>()));
      expect(() => Updater.parseRelease('{"tag_name":""}'), throwsA(isA<UpdateException>()));
    });

    test('默认更新源指向正式发布仓库，手填的更新源优先', () {
      expect(kUpdateRepo, 'zyyjxy/yz-ledger');
      expect(Updater.baseUrl(''), 'https://api.github.com/repos/zyyjxy/yz-ledger');
      expect(Updater.describeSource(''), 'https://api.github.com/repos/zyyjxy/yz-ledger');
      expect(Updater.baseUrl('owner/repo'), 'https://api.github.com/repos/owner/repo');
      expect(Updater.baseUrl('https://your.host/'), 'https://your.host');
    });
  });
}
