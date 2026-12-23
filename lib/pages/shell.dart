import 'package:flutter/material.dart';

import '../sheets/entry_sheet.dart';
import '../sheets/memo_sheet.dart';
import '../store.dart';
import '../theme.dart';
import 'assets_page.dart';
import 'detail_page.dart';
import 'memo_page.dart';
import 'settings_page.dart';
import 'stats_page.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// 当前选中的页面（用 id 而不是下标：备忘录开关会改变导航栏的项数）
  String _tab = 'detail';

  Future<void> _add() async {
    if (_tab == 'memo') {
      await openMemoSheet(context);
    } else {
      await openEntrySheet(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final memoOn = Store.I.memoEnabled;
        final tabs = <({String id, IconData icon, IconData active, String label, Widget page})>[
          (id: 'detail', icon: Icons.receipt_long_outlined, active: Icons.receipt_long, label: '明细', page: const DetailPage()),
          (id: 'stats', icon: Icons.pie_chart_outline, active: Icons.pie_chart, label: '统计', page: const StatsPage()),
          (id: 'assets', icon: Icons.account_balance_wallet_outlined, active: Icons.account_balance_wallet, label: '资产', page: const AssetsPage()),
          if (memoOn)
            (id: 'memo', icon: Icons.sticky_note_2_outlined, active: Icons.sticky_note_2, label: '备忘录', page: const MemoPage()),
          (id: 'settings', icon: Icons.settings_outlined, active: Icons.settings, label: '设置', page: const SettingsPage()),
        ];
        var current = tabs.indexWhere((t) => t.id == _tab);
        if (current < 0) {
          // 备忘录被关闭时，如果正停在备忘录页就回到明细
          current = 0;
          _tab = tabs.first.id;
        }
        return Scaffold(
          backgroundColor: C.bg,
          body: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: IndexedStack(
                      index: current,
                      children: [for (final t in tabs) t.page],
                    ),
                  ),
                  _tabbar(bottom, tabs, current),
                ],
              ),
              Positioned(
                right: 18,
                bottom: 58 + bottom + 16,
                child: _fab(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _fab() {
    return GestureDetector(
      onTap: _add,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: C.brand,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: C.brand.withValues(alpha: 0.38), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }

  Widget _tabbar(
    double bottom,
    List<({String id, IconData icon, IconData active, String label, Widget page})> tabs,
    int current,
  ) {
    return Container(
      height: 58 + bottom,
      padding: EdgeInsets.only(bottom: bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: C.line)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _tab = tabs[i].id),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      i == current ? tabs[i].active : tabs[i].icon,
                      size: 22,
                      color: i == current ? C.brand : C.text3,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tabs[i].label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: i == current ? FontWeight.w600 : FontWeight.w400,
                        color: i == current ? C.brand : C.text3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
