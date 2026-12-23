import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons.dart';
import '../models.dart';
import '../sheets/acc_records_sheet.dart';
import '../sheets/month_sheet.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

int daysInMonth(int y, int m) => DateTime(y, m + 1, 0).day;

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  // 以「当前月」为中间页，前后各 120 个月，左右滑动翻月
  static const int _span = 120;
  final PageController _pc = PageController(initialPage: _span);
  int _offset = 0;
  RecKind _kind = RecKind.expense;

  DateTime get _now => DateTime.now();

  DateTime monthAt(int offset) => DateTime(_now.year, _now.month + offset);

  DateTime get _month => monthAt(_offset);

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _goTo(int offset) {
    if (offset < -_span || offset > _span) return;
    _pc.animateToPage(_span + offset, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
  }

  Future<void> _pickMonth() async {
    final r = await showMonthSheet(context, _month);
    if (r == null || !mounted) return;
    final diff = (r.year - _now.year) * 12 + (r.month - _now.month);
    if (diff.abs() <= _span) _goTo(diff);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        return Column(
          children: [
            _header(),
            Expanded(
              child: PageView.builder(
                controller: _pc,
                itemCount: _span * 2 + 1,
                onPageChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _offset = i - _span);
                },
                itemBuilder: (context, i) => _monthBody(monthAt(i - _span)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _monthBody(DateTime month) {
    final y = month.year;
    final m = month.month;
    final store = Store.I;
    final isIncome = _kind == RecKind.income;
    final list = store.recsInMonth(y, m, kind: _kind).where((r) => !r.excluded).toList();
    final total = list.fold<int>(0, (p, r) => p + r.amount);
    final segs = store.breakdown(y, m, _kind);
    final days = daysInMonth(y, m);
    final biggest = store.biggestRecInMonth(y, m, _kind);
    final topCat = segs.isEmpty ? null : segs.first;
    final excludedList = store.recsInMonth(y, m, kind: _kind).where((r) => r.excluded).toList();
    final excludedSum = excludedList.fold<int>(0, (p, r) => p + r.amount);
    final flows = store.accFlowsInMonth(y, m);
    final pct = total == 0 ? 0 : ((topCat?.amount ?? 0) * 100 / total).round();

    final trend = <({String label, int amount, bool isCur})>[];
    for (var i = 5; i >= 0; i--) {
      final d = DateTime(y, m - i, 1);
      var sum = 0;
      for (final r in store.recsInMonth(d.year, d.month, kind: _kind)) {
        if (r.excluded) continue;
        sum += r.amount;
      }
      trend.add((label: '${d.month}月', amount: sum, isCur: i == 0));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PanelHead(
                title: isIncome ? '入账构成' : '支出构成',
                trailing: Text(segs.isEmpty ? '' : '${segs.length} 个类型', style: T.muted),
              ),
              if (segs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: Center(child: Text('暂无数据', style: TextStyle(fontSize: 12.5, color: C.text3))),
                )
              else ...[
                Center(
                  child: DonutChart(
                    items: segs,
                    total: total,
                    label: isIncome ? '共入账' : '共支出',
                    unit: '类',
                  ),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < segs.length; i++)
                  Container(
                    decoration: i == 0 ? null : const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
                    child: LegendRow(
                      item: segs[i],
                      total: total,
                      onTap: () => Toast.show(
                        context,
                        '${segs[i].name} · ${money(segs[i].amount)} · ${segs[i].count} 笔',
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PanelHead(title: '近 6 个月', trailing: Text('按月', style: TextStyle(fontSize: 11.5, color: C.text3))),
              TrendChart(data: trend),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PanelHead(
                title: '资金账户',
                trailing: Text('本月实际流水', style: TextStyle(fontSize: 11.5, color: C.text3)),
              ),
              if (flows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(child: Text('本月还没有账户流水', style: TextStyle(fontSize: 12.5, color: C.text3))),
                )
              else
                for (var i = 0; i < flows.length; i++) _accFlowRow(flows[i], i == 0, month),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PanelHead(title: '补充信息'),
              _miscRow('记录笔数', '${list.length} 笔'),
              _miscRow(isIncome ? '日均入账' : '日均支出', money(list.isEmpty ? 0 : (total / days).round())),
              _miscRow('平均每笔', money(list.isEmpty ? 0 : (total / list.length).round())),
              // 单笔金额最大的那一笔记账（不是某一类的合计）
              _miscRow(
                isIncome ? '最大一笔入账' : '最大一笔支出',
                biggest == null ? '—' : '${biggest.displayName} · ${money(biggest.amount)}',
                sub: biggest == null
                    ? null
                    : '${dayLabel(biggest.time)} ${timeStr(biggest.time)}'
                        '${biggest.note.isEmpty ? '' : ' · ${biggest.note}'}',
              ),
              // 某一类合计最大的分类
              _miscRow(
                isIncome ? '最大一类入账' : '最大一类支出',
                topCat == null ? '—' : '${topCat.name} · ${money(topCat.amount)}',
                sub: topCat == null ? null : '${topCat.count} 笔 · 占${isIncome ? '入账' : '支出'} $pct%',
                last: excludedList.isEmpty,
              ),
              if (excludedList.isNotEmpty)
                _miscRow(
                  '不计收支',
                  '${excludedList.length} 笔 · ${money(excludedSum)}',
                  sub: '只记明细，不计入以上统计',
                  last: true,
                ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 8),
          child: Center(
            child: Text('左右滑动可切换月份 · 数据都在本机', style: TextStyle(fontSize: 11.5, color: C.text3)),
          ),
        ),
      ],
    );
  }

  Widget _accFlowRow(AccFlow f, bool first, DateTime month) {
    final a = f.acc;
    return InkWell(
      onTap: () => openAccRecords(context, a, month: month),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: first ? Colors.transparent : C.line)),
        ),
        child: Row(children: [
          AccIcon(name: a.icon, size: 32, radius: 10),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(
                    a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                  ),
                ),
                if (a.notCounted) ...[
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
                '${f.count} 笔 · 余额 ${money(Store.I.accBalance(a))}'
                '${f.skipped > 0 ? ' · ${f.skipped} 笔不计收支未计入' : ''}',
                style: const TextStyle(fontSize: 11, color: C.text3),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('支出 ${money(f.expense)}', style: const TextStyle(fontSize: 12.5, color: C.text)),
            const SizedBox(height: 2),
            Text('入账 ${money(f.income)}', style: const TextStyle(fontSize: 12.5, color: C.incomeInk)),
          ]),
        ]),
      ),
    );
  }

  Widget _header() {
    final y = _month.year;
    final m = _month.month;
    final isIncome = _kind == RecKind.income;
    final days = daysInMonth(y, m);
    final list = Store.I.recsInMonth(y, m, kind: _kind).where((r) => !r.excluded).toList();
    final total = list.fold<int>(0, (p, r) => p + r.amount);

    return GreenHeader(
      paddingBottom: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('统计', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.2)),
              const Spacer(),
              HeaderIconButton(icon: Icons.calendar_month_outlined, onTap: _pickMonth),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                onTap: () => _goTo(_offset - 1),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.only(right: 6, top: 2, bottom: 2),
                  child: Icon(Icons.chevron_left, size: 20, color: Colors.white70),
                ),
              ),
              GestureDetector(
                onTap: _pickMonth,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    monthLabel(_month),
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                  const SizedBox(width: 3),
                  const Icon(Icons.keyboard_arrow_down, size: 15, color: Colors.white70),
                ]),
              ),
              GestureDetector(
                onTap: () => _goTo(_offset + 1),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.only(left: 6, top: 2, bottom: 2),
                  child: Icon(Icons.chevron_right, size: 20, color: Colors.white70),
                ),
              ),
              const Spacer(),
              Seg(
                labels: const ['支出', '入账'],
                index: isIncome ? 1 : 0,
                light: true,
                compact: true,
                onChanged: (i) => setState(() => _kind = i == 0 ? RecKind.expense : RecKind.income),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isIncome ? '共入账' : '共支出',
            style: const TextStyle(fontSize: 12, color: Color(0xCCFFFFFF)),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('¥', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white)),
              const SizedBox(width: 2),
              Text(num(total), style: T.bigTotal.copyWith(color: Colors.white)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            list.isEmpty
                ? '这个月还没有${isIncome ? '入账' : '支出'}'
                : '共 ${list.length} 笔 · 日均 ${money((total / days).round())}',
            style: const TextStyle(fontSize: 11.5, color: Color(0xD1FFFFFF)),
          ),
        ],
      ),
    );
  }

  Widget _miscRow(String label, String value, {String? sub, bool last = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: C.text2)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                if (sub != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      sub,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: C.text3),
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
