import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

/// 绿色渐变头部
class GreenHeader extends StatelessWidget {
  const GreenHeader({super.key, required this.child, this.paddingBottom = 14});

  final Widget child;
  final double paddingBottom;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, top + 10, 16, paddingBottom),
      decoration: const BoxDecoration(gradient: C.header),
      child: child,
    );
  }
}

/// 头部右上角的圆形图标按钮（半透明白）
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({super.key, required this.icon, this.onTap, this.size = 32});

  final IconData icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(size / 2),
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: Color(0x2EFFFFFF), shape: BoxShape.circle),
        child: Icon(icon, size: size * 0.56, color: Colors.white),
      ),
    );
  }
}

/// 头部的小胶囊按钮（全部类型 / 账户等）
class HeaderChip extends StatelessWidget {
  const HeaderChip({super.key, required this.label, this.onTap, this.trailing});

  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 27,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: Colors.white)),
          if (trailing != null) ...[const SizedBox(width: 4), trailing!],
        ]),
      ),
    );
  }
}

/// 分段控件（支出/入账、全部/支出/入账）
class Seg extends StatelessWidget {
  const Seg({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.light = false,
    this.compact = false,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final bool light;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: light ? const Color(0x33FFFFFF) : const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < labels.length; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              height: 27,
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 13),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == index ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: i == index
                    ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 3, offset: const Offset(0, 1))]
                    : null,
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: i == index
                      ? (light ? C.brandDark : C.text)
                      : (light ? Colors.white.withValues(alpha: 0.85) : C.text2),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// 白卡片
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.margin = const EdgeInsets.only(bottom: 12)});

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(R.lg)),
      child: child,
    );
  }
}

/// 卡片标题行
class PanelHead extends StatelessWidget {
  const PanelHead({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(title, style: T.cardTitle),
          const Spacer(),
          if (trailing != null) Flexible(child: trailing!),
        ],
      ),
    );
  }
}

/// 主按钮
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.onTap, this.height = 46, this.danger = false});

  final String label;
  final VoidCallback? onTap;
  final double height;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: danger ? C.danger : C.brand, borderRadius: BorderRadius.circular(R.md)),
        child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
      ),
    );
  }
}

/// 灰色按钮
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.onTap, this.block = false});

  final String label;
  final VoidCallback? onTap;
  final bool block;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        width: block ? double.infinity : null,
        padding: block ? null : const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(R.md)),
        child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: C.text2)),
      ),
    );
  }
}

/// 底部弹层容器
Future<T?> showAppSheet<T>(
  BuildContext context,
  Widget child, {
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x6B12181E),
    builder: (_) => child,
  );
}

/// 弹层外壳（圆角 + 安全区）
class SheetShell extends StatelessWidget {
  const SheetShell({super.key, required this.child, this.maxHeightFactor = 0.94});

  final Widget child;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * maxHeightFactor;
    return Container(
      constraints: BoxConstraints(maxHeight: h),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: child,
    );
  }
}

/// 弹层标题行：取消 / 标题 / 删除
class SheetHead extends StatelessWidget {
  const SheetHead({
    super.key,
    this.onCancel,
    this.title,
    this.cancelLabel = '取消',
    this.onDelete,
    this.rightLabel,
    this.onRight,
  });

  final VoidCallback? onCancel;
  final String? title;
  final String cancelLabel;
  final VoidCallback? onDelete;
  final String? rightLabel;
  final VoidCallback? onRight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 9),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (title != null)
            Text(title!, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
          Row(
            children: [
              GestureDetector(
                onTap: onCancel ?? () => Navigator.of(context).maybePop(),
                child: Text(cancelLabel, style: const TextStyle(fontSize: 13.5, color: C.text2)),
              ),
              const Spacer(),
              if (onDelete != null)
                GestureDetector(
                  onTap: onDelete,
                  child: const Text('删除', style: TextStyle(fontSize: 13.5, color: C.danger)),
                )
              else if (rightLabel != null)
                GestureDetector(
                  onTap: onRight,
                  child: Text(rightLabel!, style: const TextStyle(fontSize: 13.5, color: C.text2)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/* ---------------- Toast ---------------- */

class Toast {
  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(BuildContext context, String msg) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _entry?.remove();
    _timer?.cancel();
    final bottom = MediaQuery.of(context).padding.bottom + 96;
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: 0,
        right: 0,
        bottom: bottom,
        child: IgnorePointer(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xE61C2026),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                msg,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: Colors.white, height: 1.45),
              ),
            ),
          ),
        ),
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(milliseconds: 2000), () {
      entry.remove();
      if (identical(_entry, entry)) _entry = null;
    });
  }
}

/* ---------------- 确认框 ---------------- */

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  String okText = '确定',
  bool danger = true,
}) async {
  final r = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x6B12181E),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: C.text2, height: 1.6)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.of(ctx).pop(false),
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(R.md)),
                  child: const Text('取消', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.text2)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.of(ctx).pop(true),
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: danger ? C.danger : C.brand,
                    borderRadius: BorderRadius.circular(R.md),
                  ),
                  child: Text(okText, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
  return r ?? false;
}
