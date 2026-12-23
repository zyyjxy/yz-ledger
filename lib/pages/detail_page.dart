import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../sheets/entry_sheet.dart';
import '../sheets/filter_sheet.dart';
import '../sheets/month_sheet.dart';
import '../sheets/rec_detail_sheet.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key});

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DetailFilter _filter = const DetailFilter();

  Future<void> _pickMonth() async {
    final r = await showMonthSheet(context, _month);
    if (r != null && mounted) setState(() => _month = r);
  }

  Future<void> _pickFilter() async {
    final r = await showFilterSheet(context, _filter);
    if (r != null && mounted) setState(() => _filter = r);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final y = _month.year;
        final m = _month.month;
        final store = Store.I;
        final list = store.recsInMonth(
          y,
          m,
          kind: _filter.kind,
          catId: _filter.catId,
          accId: _filter.accId,
        );
        final monthAll = store.recsInMonth(y, m);

        var exp = 0;
        var inc = 0;
        for (final r in list) {
          if (r.excluded) continue;
          if (r.kind == RecKind.expense) {
            exp += r.amount;
          } else {
            inc += r.amount;
          }
        }

        final groups = <String, List<Rec>>{};
        for (final r in list) {
          groups.putIfAbsent(dateStr(r.time), () => []).add(r);
        }

        final excluded = list.where((r) => r.excluded).length;

        return Column(
          children: [
            _header(exp, inc, excluded),
            Expanded(
              child: groups.isEmpty
                  ? _empty(monthAll.isNotEmpty)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
                      children: [
                        for (final entry in groups.entries) _dayCard(entry.key, entry.value),
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Center(
                            child: Text(
                              '共 ${list.length} 笔${_filter.isActive ? '（已筛选）' : ''}'
                              '${excluded > 0 ? ' · 含 $excluded 笔不计收支' : ''}',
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

  Widget _header(int exp, int inc, int excluded) {
    return GreenHeader(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('记账本', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.2)),
              const Spacer(),
              HeaderIconButton(icon: Icons.calendar_month_outlined, onTap: _pickMonth),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: HeaderChip(
              label: _filter.label,
              onTap: _pickFilter,
              trailing: const Icon(Icons.keyboard_arrow_down, size: 13, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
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
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _sumRow('总支出', money(exp)),
                  const SizedBox(height: 2),
                  _sumRow('总收入', money(inc)),
                  if (excluded > 0) ...[
                    const SizedBox(height: 3),
                    Text(
                      '$excluded 笔不计收支未计入',
                      style: const TextStyle(fontSize: 10.5, color: Color(0xB3FFFFFF)),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sumRow(String label, String value) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xD1FFFFFF))),
      const SizedBox(width: 6),
      Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
    ]);
  }

  Widget _empty(bool filteredOut) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🍃', style: TextStyle(fontSize: 44)),
          const SizedBox(height: 10),
          Text(
            filteredOut ? '这个筛选下没有记录' : '这个月还没有记账',
            style: const TextStyle(fontSize: 13, color: C.text3),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => openEntrySheet(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(R.md)),
              child: const Text('记第一笔', style: TextStyle(fontSize: 13, color: C.text2)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCard(String key, List<Rec> items) {
    var exp = 0;
    var inc = 0;
    for (final r in items) {
      if (r.excluded) continue;
      if (r.kind == RecKind.expense) {
        exp += r.amount;
      } else {
        inc += r.amount;
      }
    }
    final d = items.first.time;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(R.lg)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
            child: Row(
              children: [
                Text(dayLabel(d), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                const SizedBox(width: 6),
                Text(weekdayOf(d), style: const TextStyle(fontSize: 11.5, color: C.text3)),
                const Spacer(),
                if (exp > 0) _daySum('出 ${num(exp)}', false),
                if (exp > 0 && inc > 0) const SizedBox(width: 5),
                if (inc > 0) _daySum('入 ${num(inc)}', true),
              ],
            ),
          ),
          for (var i = 0; i < items.length; i++)
            _recRow(items[i], isLast: i == items.length - 1),
        ],
      ),
    );
  }

  Widget _daySum(String text, bool isIncome) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isIncome ? C.incomeBg : C.chip,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, color: isIncome ? C.incomeInk : C.text3),
      ),
    );
  }

  Widget _excludeTag() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(6)),
      child: const Text('不计收支', style: TextStyle(fontSize: 9.5, color: C.text3)),
    );
  }

  Widget _recRow(Rec r, {required bool isLast}) {
    final sub = <String>[timeStr(r.time)];
    if (r.accName.isNotEmpty) sub.add(r.accName);
    if (r.note.isNotEmpty) sub.add(r.note);
    final isIncome = r.kind == RecKind.income;
    return InkWell(
      onTap: () => openRecDetail(context, r),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(border: isLast ? null : const Border(bottom: BorderSide(color: C.line))),
        child: Row(
          children: [
            CatIcon(name: r.catIcon, size: 38, color: colorOf(r.catColor)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(
                        r.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (r.excluded) ...[
                      const SizedBox(width: 6),
                      _excludeTag(),
                    ],
                    if (r.images.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.photo_camera_outlined, size: 12.5, color: C.text3),
                    ],
                  ]),
                  const SizedBox(height: 2),
                  Text(
                    sub.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: C.text3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isIncome ? '+' : '-'}${num(r.amount)}',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: r.excluded
                    ? C.text3
                    : (isIncome ? C.incomeInk : C.text),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
