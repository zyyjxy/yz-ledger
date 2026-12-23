import 'package:flutter/material.dart';

import '../store.dart';

/// 全屏看图：左右滑动切换，双指缩放，点右上角关闭
Future<void> showImagePreview(BuildContext context, List<String> names, int index) {
  if (names.isEmpty) return Future<void>.value();
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xE6000000),
    builder: (_) => _Preview(names: names, index: index),
  );
}

class _Preview extends StatefulWidget {
  const _Preview({required this.names, required this.index});

  final List<String> names;
  final int index;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  late final PageController _pc = PageController(initialPage: widget.index);
  late int _i = widget.index;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        PageView.builder(
          controller: _pc,
          itemCount: widget.names.length,
          onPageChanged: (v) => setState(() => _i = v),
          itemBuilder: (_, i) {
            final f = Store.I.imageFile(widget.names[i]);
            return InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: f == null
                    ? const Icon(Icons.broken_image_outlined, size: 40, color: Colors.white54)
                    : Image.file(
                        f,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.broken_image_outlined, size: 40, color: Colors.white54),
                      ),
              ),
            );
          },
        ),
        Positioned(
          top: top + 8,
          right: 10,
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 19, color: Colors.white),
            ),
          ),
        ),
        if (widget.names.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 24,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0x33000000),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_i + 1}/${widget.names.length}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 方形缩略图（列表 / 详情里复用）
class RecThumb extends StatelessWidget {
  const RecThumb({super.key, required this.name, this.size = 64, this.radius = 10, this.onTap});

  final String name;
  final double size;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final f = Store.I.imageFile(name);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: f == null
            ? Container(width: size, height: size, color: const Color(0xFFF2F4F6))
            : Image.file(
                f,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: size,
                  height: size,
                  color: const Color(0xFFF2F4F6),
                  child: const Icon(Icons.broken_image_outlined, size: 16, color: Color(0xFFB6BEC7)),
                ),
              ),
      ),
    );
  }
}
