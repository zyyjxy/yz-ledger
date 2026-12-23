import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';

/// 选择月份，返回该月 1 号
Future<DateTime?> showMonthSheet(BuildContext context, DateTime current) {
  return showAppSheet<DateTime>(context, _MonthSheet(current: current));
}

class _MonthSheet extends StatefulWidget {
  const _MonthSheet({required this.current});

  final DateTime current;

  @override
  State<_MonthSheet> createState() => _MonthSheetState();
}

class _MonthSheetState extends State<_MonthSheet> {
  late int _year = widget.current.year;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return SheetShell(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SheetHead(
          title: '选择月份',
          rightLabel: '本月',
          onRight: () => Navigator.of(context).pop(DateTime(now.year, now.month)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _yearBtn(Icons.chevron_left, () => setState(() => _year--)),
            SizedBox(
              width: 78,
              child: Text(
                '$_year',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            _yearBtn(Icons.chevron_right, () => setState(() => _year++)),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 10 + MediaQuery.of(context).padding.bottom),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.55,
            children: [
              for (var m = 1; m <= 12; m++)
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(DateTime(_year, m)),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (widget.current.year == _year && widget.current.month == m) ? C.brand : C.chip,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      '$m月',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: (widget.current.year == _year && widget.current.month == m) ? Colors.white : C.text,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _yearBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: const BoxDecoration(color: C.chip, shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: C.text2),
      ),
    );
  }
}
