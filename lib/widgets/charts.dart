import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../icons.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';

/// 环形图
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.items,
    required this.total,
    this.size = 208,
    this.label = '共支出',
    this.unit = '类',
  });

  final List<Breakdown> items;
  final int total;
  final double size;
  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(
          size: Size(size, size),
          painter: _DonutPainter(items: items, total: total),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(fontSize: 11.5, color: C.text3)),
          Text(money(total), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          Text(items.isEmpty ? '' : '${items.length} $unit', style: const TextStyle(fontSize: 11, color: C.text3)),
        ]),
      ]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.items, required this.total});

  final List<Breakdown> items;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.125; // 26 / 208
    final r = size.width / 2 - stroke / 2 - size.width * 0.01;
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: r);

    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFF1F3F5);
    canvas.drawCircle(rect.center, r, bg);

    if (total <= 0 || items.isEmpty) return;
    var start = -math.pi / 2;
    const gap = 0.02;
    for (final it in items) {
      final sweep = (it.amount / total) * (math.pi * 2);
      if (sweep <= 0) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = colorOf(it.color);
      canvas.drawArc(rect, start + gap / 2, math.max(sweep - gap, 0.01), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.total != total || old.items.length != items.length;
}

/// 图例行：图标 + 名称 + 进度条 + 金额 + 百分比
class LegendRow extends StatelessWidget {
  const LegendRow({super.key, required this.item, required this.total, this.onTap});

  final Breakdown item;
  final int total;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : item.amount / total;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          CatIcon(name: item.icon, size: 30, color: colorOf(item.color)),
          const SizedBox(width: 8),
          SizedBox(
            width: 58,
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Container(
                height: 5,
                color: const Color(0xFFF1F3F5),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: pct.clamp(0.0, 1.0),
                  child: Container(color: colorOf(item.color)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 66,
            child: Text(
              money(item.amount),
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '${(pct * 100).toStringAsFixed(1)}%',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11.5, color: C.text3),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 近 6 个月柱状图
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.data});

  final List<({String label, int amount, bool isCur})> data;

  @override
  Widget build(BuildContext context) {
    final max = data.fold<int>(1, (p, e) => e.amount > p ? e.amount : p);
    return SizedBox(
      height: 132,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in data)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    height: 12,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        d.amount == 0 ? '' : num(d.amount),
                        style: TextStyle(
                          fontSize: 9.5,
                          color: d.isCur ? C.brandDark : C.text3,
                          fontWeight: d.isCur ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 26,
                    height: math.max(4, (d.amount / max) * 88),
                    decoration: BoxDecoration(
                      color: d.isCur ? C.brand : const Color(0xFFE6E9ED),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(6),
                        bottomLeft: Radius.circular(3),
                        bottomRight: Radius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(d.label, style: const TextStyle(fontSize: 10.5, color: C.text3)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
