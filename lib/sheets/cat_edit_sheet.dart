import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'cat_edit_session.dart';

/// 打开分类编辑（cat 为空 = 新建；parentId 非空 = 新建子分类）
///
/// 弹层里的增 / 删 / 改全部是草稿，只有点「保存」才写回 Store；
/// 没保存就退出会先问一句，选择「不保存」则一切保持原样。
Future<void> openCatSheet(BuildContext context, {Cat? cat, RecKind kind = RecKind.expense, String? parentId}) async {
  final store = Store.I;
  final isChild = cat?.parentId != null || parentId != null;
  final CatDraft draft;
  if (cat == null) {
    final sort = parentId == null ? store.parents(kind).length : store.children(parentId).length;
    draft = CatDraft.fresh(kind: kind, parentId: parentId, sort: sort);
  } else {
    // 用 Store 里的最新值，避免列表缓存把旧数据带进来
    draft = CatDraft.fromCat(store.catById(cat.id) ?? cat);
  }
  final kids = (cat != null && !isChild) ? store.children(cat.id).map(CatDraft.fromCat).toList() : <CatDraft>[];
  await showAppSheet<void>(
    context,
    _CatSheet(session: CatEditSession(root: draft, children: kids, topLevel: true)),
    isDismissible: false,
    enableDrag: false,
  );
}

Future<CatDraft?> _openChildSheet(BuildContext context, CatDraft d) {
  return showAppSheet<CatDraft>(
    context,
    _CatSheet(session: CatEditSession(root: d, topLevel: false)),
    isDismissible: false,
    enableDrag: false,
  );
}

enum _Ask { save, discard, stay }

class _CatSheet extends StatefulWidget {
  const _CatSheet({required this.session});

  final CatEditSession session;

  @override
  State<_CatSheet> createState() => _CatSheetState();
}

class _CatSheetState extends State<_CatSheet> {
  late final CatEditSession _s = widget.session;
  late final TextEditingController _name = TextEditingController(text: _s.root.name);

  bool get _isSub => _s.isSub;
  bool get _isEdit => _s.isEdit;
  bool get _dirty => _s.dirty;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (!_s.rootDeleted) {
      if (name.isEmpty) {
        Toast.show(context, '先填个名称');
        return;
      }
      _s.root.name = name;
    }

    if (!_s.topLevel) {
      // 子分类：把草稿交回父级，父级点保存时才真正落库
      Navigator.of(context).pop(_s.root);
      return;
    }

