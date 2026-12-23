import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'cat_edit_session.dart' show catColors;

/// 备忘录分类草稿：所有增删改先落在草稿上，点「保存」才写进 Store
class _Draft {
  _Draft({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.parentId,
    this.sort = 0,
    this.isNew = false,
    this.deleted = false,
  });

  factory _Draft.from(MemoCat c) => _Draft(
        id: c.id,
        name: c.name,
        icon: c.icon,
        color: c.color,
        parentId: c.parentId,
        sort: c.sort,
      );

  factory _Draft.fresh({String? parentId, int sort = 0}) => _Draft(
        id: Store.I.newMemoCatId(),
        name: '',
        icon: '其他',
        color: catColors.first,
        parentId: parentId,
        sort: sort,
        isNew: true,
      );

  final String id;
  String name;
  String icon;
  String color;
  final String? parentId;
  int sort;
  final bool isNew;
  bool deleted;

  String get sig => '$id|$name|$icon|$color|$parentId|$sort|$deleted';

  _Draft copy() => _Draft(
        id: id,
        name: name,
        icon: icon,
        color: color,
        parentId: parentId,
        sort: sort,
        isNew: isNew,
        deleted: deleted,
      );

  MemoCat toCat() => MemoCat(id: id, name: name.trim(), icon: icon, color: color, parentId: parentId, sort: sort);
}

enum _Ask { save, discard, stay }

/// 打开备忘录分类编辑。传 [cat] 编辑已有分类，传 [parentId] 给某个大类新增子类，都不传就是新增大类。
Future<void> openMemoCatSheet(BuildContext context, {MemoCat? cat, String? parentId}) {
  final store = Store.I;
  final draft = cat != null
      ? _Draft.from(store.memoCatById(cat.id) ?? cat)
      : _Draft.fresh(
          parentId: parentId,
          sort: parentId == null ? store.memoParents().length : store.memoChildren(parentId).length,
        );
  final kids = cat != null ? store.memoChildren(cat.id).map(_Draft.from).toList() : <_Draft>[];
  return showAppSheet<void>(
    context,
    _MemoCatSheet(draft: draft, kids: kids, topLevel: true),
    isDismissible: false,
    enableDrag: false,
  );
}

Future<_Draft?> _openChildSheet(BuildContext context, _Draft draft) {
  return showAppSheet<_Draft>(
    context,
    _MemoCatSheet(draft: draft.copy(), topLevel: false),
    isDismissible: false,
    enableDrag: false,
  );
}

class _MemoCatSheet extends StatefulWidget {
  const _MemoCatSheet({required this.draft, required this.topLevel, this.kids = const []});

  final _Draft draft;
  final bool topLevel;
  final List<_Draft> kids;

  @override
  State<_MemoCatSheet> createState() => _MemoCatSheetState();
}

class _MemoCatSheetState extends State<_MemoCatSheet> {
  late final _Draft _root = widget.draft;
  late final List<_Draft> _kids = widget.kids;
  late final TextEditingController _name = TextEditingController(text: _root.name);
  late final String _initial = _signature;
  bool _leaving = false;

  String get _signature => [_root.sig, ..._kids.map((e) => e.sig)].join('||');
  bool get _dirty => _signature != _initial;
  bool get _isSub => _root.parentId != null;
  bool get _isEdit => !_root.isNew;
  int get _visibleChildCount => _kids.where((e) => !e.deleted).length;

