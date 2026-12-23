import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';
import '../widgets/image_view.dart';

Future<void> openEntrySheet(BuildContext context, {Rec? rec}) async {
  await showAppSheet<void>(context, _EntrySheet(rec: rec));
}

class _EntrySheet extends StatefulWidget {
  const _EntrySheet({this.rec});

  final Rec? rec;

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late RecKind _kind = widget.rec?.kind ?? RecKind.expense;
  late String _digits = widget.rec == null ? '' : numPlain(widget.rec!.amount);
  late String? _catId = widget.rec?.catId;
  late String? _subId = widget.rec?.subId;
  late String? _accId = widget.rec?.accId ?? (Store.I.accs.isEmpty ? null : Store.I.accs.first.id);
  late DateTime _time = widget.rec?.time ?? DateTime.now();
  late bool _excluded = widget.rec?.excluded ?? false;
  late final List<String> _images = List<String>.of(widget.rec?.images ?? const <String>[]);
  final List<String> _added = <String>[];
  bool _saved = false;
  late final TextEditingController _note = TextEditingController(text: widget.rec?.note ?? '');

  bool get _isEdit => widget.rec != null;
  int get _cents => parseCents(_digits);

  @override
  void initState() {
    super.initState();
    // 分类 / 账户可能已经被删掉了，兜底成「未选中」，避免保存时静默失败
    final store = Store.I;
    if (_catId != null && store.catById(_catId) == null) _catId = null;
    if (_subId != null && store.catById(_subId) == null) _subId = null;
    if (_catId == null) _subId = null;
    if (_accId != null && !store.accs.any((a) => a.id == _accId)) {
      _accId = store.accs.isEmpty ? null : store.accs.first.id;
    }
    // 新建时按所选账户的默认值走：账户设了「不计入收支」就自动勾上
    if (!_isEdit) _excluded = _accNotCounted;
  }

  /// 当前选中的账户是不是「不计入收支」
  bool get _accNotCounted {
    final id = _accId;
    if (id == null) return false;
    for (final a in Store.I.accs) {
      if (a.id == id) return a.notCounted;
    }
    return false;
  }

  @override
  void dispose() {
    // 没保存就退出：把这次新复制的图片清掉，别在应用目录里留垃圾
    if (!_saved && _added.isNotEmpty) Store.I.deleteImages(_added);
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final left = 6 - _images.length;
    if (left <= 0) {
      Toast.show(context, '最多 6 张图片');
      return;
    }
    try {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 82, limit: left);
      if (picked.isEmpty) return;
      for (final x in picked) {
        final name = await Store.I.importImage(File(x.path));
        if (name != null) {
          _images.add(name);
          _added.add(name);
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) Toast.show(context, '选图失败：$e');
    }
  }

  void _removeImage(int i) {
    final name = _images.removeAt(i);
    // 已经落库的图片等保存时再删文件，取消编辑就不会丢
    if (_added.remove(name)) Store.I.deleteImages([name]);
    setState(() {});
  }

  void _press(String k) {
    setState(() {
      if (k == 'del') {
        if (_digits.isNotEmpty) _digits = _digits.substring(0, _digits.length - 1);
        return;
      }
      if (k == '.') {
        if (_digits.contains('.')) return;
        _digits = _digits.isEmpty ? '0.' : '$_digits.';
        return;
      }
      final dot = _digits.indexOf('.');
      if (dot >= 0 && _digits.length - dot > 2) return;
      if (_digits == '0') {
        _digits = k;
      } else {
        if (_digits.length >= 9) return;
        _digits = '$_digits$k';
      }
    });
  }

  void _switchKind(RecKind k) {
    if (k == _kind) return;
    setState(() {
      _kind = k;
      _catId = null;
      _subId = null;
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _time,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: '选择日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (d != null && mounted) {
      setState(() => _time = DateTime(d.year, d.month, d.day, _time.hour, _time.minute));
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _time.hour, minute: _time.minute),
      helpText: '选择时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (t != null && mounted) {
      setState(() => _time = DateTime(_time.year, _time.month, _time.day, t.hour, t.minute));
    }
  }

