import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 新建 / 编辑一条备忘
Future<void> openMemoSheet(BuildContext context, {Memo? memo}) {
  return showAppSheet<void>(context, _MemoSheet(memo: memo), isDismissible: true, enableDrag: true);
}

enum _Ask { save, discard, stay }

class _MemoSheet extends StatefulWidget {
  const _MemoSheet({this.memo});

  final Memo? memo;

  @override
  State<_MemoSheet> createState() => _MemoSheetState();
}

class _MemoSheetState extends State<_MemoSheet> {
  late final TextEditingController _title = TextEditingController(text: widget.memo?.title ?? '');
  late final TextEditingController _content = TextEditingController(text: widget.memo?.content ?? '');
  late String? _catId = widget.memo?.catId;
  late String? _subId = widget.memo?.subId;
  String? _initCat;
  String? _initSub;
  bool _leaving = false;

  bool get _isEdit => widget.memo != null;

  @override
  void initState() {
    super.initState();
    // 兜底：分类被删掉后自动回退
    final store = Store.I;
    if (_catId != null && store.memoCatById(_catId) == null) {
      _catId = null;
      _subId = null;
    }
    if (_subId != null) {
      final s = store.memoCatById(_subId);
      if (s == null || s.parentId != _catId) _subId = null;
    }
    _initCat = _catId;
    _initSub = _subId;
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  bool get _dirty {
    final m = widget.memo;
    return _title.text.trim() != (m?.title ?? '') ||
        _content.text.trim() != (m?.content ?? '') ||
        _catId != _initCat ||
        _subId != _initSub;
  }

  void _forcePop() {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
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
              '要把这次的改动保存下来吗？选「不保存」则放弃这次的修改。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: C.text2, height: 1.6),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: _dialogBtn(ctx, '继续编辑', C.chip, C.text2, () => Navigator.of(ctx).pop(_Ask.stay))),
              const SizedBox(width: 8),
              Expanded(child: _dialogBtn(ctx, '不保存', C.chip, C.text2, () => Navigator.of(ctx).pop(_Ask.discard))),
              const SizedBox(width: 8),
              Expanded(child: _dialogBtn(ctx, '保存', C.brand, Colors.white, () => Navigator.of(ctx).pop(_Ask.save))),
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
    final ok = await confirm(context, title: '删除这条备忘？', text: '删除后无法恢复。', okText: '删除');
    if (!ok || !mounted) return;
    Store.I.removeMemo(widget.memo!.id);
    Toast.show(context, '已删除');
    _forcePop();
  }

  void _save() {
    final title = _title.text.trim();
    final content = _content.text.trim();
    if (title.isEmpty && content.isEmpty) {
      Toast.show(context, '写点内容再保存');
      return;
    }
    final store = Store.I;
    final p = store.memoCatById(_catId);
    final s = store.memoCatById(_subId);
    final catId = p?.id;
    final subId = s?.id;
    final catName = p?.name ?? '';
    final subName = s?.name ?? '';
    final catIcon = p?.icon ?? '其他';
    final catColor = p?.color ?? '#3fbf7c';
    final now = DateTime.now();
    if (_isEdit) {
      final m = widget.memo!
        ..title = title
        ..content = content
        ..catId = catId
        ..subId = subId
        ..catName = catName
        ..subName = subName
        ..catIcon = catIcon
        ..catColor = catColor
        ..updatedAt = now;
      store.updateMemo(m);
      Toast.show(context, '已保存');
    } else {
      store.addMemo(Memo(
        id: store.newMemoId(),
        title: title,
        content: content,
        catId: catId,
        subId: subId,
        catName: catName,
        subName: subName,
        catIcon: catIcon,
        catColor: catColor,
        createdAt: now,
        updatedAt: now,
      ));
      Toast.show(context, '已添加备忘');
    }
    _forcePop();
  }

  void _pickParent(MemoCat c) {
    setState(() {
      if (_catId == c.id) {
        _catId = null;
        _subId = null;
      } else {
        _catId = c.id;
        _subId = null;
      }
    });
  }

  void _pickSub(MemoCat s) {
    setState(() {
      _catId = s.parentId;
      _subId = _subId == s.id ? null : s.id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.I;
    final parents = store.memoParents();
    final current = store.memoCatById(_catId);
    final subs = current == null ? const <MemoCat>[] : store.memoChildren(current.id);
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
              title: _isEdit ? '编辑备忘' : '新建备忘',
              onCancel: _close,
              onDelete: _isEdit ? _delete : null,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextField(
                    controller: _title,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.text),
                    decoration: const InputDecoration(
                      hintText: '标题（选填）',
                      hintStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: C.text3),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFBFC),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: C.line),
                    ),
                    child: TextField(
                      controller: _content,
                      minLines: 7,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 14.5, color: C.text, height: 1.6),
                      decoration: const InputDecoration(
                        hintText: '写点什么…',
                        hintStyle: TextStyle(fontSize: 14.5, color: C.text3),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('分类', style: TextStyle(fontSize: 12, color: C.text3)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in parents)
                        GestureDetector(
                          onTap: () => _pickParent(p),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: _catId == p.id ? C.brandLight : const Color(0xFFFAFBFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _catId == p.id ? C.brand : C.line),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              CatIcon(name: p.icon, size: 22, radius: 6, iconSize: 13, color: colorOf(p.color)),
                              const SizedBox(width: 6),
                              Text(
                                p.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: _catId == p.id ? FontWeight.w600 : FontWeight.w400,
                                  color: _catId == p.id ? C.brandDark : C.text,
                                ),
                              ),
                            ]),
                          ),
                        ),
                    ],
                  ),
                  if (subs.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('小类${current == null ? '' : ' · ${current.name}'}', style: const TextStyle(fontSize: 12, color: C.text3)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in subs)
                          GestureDetector(
                            onTap: () => _pickSub(s),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _subId == s.id ? C.brand : C.chip,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Text(
                                s.name,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: _subId == s.id ? FontWeight.w600 : FontWeight.w400,
                                  color: _subId == s.id ? Colors.white : C.text2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    current == null ? '不选分类就是「未分类」；点一下大类会展开它的小类。' : '再点一次已选中的分类可以取消。',
                    style: const TextStyle(fontSize: 11.5, color: C.text3, height: 1.5),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 6 + MediaQuery.of(context).padding.bottom),
              child: PrimaryButton(label: _isEdit ? '保存修改' : '保存', onTap: _save),
            ),
          ]),
        ),
      ),
    );
  }
}
