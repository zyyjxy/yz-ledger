import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';
import '../widgets/image_view.dart';
import 'entry_sheet.dart';

/// 点明细里的某一笔 → 账单详情（只读 + 编辑 / 删除）
Future<void> openRecDetail(BuildContext context, Rec rec) async {
  await showAppSheet<void>(context, _RecDetailSheet(recId: rec.id));
}

class _RecDetailSheet extends StatefulWidget {
  const _RecDetailSheet({required this.recId});

  final String recId;

  @override
  State<_RecDetailSheet> createState() => _RecDetailSheetState();
}

class _RecDetailSheetState extends State<_RecDetailSheet> {
  Rec? get _rec => Store.I.recById(widget.recId);

  void _edit(Rec r) {
    // 直接盖在详情上面，保存后详情会自动刷新
    openEntrySheet(context, rec: r);
  }

  Future<void> _delete(Rec r) async {
    final ok = await confirm(
      context,
      title: '删除这笔记录？',
      text: '${r.displayName} ${money(r.amount)}，删除后无法恢复。',
      okText: '删除',
    );
    if (!ok || !mounted) return;
    Store.I.removeRec(r.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    Toast.show(context, '已删除');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final r = _rec;
        if (r == null) {
          return const SheetShell(
            maxHeightFactor: 0.4,
            child: Center(child: Text('这笔记录已被删除', style: TextStyle(fontSize: 13.5, color: C.text3))),
          );
        }
        final isIncome = r.kind == RecKind.income;
        final amountColor = r.excluded ? C.text3 : (isIncome ? C.incomeInk : C.text);
        return SheetShell(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SheetHead(title: '账单详情', onDelete: () => _delete(r)),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                child: Column(children: [
                  _hero(r, isIncome, amountColor),
                  const SizedBox(height: 14),
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(children: [
                      _row('时间', '${r.time.year}年${pad2(r.time.month)}月${pad2(r.time.day)}日 '
                          '${timeStr(r.time)} ${weekdayOf(r.time)}'),
                      _row('类型', isIncome ? '入账' : '支出'),
                      _row('分类', r.displayName),
                      _row('账户', r.accName.isEmpty ? '—' : r.accName),
                      _row('备注', r.note.isEmpty ? '无' : r.note),
                      _imageRow(r),
                      _switchRow(r),
                    ]),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 8 + MediaQuery.of(context).padding.bottom),
              child: PrimaryButton(label: '编辑', onTap: () => _edit(r)),
            ),
          ]),
        );
      },
    );
  }

  Widget _hero(Rec r, bool isIncome, Color amountColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(R.lg)),
      child: Column(children: [
        Row(children: [
          CatIcon(name: r.catIcon, size: 40, color: colorOf(r.catColor)),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                r.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              Row(children: [
                Text(r.kind == RecKind.income ? '入账' : '支出',
                    style: const TextStyle(fontSize: 11.5, color: C.text3)),
                if (r.excluded) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(6)),
                    child: const Text('不计收支', style: TextStyle(fontSize: 9.5, color: C.text3)),
                  ),
                ],
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(isIncome ? '+' : '-',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: amountColor)),
            const SizedBox(width: 2),
            Text('¥', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: amountColor)),
            const SizedBox(width: 2),
            Text(
              num(r.amount),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: amountColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ]),
    );
  }

  Widget _row(String label, String value, {bool last = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 13, color: C.text2)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 13, color: C.text),
          ),
        ),
      ]),
    );
  }

  Widget _imageRow(Rec r) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('图片', style: TextStyle(fontSize: 13, color: C.text2)),
        const SizedBox(width: 16),
        Expanded(
          child: r.images.isEmpty
              ? const Text('无', textAlign: TextAlign.right, style: TextStyle(fontSize: 13, color: C.text3))
              : Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    alignment: WrapAlignment.end,
                    children: [
                      for (var i = 0; i < r.images.length; i++)
                        RecThumb(
                          name: r.images[i],
                          size: 56,
                          radius: 8,
                          onTap: () => showImagePreview(context, r.images, i),
                        ),
                    ],
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _switchRow(Rec r) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        const Text('不计收支', style: TextStyle(fontSize: 13, color: C.text2)),
        const SizedBox(width: 8),
        const Expanded(
          child: Text('只记明细，不计入统计', style: TextStyle(fontSize: 10.5, color: C.text3)),
        ),
        Transform.scale(
          scale: 0.82,
          child: Switch(
            value: r.excluded,
            activeThumbColor: Colors.white,
            activeTrackColor: C.brand,
            onChanged: (v) {
              r.excluded = v;
              Store.I.updateRec(r);
              setState(() {});
              Toast.show(context, v ? '已设为不计收支' : '已计入收支');
            },
          ),
        ),
      ]),
    );
  }
}
