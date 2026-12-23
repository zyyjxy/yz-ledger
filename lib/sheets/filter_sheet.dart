import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 明细页筛选条件
class DetailFilter {
  const DetailFilter({this.kind, this.catId, this.accId, this.label = '全部类型'});

  final RecKind? kind;
  final String? catId;
  final String? accId;
  final String label;

  bool get isActive =>
      kind != null ||
      (catId != null && catId!.isNotEmpty) ||
      (accId != null && accId!.isNotEmpty);
}

Future<DetailFilter?> showFilterSheet(BuildContext context, DetailFilter init) {
  return showAppSheet<DetailFilter>(context, _FilterSheet(init: init));
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.init});

  final DetailFilter init;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late int _kindIndex = widget.init.kind == null ? 0 : (widget.init.kind == RecKind.expense ? 1 : 2);
  late String? _catId = widget.init.catId;
  late String? _accId = widget.init.accId;

  RecKind? get _kind => _kindIndex == 0 ? null : (_kindIndex == 1 ? RecKind.expense : RecKind.income);

  @override
  Widget build(BuildContext context) {
    final store = Store.I;
    final parents = [
      if (_kind != RecKind.income) ...store.parents(RecKind.expense),
      if (_kind != RecKind.expense) ...store.parents(RecKind.income),
    ];
    final selectedCat = _catId == null ? null : store.catById(_catId);
    final parentOfSelected = selectedCat == null
        ? null
        : (selectedCat.parentId == null ? selectedCat : store.catById(selectedCat.parentId));
    final children = parentOfSelected == null ? <Cat>[] : store.children(parentOfSelected.id);

    return SheetShell(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SheetHead(
          title: '筛选明细',
          rightLabel: '重置',
          onRight: () => setState(() {
            _kindIndex = 0;
            _catId = null;
            _accId = null;
          }),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('收支类型', style: TextStyle(fontSize: 12, color: C.text3)),
              ),
              Seg(
                labels: const ['全部', '支出', '入账'],
                index: _kindIndex,
                onChanged: (i) => setState(() {
                  _kindIndex = i;
                  _catId = null;
                }),
              ),
              const SizedBox(height: 14),
              const Text('类别', style: TextStyle(fontSize: 12, color: C.text3)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _chip('全部', _catId == null, () => setState(() => _catId = null)),
                  for (final c in parents)
                    _chip(
                      c.name,
                      parentOfSelected?.id == c.id || _catId == c.id,
                      () => setState(() => _catId = _catId == c.id ? null : c.id),
                      icon: c.icon,
                      color: c.color,
                    ),
                ],
              ),
              if (children.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  '${parentOfSelected!.name} 的子分类',
                  style: const TextStyle(fontSize: 12, color: C.text3),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final c in children)
                      _chip(c.name, _catId == c.id, () => setState(() => _catId = _catId == c.id ? null : c.id)),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              const Text('资金账户', style: TextStyle(fontSize: 12, color: C.text3)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _chip('全部账户', _accId == null, () => setState(() => _accId = null)),
                  for (final a in store.accs)
                    _chip(
                      a.name,
                      _accId == a.id,
                      () => setState(() => _accId = _accId == a.id ? null : a.id),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 4 + MediaQuery.of(context).padding.bottom),
          child: PrimaryButton(
            label: '查看结果',
            onTap: () {
              final catLabel = _catId == null ? '全部类型' : (store.catById(_catId)?.name ?? '全部类型');
              String? accName;
              for (final a in store.accs) {
                if (a.id == _accId) accName = a.name;
              }
              Navigator.of(context).pop(DetailFilter(
                kind: _kind,
                catId: _catId,
                accId: _accId,
                label: accName == null ? catLabel : '$catLabel · $accName',
              ));
            },
          ),
        ),
      ]),
    );
  }

  Widget _chip(String text, bool active, VoidCallback onTap, {String? icon, String? color}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: EdgeInsets.only(left: icon == null ? 11 : 7, right: 11),
        decoration: BoxDecoration(
          color: active ? C.brandLight : C.chip,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: active ? C.brand : Colors.transparent),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            CatIcon(name: icon, size: 17, color: colorOf(color ?? '#3fbf7c')),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              color: active ? C.brandDark : C.text2,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ]),
      ),
    );
  }
}