    final wasNew = !_isEdit;
    final deleting = _s.rootDeleted;
    final changed = _s.commit();
    Navigator.of(context).pop();
    if (deleting) {
      Toast.show(context, '已删除「${_s.root.name}」');
    } else if (wasNew) {
      Toast.show(context, '已添加「${_s.root.name}」');
    } else {
      Toast.show(context, changed > 0 ? '已保存' : '没有改动');
    }
  }

  Future<_Ask> _askSave() async {
    final r = await showDialog<_Ask>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('有改动未保存', style: TextStyle(fontSize: 15.5)),
        content: const Text('要把这次的改动保存下来吗？选「不保存」则分类保持原样。',
            style: TextStyle(fontSize: 13.5, color: C.text2)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(_Ask.stay), child: const Text('继续编辑')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(_Ask.discard), child: const Text('不保存')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(_Ask.save), child: const Text('保存')),
        ],
      ),
    );
    return r ?? _Ask.stay;
  }

  Future<void> _close() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final r = await _askSave();
    if (!mounted) return;
    switch (r) {
      case _Ask.save:
        _save();
      case _Ask.discard:
        Navigator.of(context).pop();
      case _Ask.stay:
        break;
    }
  }

  Future<void> _delete() async {
    if (!_s.topLevel) {
      // 子分类：只在草稿里标记删除，父级保存时才真正删（新增的则直接从草稿移除）
      _s.markRootDeleted();
      Navigator.of(context).pop(_s.root);
      return;
    }
    final n = _s.visibleChildCount;
    final ok = await confirm(
      context,
      title: '删除「${_s.root.name}」？',
      text: n == 0
          ? '点「标记删除」后还需要保存才会真正删除，已有的记账记录不受影响。'
          : '它下面的 $n 个子分类会一起删除，需要保存后才生效，已有记录保留。',
      okText: '标记删除',
    );
    if (!ok || !mounted) return;
    setState(_s.markRootDeleted);
  }

  Future<void> _editChild(int i) async {
    final r = await _openChildSheet(context, _s.kids[i]);
    if (!mounted) return;
    if (!_s.applyChildEdit(i, r)) return;
    setState(() {});
  }

  Future<void> _addChild() async {
    final d = CatDraft.fresh(kind: _s.root.kind, parentId: _s.root.id, sort: _s.visibleChildCount);
    final r = await _openChildSheet(context, d);
    if (!mounted || r == null) return;
    if (!_s.addChild(r)) return;
    setState(() {});
  }

  void _dropChild(int i) {
    if (!_s.dropChild(i)) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final title = _isEdit
        ? (_isSub ? '编辑子分类' : '编辑分类')
        : (_isSub ? '新增子分类' : '新增分类');

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _close();
      },
      child: SheetShell(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SheetHead(
              title: title,
              onCancel: _close,
              onDelete: (_isEdit && !_s.rootDeleted) ? _delete : null,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_s.rootDeleted) ...[
                    _deleteBanner(),
                    const SizedBox(height: 12),
                  ],
                  Center(
                    child: Column(children: [
                      CatIcon(
                        name: _s.root.icon,
                        size: 54,
                        color: _s.rootDeleted ? C.text3 : colorOf(_s.root.color),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _s.rootDeleted
                            ? '${_name.text.trim().isEmpty ? '未命名' : _name.text.trim()}（待删除）'
                            : (_name.text.trim().isEmpty ? '新类型' : _name.text.trim()),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _s.rootDeleted ? C.text3 : C.text,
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
                        onChanged: (v) => setState(() => _s.rename(v.trim())),
                        style: const TextStyle(fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: '例如：宠物',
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
                            onTap: () => setState(() => _s.root.icon = n),
                            child: Container(
                              decoration: BoxDecoration(
                                color: _s.root.icon == n ? C.brandLight : C.chip,
                                borderRadius: BorderRadius.circular(9),
                                border: _s.root.icon == n ? Border.all(color: C.brand, width: 1.4) : null,
                              ),
                              padding: const EdgeInsets.all(6),
                              child: Image.asset(
                                catIconAsset(n),
                                filterQuality: FilterQuality.medium,
                                errorBuilder: (_, __, ___) => const Icon(Icons.local_offer_outlined, size: 16, color: C.text3),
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
                            onTap: () => setState(() => _s.root.color = c),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: colorOf(c),
                                shape: BoxShape.circle,
                                border: _s.root.color == c ? Border.all(color: Colors.white, width: 2.4) : null,
                                boxShadow: _s.root.color == c
                                    ? [BoxShadow(color: colorOf(c).withValues(alpha: 0.5), blurRadius: 0, spreadRadius: 2)]
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (!_isEdit) ...[
                    const Text('归属', style: TextStyle(fontSize: 12, color: C.text3)),
                    const SizedBox(height: 8),
                    Seg(
                      labels: const ['支出', '入账'],
                      index: _s.root.kind == RecKind.expense ? 0 : 1,
                      onChanged: (i) => setState(() => _s.root.kind = i == 0 ? RecKind.expense : RecKind.income),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_s.topLevel && !_isSub && !_s.rootDeleted) ...[
                    Row(children: [
                      const Text('子分类', style: TextStyle(fontSize: 12, color: C.text3)),
                      const SizedBox(width: 6),
                      Text(
                        '${_s.visibleChildCount} 个 · 点 × 先移除，保存后生效',
                        style: const TextStyle(fontSize: 11.5, color: C.text3),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (var i = 0; i < _s.kids.length; i++)
                          if (!_s.kids[i].deleted)
                            GestureDetector(
                              onTap: () => _editChild(i),
                              child: Container(
                                height: 30,
                                padding: const EdgeInsets.only(left: 11, right: 4),
                                decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(15)),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text(_s.kids[i].name, style: const TextStyle(fontSize: 12.5, color: C.text2)),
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
                label: _s.rootDeleted ? '保存并删除' : '保存',
                onTap: _save,
                danger: _s.rootDeleted,
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _deleteBanner() {
    final n = _s.visibleChildCount;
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
          onTap: () => setState(_s.undoRootDeleted),
          behavior: HitTestBehavior.opaque,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text('撤销', style: TextStyle(fontSize: 12.5, color: C.danger, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}