  void _save() {
    final store = Store.I;
    if (_cents <= 0) {
      Toast.show(context, '先输入金额');
      return;
    }
    final parent = store.catById(_catId);
    if (parent == null) {
      Toast.show(context, '先选一个分类');
      return;
    }
    final sub = _subId == null ? null : store.catById(_subId);
    final acc = _accId == null ? null : store.accs.where((a) => a.id == _accId).firstOrNull;
    if (acc == null) {
      Toast.show(context, '先选一个账户');
      return;
    }
    final rec = Rec(
      id: widget.rec?.id ?? store.newRecId(),
      kind: _kind,
      amount: _cents,
      time: _time,
      catId: parent.id,
      subId: sub?.id,
      catName: parent.name,
      subName: sub?.name ?? '',
      catIcon: parent.icon,
      catColor: parent.color,
      accId: acc.id,
      accName: acc.name,
      note: _note.text.trim(),
      excluded: _excluded,
      images: List<String>.of(_images),
    );
    final dropped = (widget.rec?.images ?? const <String>[])
        .where((e) => !_images.contains(e))
        .toList();
    _saved = true;
    if (_isEdit) {
      store.updateRec(rec);
    } else {
      store.addRec(rec);
    }
    if (dropped.isNotEmpty) store.deleteImages(dropped);
    Navigator.of(context).pop();
    Toast.show(context, _isEdit ? '已更新' : '已记一笔 ${money(rec.amount)}');
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: '删除这笔记录？',
      text: '${widget.rec!.displayName} ${money(widget.rec!.amount)}，删除后无法恢复。',
      okText: '删除',
    );
    if (!ok || !mounted) return;
    Store.I.removeRec(widget.rec!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.I;
    final parents = store.parents(_kind);
    final children = _catId == null ? <Cat>[] : store.children(_catId!);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SheetShell(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _head(),
          _amountLine(),
          _accStrip(),
          Flexible(
            child: SingleChildScrollView(
              child: Column(children: [
                _catGrid(parents),
                if (children.isNotEmpty) _subRow(children),
                _meta(),
                _noteField(),
                _imageStrip(),
              ]),
            ),
          ),
          _keypad(),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 6 + MediaQuery.of(context).padding.bottom),
            child: PrimaryButton(label: _isEdit ? '保存修改' : '保存', onTap: _save),
          ),
        ]),
      ),
    );
  }

  Widget _head() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Seg(
            labels: const ['支出', '入账'],
            index: _kind == RecKind.expense ? 0 : 1,
            onChanged: (i) => _switchKind(i == 0 ? RecKind.expense : RecKind.income),
          ),
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: const Text('取消', style: TextStyle(fontSize: 13.5, color: C.text2)),
              ),
              const Spacer(),
              if (_isEdit)
                GestureDetector(
                  onTap: _delete,
                  child: const Text('删除', style: TextStyle(fontSize: 13.5, color: C.danger)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _amountLine() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text('¥', style: T.curAmountLine),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        _digits.isEmpty ? '0.00' : _digits,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.amountLine.copyWith(
                          color: _excluded
                              ? C.text3
                              : (_kind == RecKind.income ? C.incomeInk : C.text),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _excludeChip(),
            ],
          ),
          if (_excluded)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('只记明细，不计入总支出 / 总收入', style: TextStyle(fontSize: 11.5, color: C.text3)),
            ),
        ],
      ),
    );
  }

  /// 「不计收支」开关：这笔仍然进明细，但任何汇总（总额、分类占比、日均、账户余额）都不算它
  Widget _excludeChip() {
    return GestureDetector(
      onTap: () => setState(() => _excluded = !_excluded),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: _excluded ? C.brandLight : C.field,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _excluded ? C.brand : Colors.transparent),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(
            _excluded ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            size: 13,
            color: _excluded ? C.brandDark : C.text3,
          ),
          const SizedBox(width: 4),
          Text(
            '不计收支',
            style: TextStyle(
              fontSize: 11.5,
              color: _excluded ? C.brandDark : C.text2,
              fontWeight: _excluded ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _accStrip() {
    final accs = Store.I.accs;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
          const Text('账户', style: TextStyle(fontSize: 11.5, color: C.text3)),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 28,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: accs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (_, i) {
                  final a = accs[i];
                  final active = a.id == _accId;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _accId = a.id;
                      // 换账户就跟着这个账户的默认值走
                      _excluded = a.notCounted;
                    }),
                    child: Container(
                      padding: const EdgeInsets.only(left: 6, right: 11),
                      decoration: BoxDecoration(
                        color: active ? C.brandLight : C.chip,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: active ? C.brand : Colors.transparent),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        AccIcon(name: a.icon, size: 18, radius: 6),
                        const SizedBox(width: 5),
                        Text(
                          a.name,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: active ? C.brandDark : C.text2,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                        if (a.notCounted) ...[
                          const SizedBox(width: 3),
                          const Icon(Icons.visibility_off_rounded, size: 12, color: C.text3),
                        ],
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
            ],
          ),
          if (_accNotCounted)
            const Padding(
              padding: EdgeInsets.only(left: 34, top: 6),
              child: Text(
                '这个账户默认不计收支：只记明细，不改总支出 / 总收入',
                style: TextStyle(fontSize: 10.5, color: C.text3),
              ),
            ),
        ],
      ),
    );
  }

  Widget _catGrid(List<Cat> parents) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 232),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: parents.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 10,
            crossAxisSpacing: 2,
            mainAxisExtent: 64,
          ),
          itemBuilder: (context, i) {
            final c = parents[i];
            return GestureDetector(
                onTap: () => setState(() {
                  if (_catId == c.id) {
                    _catId = null;
                    _subId = null;
                  } else {
                    _catId = c.id;
                    _subId = null;
                  }
                }),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CatIcon(
                      name: c.icon,
                      size: 40,
                      color: colorOf(c.color),
                      bg: _catId == c.id ? colorOf(c.color) : C.chip,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: _catId == c.id ? C.brandDark : C.text2,
                        fontWeight: _catId == c.id ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              );
          },
        ),
      ),
    );
  }

  Widget _subRow(List<Cat> children) {
    return Container(
      height: 43,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(width: 7),
        itemBuilder: (_, i) {
          final c = children[i];
          final active = _subId == c.id;
          return GestureDetector(
            onTap: () => setState(() => _subId = active ? null : c.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? C.brandLight : C.chip,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: active ? C.brand : Colors.transparent),
              ),
              child: Text(
                c.name,
                style: TextStyle(
                  fontSize: 12,
                  color: active ? C.brandDark : C.text2,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _meta() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 0),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: _pickDate,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                const Text('📅', style: TextStyle(fontSize: 12)),
                const SizedBox(width: 6),
                Text(dateStr(_time), style: const TextStyle(fontSize: 12.5, color: C.text2)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: _pickTime,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                const Text('⏰', style: TextStyle(fontSize: 12)),
                const SizedBox(width: 6),
                Text(timeStr(_time), style: const TextStyle(fontSize: 12.5, color: C.text2)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _noteField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Text('✏️', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: _note,
              // 备注不限字数：最多显示 5 行，再多就在框内滚动
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              style: const TextStyle(fontSize: 12.5, height: 1.3),
              decoration: const InputDecoration(
                hintText: '备注（选填，字数不限）',
                hintStyle: TextStyle(fontSize: 12.5, color: C.text3),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _imageStrip() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Text('🖼', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 6),
            const Text('图片', style: TextStyle(fontSize: 12.5, color: C.text2)),
            const SizedBox(width: 6),
            Text('${_images.length}/6', style: const TextStyle(fontSize: 11, color: C.text3)),
            const Spacer(),
            if (_images.isNotEmpty)
              GestureDetector(
                onTap: _pickImages,
                child: const Text('再添加', style: TextStyle(fontSize: 12, color: C.brandDark)),
              ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < _images.length; i++) _thumb(i),
            if (_images.length < 6) _addTile(),
          ]),
        ],
      ),
    );
  }

  Widget _thumb(int i) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        RecThumb(
          name: _images[i],
          size: 62,
          onTap: () => showImagePreview(context, _images, i),
        ),
        Positioned(
          right: -5,
          top: -5,
          child: GestureDetector(
            onTap: () => _removeImage(i),
            child: Container(
              width: 19,
              height: 19,
              decoration: const BoxDecoration(color: Color(0xCC3A4149), shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addTile() {
    return GestureDetector(
      onTap: _pickImages,
      child: Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          color: C.field,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFDCE1E6)),
        ),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add_photo_alternate_outlined, size: 20, color: C.text3),
          SizedBox(height: 2),
          Text('添加', style: TextStyle(fontSize: 10, color: C.text3)),
        ]),
      ),
    );
  }

  Widget _keypad() {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'del'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        children: [
          for (var row = 0; row < 4; row++)
            Padding(
              padding: EdgeInsets.only(bottom: row == 3 ? 0 : 8),
              child: Row(
                children: [
                  for (var col = 0; col < 3; col++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: col == 2 ? 0 : 8),
                        child: GestureDetector(
                          onTap: () => _press(keys[row * 3 + col]),
                          child: Container(
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: C.key,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: keys[row * 3 + col] == 'del'
                                ? const Icon(Icons.backspace_outlined, size: 20, color: C.text2)
                                : Text(
                                    keys[row * 3 + col],
                                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
