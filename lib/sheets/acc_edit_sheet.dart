import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';

Future<void> openAccSheet(BuildContext context, {Acc? acc}) {
  return showAppSheet<void>(context, _AccSheet(acc: acc));
}

class _AccSheet extends StatefulWidget {
  const _AccSheet({this.acc});

  final Acc? acc;

  @override
  State<_AccSheet> createState() => _AccSheetState();
}

class _AccSheetState extends State<_AccSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.acc?.name ?? '');
  late final TextEditingController _init =
      TextEditingController(text: widget.acc == null || widget.acc!.initial == 0 ? '' : numPlain(widget.acc!.initial));
  late final TextEditingController _note = TextEditingController(text: widget.acc?.note ?? '');
  late String _icon = widget.acc?.icon ?? '现金钱包';
  late bool _liability = widget.acc?.liability ?? false;
  late bool _notCounted = widget.acc?.notCounted ?? false;
  // 用户手动点过图标后，就不再跟着名称自动猜
  bool _iconTouched = false;

  bool get _isEdit => widget.acc != null;

  @override
  void dispose() {
    _name.dispose();
    _init.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      Toast.show(context, '先填个名称');
      return;
    }
    final store = Store.I;
    final initial = parseCents(_init.text);
    final note = _note.text.trim();
    if (_isEdit) {
      final a = widget.acc!
        ..name = name
        ..icon = _icon
        ..liability = _liability
        ..notCounted = _notCounted
        ..note = note
        ..initial = initial;
      store.updateAcc(a);
    } else {
      store.addAcc(Acc(
        id: store.newAccId(),
        name: name,
        icon: _icon,
        liability: _liability,
        notCounted: _notCounted,
        note: note,
        initial: initial,
        sort: store.accs.length,
      ));
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final used = Store.I.records.where((r) => r.accId == widget.acc!.id).length;
    final ok = await confirm(
      context,
      title: '删除「${widget.acc!.name}」？',
      text: used == 0 ? '这个账户下没有记录。' : '这个账户下有 $used 笔记录，记录会保留但不再关联账户。',
      okText: '删除',
    );
    if (!ok || !mounted) return;
    Store.I.removeAcc(widget.acc!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Widget _notCountedRow() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _notCounted = !_notCounted),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _notCounted ? C.brandLight : const Color(0xFFFAFBFC),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: _notCounted ? C.brand : C.line),
        ),
        child: Row(children: [
          Icon(
            _notCounted ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            size: 17,
            color: _notCounted ? C.brandDark : C.text3,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                '不计入收支',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: _notCounted ? FontWeight.w600 : FontWeight.w500,
                  color: _notCounted ? C.brandDark : C.text,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                '用这个账户记账时默认不计收支：只改余额，不进总支出/总收入',
                style: TextStyle(fontSize: 11, color: C.text3, height: 1.4),
              ),
            ]),
          ),
          Switch(
            value: _notCounted,
            activeThumbColor: Colors.white,
            activeTrackColor: C.brand,
            onChanged: (v) => setState(() => _notCounted = v),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SheetShell(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetHead(
            title: _isEdit ? '编辑账户' : '新增账户',
            onDelete: _isEdit ? _delete : null,
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(
                  child: Column(children: [
                    AccIcon(name: _icon, size: 54, radius: 16),
                    const SizedBox(height: 8),
                    Text(
                      _name.text.trim().isEmpty ? '新账户' : _name.text.trim(),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
                      onChanged: (v) => setState(() {
                        if (!_iconTouched) _icon = guessAccIcon(v);
                      }),
                      style: const TextStyle(fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: '例如：招商银行',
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
                  constraints: const BoxConstraints(maxHeight: 196),
                  child: GridView.count(
                    crossAxisCount: 8,
                    shrinkWrap: true,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final n in accountIconNames)
                        GestureDetector(
                          onTap: () => setState(() {
                            _icon = n;
                            _iconTouched = true;
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _icon == n ? C.brandLight : C.chip,
                              borderRadius: BorderRadius.circular(9),
                              border: _icon == n ? Border.all(color: C.brand, width: 1.4) : null,
                            ),
                            padding: const EdgeInsets.all(4),
                            child: AccIcon(name: n, size: 30, radius: 8),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text('类型', style: TextStyle(fontSize: 12, color: C.text3)),
                const SizedBox(height: 8),
                Seg(
                  labels: const ['资金账户', '负债'],
                  index: _liability ? 1 : 0,
                  onChanged: (i) => setState(() => _liability = i == 1),
                ),
                const SizedBox(height: 14),
                const Text('期初金额', style: TextStyle(fontSize: 12, color: C.text3)),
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
                      controller: _init,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: '0.00',
                        hintStyle: TextStyle(fontSize: 14, color: C.text3),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _liability
                      ? '负债欠款 = 期初 + 支出 − 入账。'
                      : '资金账户余额 = 期初 + 入账 − 支出。',
                  style: const TextStyle(fontSize: 11.5, color: C.text3, height: 1.5),
                ),
                const SizedBox(height: 14),
                _notCountedRow(),
                const SizedBox(height: 14),
                const Text('备注', style: TextStyle(fontSize: 12, color: C.text3)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFBFC),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: C.line),
                  ),
                  child: TextField(
                    controller: _note,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      hintText: '选填，例如：工资卡，尾号 1234',
                      hintStyle: TextStyle(fontSize: 14, color: C.text3),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 6 + MediaQuery.of(context).padding.bottom),
            child: PrimaryButton(label: '保存', onTap: _save),
          ),
        ]),
      ),
    );
  }
}
