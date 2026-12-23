import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../sheets/acc_edit_sheet.dart';
import '../sheets/acc_records_sheet.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';

class AssetsPage extends StatelessWidget {
  const AssetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final store = Store.I;
        final sum = store.assetsSummary();
        final net = sum.assets - sum.debts;
        final assets = store.assetAccs;
        final debts = store.debtAccs;

        return Column(
          children: [
            GreenHeader(
              paddingBottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('资产', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.2)),
                  const SizedBox(height: 14),
                  const Text('净资产', style: TextStyle(fontSize: 12, color: Color(0xCCFFFFFF))),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text('¥', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(width: 2),
                      Text(num(net), style: T.bigTotal.copyWith(color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    _split('总资产', money(sum.assets)),
                    const SizedBox(width: 26),
                    _split('总负债', money(sum.debts)),
                  ]),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
                children: [
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PanelHead(
                          title: '资金账户',
                          trailing: Text('余额 = 期初 + 入账 − 支出', style: TextStyle(fontSize: 11.5, color: C.text3)),
                        ),
                        if (assets.isEmpty)
                          const _EmptyRow('还没有资金账户')
                        else
                          for (var i = 0; i < assets.length; i++) _accRow(context, assets[i], i == 0, false),
                      ],
                    ),
                  ),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PanelHead(title: '负债', trailing: Text('欠款', style: TextStyle(fontSize: 11.5, color: C.text3))),
                        if (debts.isEmpty)
                          const _EmptyRow('还没有负债账户')
                        else
                          for (var i = 0; i < debts.length; i++) _accRow(context, debts[i], i == 0, true),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => openAccSheet(context),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: C.chip,
                        borderRadius: BorderRadius.circular(R.md),
                      ),
                      child: const Text('＋ 新增账户', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: C.text2)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Center(
                      child: Text(
                        '共 ${store.accs.length} 个账户 · 点账户看流水',
                        style: const TextStyle(fontSize: 11.5, color: C.text3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _split(String label, String value) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xC7FFFFFF))),
      const SizedBox(width: 6),
      Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
    ]);
  }

  Widget _accRow(BuildContext context, Acc a, bool first, bool liability) {
    final bal = Store.I.accBalance(a);
    return InkWell(
      onTap: () => openAccRecords(context, a),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: first ? null : const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
        child: Row(children: [
          AccIcon(name: a.icon, size: 38, radius: 12),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  '${liability ? '负债账户' : '资金账户'}${a.notCounted ? ' · 不计收支' : ''}',
                  style: const TextStyle(fontSize: 11.5, color: C.text3),
                ),
                if (a.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    a.note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: C.text2),
                  ),
                ],
              ],
            ),
          ),
          Text(
            money(bal),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: liability && bal > 0 ? C.danger : C.text,
            ),
          ),
        ]),
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(child: Text(text, style: const TextStyle(fontSize: 12.5, color: C.text3))),
    );
  }
}