  String get _title {
    if (widget.topLevel) {
      if (_isEdit) return _isSub ? '编辑子分类' : '编辑分类';
      return _isSub ? '新增子分类' : '新增分类';
    }
    return _isEdit ? '编辑子分类' : '新增子分类';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _forcePop([Object? result]) {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  Future<_Ask> _askSave() async {
    final r = await showDialog<_Ask>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x6B12181E),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('有改动未保存', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
              '要把这次的改动保存下来吗？选「不保存」则放弃修改，分类保持原样。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: C.text2, height: 1.6),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: _dialogBtn(ctx, '继续编辑', C.chip, C.text2, () => Navigator.of(ctx).pop(_Ask.stay)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dialogBtn(ctx, '不保存', C.chip, C.text2, () => Navigator.of(ctx).pop(_Ask.discard)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dialogBtn(ctx, '保存', C.brand, Colors.white, () => Navigator.of(ctx).pop(_Ask.save)),
              ),
            ]),
          ]),
        ),
      ),
    );
    return r ?? _Ask.stay;
  }

  Widget _dialogBtn(BuildContext ctx, String label, Color bg, Color fg, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(R.md)),
        child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg)),
      ),
    );
  }

  Future<void> _close() async {
    if (!widget.topLevel) {
      if (!_dirty) {
        _forcePop();
        return;
      }
      final ok = await confirm(context, title: '放弃这次修改？', text: '还没保存的修改会丢掉，分类保持原样。', okText: '放弃');
      if (!ok || !mounted) return;
      _forcePop();
      return;
    }
    if (!_dirty) {
      _forcePop();
      return;
    }
    final r = await _askSave();
    if (!mounted || r == _Ask.stay) return;
    if (r == _Ask.save) {
      _save();
      return;
    }
    _forcePop();
  }

  Future<void> _delete() async {
    if (!widget.topLevel) {
      // 子分类：把「已删除」标记交回给父面板，由父面板的保存统一落库
      _forcePop(_root.copy()..deleted = true);
      return;
    }
    final n = _visibleChildCount;
    final ok = await confirm(
      context,
      title: '删除「${_root.name.trim().isEmpty ? '未命名' : _root.name.trim()}」？',
      text: n == 0 ? '点保存后才会真正删除这个分类。' : '保存后会连同 $n 个子分类一起删除。',
      okText: '标记删除',
    );
    if (!ok || !mounted) return;
    setState(() => _root.deleted = true);
  }

  int _commit() {
    final store = Store.I;
    final upserts = <MemoCat>[];
    final removes = <String>[];
    if (_root.deleted) {
      if (!_root.isNew) removes.add(_root.id);
    } else if (_root.name.trim().isNotEmpty) {
      upserts.add(_root.toCat());
    }
    if (widget.topLevel && !_root.deleted) {
      var order = 0;
      for (final d in _kids) {
        if (d.deleted) {
          if (!d.isNew) removes.add(d.id);
          continue;
        }
        if (d.name.trim().isEmpty) continue;
        d.sort = order++;
        upserts.add(d.toCat());
      }
    }
    return store.applyMemoCatEdits(upserts: upserts, removeIds: removes);
  }

  void _save() {
    if (!widget.topLevel) {
      final n = _root.name.trim();
      if (n.isEmpty) {
        Toast.show(context, '先填个名称');
        return;
      }
      _root.name = n;
      _forcePop(_root.copy());
      return;
    }
    final name = _root.name.trim();
    if (_root.deleted) {
      final label = name.isEmpty ? '未命名' : name;
      _commit();
      Toast.show(context, '已删除「$label」');
      _forcePop();
      return;
    }
    if (name.isEmpty) {
      Toast.show(context, '先填个名称');
      return;
    }
    final wasNew = _root.isNew;
    final changed = _commit();
    Toast.show(context, wasNew ? '已添加「$name」' : (changed > 0 ? '已保存' : '没有改动'));
    _forcePop();
  }

  Future<void> _addChild() async {
    final d = _Draft.fresh(parentId: _root.id, sort: _kids.length);
    final r = await _openChildSheet(context, d);
    if (r == null || !mounted || r.deleted) return;
    setState(() {
      r.sort = _kids.length;
      _kids.add(r);
    });
  }

  Future<void> _editChild(int i) async {
    final d = _kids[i];
    final r = await _openChildSheet(context, d);
    if (r == null || !mounted) return;
    setState(() {
      if (r.deleted) {
        if (d.isNew) {
          _kids.removeAt(i);
        } else {
          d.deleted = true;
        }
      } else {
        d
          ..name = r.name
          ..icon = r.icon
          ..color = r.color
          ..deleted = false;
      }
    });
  }

  void _dropChild(int i) {
    setState(() => _kids[i].deleted = true);
  }

  Widget _deleteBanner() {
    final n = _visibleChildCount;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: const Color(0xFFFFF1F0), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        const Icon(Icons.delete_outline_rounded, size: 16, color: C.danger),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            n == 0 ? '保存后才会真正删除这个分类' : '保存后会连同 $n 个子分类一起删除',
            style: const TextStyle(fontSize: 12, color: C.danger),
          ),
        ),
        GestureDetector(
          onTap: () => setState(() => _root.deleted = false),
          behavior: HitTestBehavior.opaque,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text('撤销', style: TextStyle(fontSize: 12.5, color: C.danger, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = widget.topLevel ? (_isEdit && !_root.deleted) : true;
    return PopScope(
      canPop: !_dirty || _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: SheetShell(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SheetHead(
              title: _title,
              onCancel: _close,
              onDelete: canDelete ? _delete : null,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (widget.topLevel && _root.deleted) ...[
                    _deleteBanner(),
                    const SizedBox(height: 12),
                  ],
                  Center(
                    child: Column(children: [
                      CatIcon(
                        name: _root.icon,
                        size: 54,
                        color: widget.topLevel && _root.deleted ? C.text3 : colorOf(_root.color),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.topLevel && _root.deleted
                            ? '${_name.text.trim().isEmpty ? '未命名' : _name.text.trim()}（待删除）'
                            : (_name.text.trim().isEmpty ? '新分类' : _name.text.trim()),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: widget.topLevel && _root.deleted ? C.text3 : C.text,
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  const Text('名称', style: TextStyle(fontSize: 12, color: C.text3)),
                  const SizedBox(height: 6),
                  Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFBFC),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: C.line),
                    ),
                    child: Center(
                      child: TextField(
                        controller: _name,
                        maxLength: 8,
                        onChanged: (v) => setState(() => _root.name = v.trim()),
                        style: const TextStyle(fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: '例如：饮食',
                          hintStyle: TextStyle(fontSize: 14, color: C.text3),
                          border: InputBorder.none,
                          isDense: true,
                          counterText: '',
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('图标', style: TextStyle(fontSize: 12, color: C.text3)),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 178),
                    child: GridView.count(
                      crossAxisCount: 8,
                      shrinkWrap: true,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final n in categoryIconNames)
                          GestureDetector(
                            onTap: () => setState(() => _root.icon = n),
                            child: Container(
                              decoration: BoxDecoration(
                                color: _root.icon == n ? C.brandLight : C.chip,
                                borderRadius: BorderRadius.circular(9),
                                border: _root.icon == n ? Border.all(color: C.brand, width: 1.4) : null,
                              ),
                              padding: const EdgeInsets.all(6),
                              child: Image.asset(
                                catIconAsset(n),
                                filterQuality: FilterQuality.medium,
                                errorBuilder: (_, _, _) => const Icon(Icons.local_offer_outlined, size: 16, color: C.text3),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!_isSub) ...[
                    const Text('颜色', style: TextStyle(fontSize: 12, color: C.text3)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final c in catColors)
                          GestureDetector(
                            onTap: () => setState(() => _root.color = c),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: colorOf(c),
                                shape: BoxShape.circle,
                                border: _root.color == c ? Border.all(color: Colors.white, width: 2.4) : null,
                                boxShadow: _root.color == c
                                    ? [BoxShadow(color: colorOf(c).withValues(alpha: 0.5), blurRadius: 0, spreadRadius: 2)]
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (widget.topLevel && !_root.deleted) ...[
                    Row(children: [
                      const Text('子分类', style: TextStyle(fontSize: 12, color: C.text3)),
                      const SizedBox(width: 6),
                      Text(
                        '$_visibleChildCount 个 · 点 × 先移除，保存后生效',
                        style: const TextStyle(fontSize: 11.5, color: C.text3),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (var i = 0; i < _kids.length; i++)
                          if (!_kids[i].deleted)
                            GestureDetector(
                              onTap: () => _editChild(i),
                              child: Container(
                                height: 30,
                                padding: const EdgeInsets.only(left: 11, right: 4),
                                decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(15)),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text(_kids[i].name, style: const TextStyle(fontSize: 12.5, color: C.text2)),
                                  const SizedBox(width: 2),
                                  GestureDetector(
                                    onTap: () => _dropChild(i),
                                    behavior: HitTestBehavior.opaque,
                                    child: const Padding(
                                      padding: EdgeInsets.all(3),
                                      child: Icon(Icons.close_rounded, size: 13, color: C.text3),
                                    ),
                                  ),
                                ]),
                              ),
                            ),
                        GestureDetector(
                          onTap: _addChild,
                          child: Container(
                            height: 30,
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: const Color(0xFFD8DDE3)),
                            ),
                            child: const Center(
                              widthFactor: 1,
                              child: Text('＋ 子分类', style: TextStyle(fontSize: 12.5, color: C.text2)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ]),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 6 + MediaQuery.of(context).padding.bottom),
              child: PrimaryButton(
                label: _root.deleted ? '保存并删除' : '保存',
                onTap: _save,
                danger: _root.deleted,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
