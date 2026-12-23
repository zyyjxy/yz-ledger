import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';
import 'acc_edit_sheet.dart';
import 'rec_detail_sheet.dart';

/// 点资金账户 → 看这个账户的收支流水
/// 传 [month] 时只看该月（统计页进来），不传就是全部明细（资产页进来）。
Future<void> openAccRecords(BuildContext context, Acc acc, {DateTime? month}) {
  return showAppSheet<void>(context, _AccRecordsSheet(accId: acc.id, month: month));
}

class _AccRecordsSheet extends StatelessWidget {
  const _AccRecordsSheet({required this.accId, this.month});

  final String accId;
  final DateTime? month;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final store = Store.I;
        Acc? acc;
        for (final a in store.accs) {
          if (a.id == accId) acc = a;
        }
        if (acc == null) {
          return SheetShell(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SheetHead(title: '账户流水'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 34),
                child: Text('这个账户已经被删除了', style: TextStyle(fontSize: 12.5, color: C.text3)),
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
            ]),
          );
        }

        final all = store.recsForAcc(accId);
        final list = month == null
            ? all
            : all.where((r) => r.time.year == month!.year && r.time.month == month!.month).toList();
        final flow = store.accFlow(acc, year: month?.year, month: month?.month);
        final bal = store.accBalance(acc);

        return SheetShell(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SheetHead(
              title: acc.name,
              rightLabel: '编辑账户',
              onRight: () => openAccSheet(context, acc: acc),
            ),
            _summary(acc, bal, flow),
            Flexible(
              child: list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        month == null ? '这个账户还没有记账' : '${monthLabel(month!)}没有这个账户的流水',
                        style: const TextStyle(fontSize: 12.5, color: C.text3),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(16, 2, 16, 8 + MediaQuery.of(context).padding.bottom),
                      itemCount: list.length,
                      itemBuilder: (context, i) => _row(context, list[i], i),
                    ),
            ),
          ]),
        );
      },
    );
  }

  Widget _summary(Acc acc, int bal, AccFlow flow) {
    final note = flow.excluded == 0
        ? ''
        : acc.notCounted
            ? ' · 其中 ${flow.excluded} 笔不计收支（本账户全部计入流水）'
            : ' · 其中 ${flow.excluded} 笔不计收支，未计入支出/入账';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(R.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AccIcon(name: acc.icon, size: 34, radius: 11),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  acc.liability ? '负债欠款' : '当前余额',
                  style: const TextStyle(fontSize: 11, color: C.text3),
                ),
                const SizedBox(height: 2),
                Text(
                  money(bal),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: acc.liability && bal > 0 ? C.danger : C.text,
                  ),
                ),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('支出 ${money(flow.expense)}', style: const TextStyle(fontSize: 12, color: C.text2)),
              const SizedBox(height: 3),
              Text('入账 ${money(flow.income)}', style: const TextStyle(fontSize: 12, color: C.incomeInk)),
            ]),
          ]),
          const SizedBox(height: 8),
          Text(
            '${month == null ? '全部明细' : monthLabel(month!)} · 共 ${flow.count} 笔$note',
            style: const TextStyle(fontSize: 11, color: C.text3),
          ),
          if (acc.note.isNotEmpty) ...[
            const SizedBox(height: 7),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.only(top: 1.5),
                child: Icon(Icons.sticky_note_2_outlined, size: 13, color: C.text3),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '备注：${acc.note}',
                  style: const TextStyle(fontSize: 11.5, color: C.text2, height: 1.4),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, Rec r, int i) {
    final isExp = r.kind == RecKind.expense;
    return InkWell(
      onTap: () => openRecDetail(context, r),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: i == 0 ? Colors.transparent : C.line)),
        ),
        child: Row(children: [
          CatIcon(name: r.catIcon, size: 34, color: colorOf(r.catColor)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(
                    r.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                  ),
                ),
                if (r.excluded) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(5)),
                    child: const Text('不计收支', style: TextStyle(fontSize: 9.5, color: C.text3)),
                  ),
                ],
              ]),
              const SizedBox(height: 2),
              Text(
                '${dateStr(r.time).substring(5)} ${timeStr(r.time)}'
                '${r.note.isEmpty ? '' : ' · ${r.note}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: C.text3),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Text(
            '${isExp ? '-' : '+'}${money(r.amount)}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: r.excluded ? C.text3 : (isExp ? C.text : C.incomeInk),
            ),
          ),
        ]),
      ),
    );
  }
}
