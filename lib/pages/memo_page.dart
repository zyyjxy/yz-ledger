import 'package:flutter/material.dart';

import '../icons.dart';
import '../models.dart';
import '../sheets/memo_sheet.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/common.dart';

/// 备忘录：按两级分类整理随手记，点卡片编辑，右下角 ＋ 新建
class MemoPage extends StatefulWidget {
  const MemoPage({super.key});

  @override
  State<MemoPage> createState() => _MemoPageState();
}

class _MemoPageState extends State<MemoPage> {
  String? _filterCat;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final store = Store.I;
        final parents = store.memoParents();
        if (_filterCat != null && !parents.any((p) => p.id == _filterCat)) _filterCat = null;
        final all = store.memosSorted;
        final list = _filterCat == null ? all : all.where((m) => m.catId == _filterCat).toList();
        return Column(children: [
          GreenHeader(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('备忘录', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(width: 8),
                Text('${all.length} 条', style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.85))),
                const Spacer(),
                HeaderIconButton(icon: Icons.note_add_outlined, onTap: () => openMemoSheet(context)),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _hchip('全部', _filterCat == null, () => setState(() => _filterCat = null)),
                    for (final p in parents)
                      _hchip(p.name, _filterCat == p.id, () => setState(() => _filterCat = _filterCat == p.id ? null : p.id)),
                  ],
                ),
              ),
            ]),
          ),
          Expanded(
            child: list.isEmpty
                ? _empty(context, all.isEmpty)
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 96 + MediaQuery.of(context).padding.bottom),
                    itemCount: list.length,
                    itemBuilder: (c, i) => _card(context, list[i]),
                  ),
          ),
        ]);
      },
    );
  }

  Widget _hchip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 27,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : const Color(0x2EFFFFFF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? C.brandDark : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context, bool noMemos) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: C.brandLight, borderRadius: BorderRadius.circular(20)),
          child: const Icon(Icons.sticky_note_2_outlined, size: 32, color: C.brand),
        ),
        const SizedBox(height: 14),
        Text(noMemos ? '还没有备忘' : '这个分类下还没有备忘', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
          noMemos ? '把想法、待办随手记下来，可按两级分类整理' : '点右下角 ＋ 写一条，或切到「全部」看看',
          style: const TextStyle(fontSize: 12.5, color: C.text3),
        ),
        if (noMemos) ...[
          const SizedBox(height: 16),
          GhostButton(label: '写第一条', onTap: () => openMemoSheet(context)),
        ],
      ]),
    );
  }

  Widget _card(BuildContext context, Memo m) {
    final hasCat = m.catName.isNotEmpty;
    final c = colorOf(m.catColor);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(R.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.lg),
          onTap: () => openMemoSheet(context, memo: m),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (hasCat) ...[
                  CatIcon(name: m.catIcon, size: 24, radius: 7, iconSize: 14, color: c),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    m.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: hasCat ? c : C.text3),
                  ),
                ),
                const SizedBox(width: 8),
                Text(shortDate(m.updatedAt), style: const TextStyle(fontSize: 11, color: C.text3)),
              ]),
              if (m.title.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  m.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.text, height: 1.35),
                ),
              ],
              if (m.content.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  m.content,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, color: C.text2, height: 1.55),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
