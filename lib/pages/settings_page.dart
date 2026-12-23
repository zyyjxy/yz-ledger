import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../icons.dart';
import '../models.dart';
import '../sheets/acc_edit_sheet.dart';
import '../sheets/cat_edit_sheet.dart';
import '../sheets/memo_cat_sheet.dart';
import '../sheets/update_sheet.dart';
import '../store.dart';
import '../theme.dart';
import '../updater.dart';
import '../utils.dart';
import '../widgets/common.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _export(BuildContext context) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final out = Directory('${dir.path}/export');
      if (!await out.exists()) await out.create(recursive: true);
      final now = DateTime.now();
      final name = 'ledger_backup_${dateStr(now).replaceAll('-', '')}_'
          '${pad2(now.hour)}${pad2(now.minute)}${pad2(now.second)}.json';
      final f = File('${out.path}/$name');
      await f.writeAsString(Store.I.exportJson());
      if (!context.mounted) return;
      await _showExportDone(context, f.path);
    } catch (e) {
      if (!context.mounted) return;
      Toast.show(context, '导出失败：$e');
    }
  }

  Future<void> _showExportDone(BuildContext context, String path) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('已导出', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
              '文件保存在应用目录的 export 文件夹里：',
              style: TextStyle(fontSize: 12, color: C.text3),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
              child: SelectableText(
                path,
                style: const TextStyle(fontSize: 11, height: 1.35, color: C.text2),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: GhostButton(
                  label: '复制路径',
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: path));
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) Toast.show(context, '路径已复制');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: '好',
                  onTap: () => Navigator.of(ctx).pop(),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final dir = await getApplicationDocumentsDirectory();
    if (!context.mounted) return;
    final picked = await showDialog<File>(
      context: context,
      builder: (_) => _ImportPicker(dir: Directory('${dir.path}/export')),
    );
    if (picked == null || !context.mounted) return;
    final name = picked.uri.pathSegments.isEmpty ? picked.path : picked.uri.pathSegments.last;
    final ok = await confirm(
      context,
      title: '导入「$name」？',
      text: '会和现有记录合并，不会覆盖已有数据。',
      okText: '导入',
    );
    if (!ok || !context.mounted) return;
    try {
      final raw = await picked.readAsString();
      final n = Store.I.importJson(raw);
      if (!context.mounted) return;
      Toast.show(context, '已导入 $n 条记录');
    } catch (e) {
      if (!context.mounted) return;
      Toast.show(context, '导入失败：文件格式不对');
    }
  }

  Future<void> _clear(BuildContext context) async {
    final ok = await confirm(
      context,
      title: '清空记账记录？',
      text: '只删除记录，分类和账户会保留。此操作不可撤销。',
      okText: '清空',
    );
    if (!ok || !context.mounted) return;
    Store.I.clearRecs();
    Toast.show(context, '已清空记录');
  }

  Future<void> _reset(BuildContext context) async {
    final ok = await confirm(
      context,
      title: '恢复默认分类与账户？',
      text: '自定义的分类和账户会被移除，记录里的名称快照不受影响。',
      okText: '恢复默认',
    );
    if (!ok || !context.mounted) return;
    Store.I.resetAll();
    Toast.show(context, '已恢复默认');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.I,
      builder: (context, _) {
        final store = Store.I;
        final top = MediaQuery.of(context).padding.top;
        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, top + 10, 16, 6),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: C.line)),
              ),
              child: const Text('设置', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0.2)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
                children: [
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _switchRow('📝', '备忘录', '关闭后底部导航不显示备忘录，已写的内容保留', store.memoEnabled, store.setMemoEnabled),
                  ),
                  _catCard(context, '支出分类', '点分类编辑 · 可加子分类', RecKind.expense),
                  _catCard(context, '入账分类', '自定义类型存在本机', RecKind.income),
                  if (store.memoEnabled) _memoCatCard(context),
                  _accCard(context),
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(children: [
                      _row('📤', '导出数据', '生成 JSON 备份文件', () => _export(context)),
                      _row('📥', '导入数据', '合并备份，不会覆盖已有记录', () => _import(context)),
                      _row('🧹', '清空记账记录', '只删记录，保留分类和账户', () => _clear(context)),
                      _row('♻️', '恢复默认分类与账户', '自定义分类、账户会被移除', () => _reset(context), last: true),
                    ]),
                  ),
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(children: [
                      _staticRow('🏷️', '版本', '两级分类 + 账户 + 图片 + 备忘录', 'v$kAppVersion'),
                      _row('🔄', '检查更新', '从更新源获取最新版本并安装', () => openUpdateSheet(context)),
                      _staticRow('💾', '数据存储', '本机应用目录', '${store.records.length} 笔', last: true),
                    ]),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4, bottom: 8),
                    child: Center(
                      child: Text('YZ记账本 · 本地数据 · 可导出备份', style: TextStyle(fontSize: 11.5, color: C.text3)),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 16, bottom: 12),
                    child: Center(
                      child: Opacity(
                        opacity: 0.035,
                        child: Text(
                          '狱长',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 2,
                            color: C.text,
                          ),
                        ),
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

  Widget _catCard(BuildContext context, String title, String hint, RecKind kind) {
    final parents = Store.I.parents(kind);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PanelHead(title: title, trailing: Text(hint, style: const TextStyle(fontSize: 11.5, color: C.text3))),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in parents) _catChip(context, c),
              _addChip(() => openCatSheet(context, kind: kind)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _switchRow(String emoji, String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          SizedBox(width: 26, child: Text(emoji, style: const TextStyle(fontSize: 15))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 11.5, color: C.text3)),
            ]),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: C.brand,
          ),
        ]),
      ),
    );
  }

  Widget _memoCatCard(BuildContext context) {
    final parents = Store.I.memoParents();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PanelHead(
            title: '备忘录分类',
            trailing: Text('两级分类 · 保存生效', style: TextStyle(fontSize: 11.5, color: C.text3)),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in parents) _memoCatChip(context, c),
              _addChip(() => openMemoCatSheet(context)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _memoCatChip(BuildContext context, MemoCat c) {
    final count = Store.I.memoChildren(c.id).length;
    return GestureDetector(
      onTap: () => openMemoCatSheet(context, cat: c),
      child: Container(
        height: 34,
        padding: const EdgeInsets.only(left: 7, right: 11),
        decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(17)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CatIcon(name: c.icon, size: 20, color: colorOf(c.color)),
          const SizedBox(width: 5),
          Text(c.name, style: const TextStyle(fontSize: 13)),
          if (count > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(color: C.brandLight, borderRadius: BorderRadius.circular(8)),
              child: Text('$count', style: const TextStyle(fontSize: 10, color: C.brandDark)),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _catChip(BuildContext context, Cat c) {
    final count = Store.I.children(c.id).length;
    return GestureDetector(
      onTap: () => openCatSheet(context, cat: c),
      child: Container(
        height: 34,
        padding: const EdgeInsets.only(left: 7, right: 11),
        decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(17)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CatIcon(name: c.icon, size: 20, color: colorOf(c.color)),
          const SizedBox(width: 5),
          Text(c.name, style: const TextStyle(fontSize: 13)),
          if (count > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(color: C.brandLight, borderRadius: BorderRadius.circular(8)),
              child: Text('$count', style: const TextStyle(fontSize: 10, color: C.brandDark)),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _accCard(BuildContext context) {
    final accs = Store.I.accs;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PanelHead(title: '资金账户', trailing: Text('点账户编辑', style: TextStyle(fontSize: 11.5, color: C.text3))),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in accs)
                GestureDetector(
                  onTap: () => openAccSheet(context, acc: a),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.only(left: 7, right: 11),
                    decoration: BoxDecoration(color: C.chip, borderRadius: BorderRadius.circular(17)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      AccIcon(name: a.icon, size: 20, radius: 6),
                      const SizedBox(width: 5),
                      Text(a.name, style: const TextStyle(fontSize: 13)),
                      if (a.liability) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(color: C.dangerBg, borderRadius: BorderRadius.circular(8)),
                          child: const Text('负债', style: TextStyle(fontSize: 10, color: C.dangerInk)),
                        ),
                      ],
                    ]),
                  ),
                ),
              _addChip(() => openAccSheet(context)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _addChip(VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFD8DDE3)),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Text('＋', style: TextStyle(fontSize: 13, color: C.text2)),
          SizedBox(width: 2),
          Text('新增', style: TextStyle(fontSize: 13, color: C.text2)),
        ]),
      ),
    );
  }

  Widget _row(String emoji, String title, String sub, VoidCallback onTap, {bool last = false}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          SizedBox(width: 26, child: Text(emoji, style: const TextStyle(fontSize: 15))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 11.5, color: C.text3)),
            ]),
          ),
          const Icon(Icons.chevron_right, size: 17, color: C.text3),
        ]),
      ),
    );
  }

  Widget _staticRow(String emoji, String title, String sub, String value, {bool last = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
      child: Row(children: [
        SizedBox(width: 26, child: Text(emoji, style: const TextStyle(fontSize: 15))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 11.5, color: C.text3)),
          ]),
        ),
        Text(value, style: const TextStyle(fontSize: 12.5, color: C.text3)),
      ]),
    );
  }
}

/// 导入备份时选文件：默认列出导出目录里的 json，也可以从别的位置挑
class _ImportPicker extends StatefulWidget {
  const _ImportPicker({required this.dir});

  final Directory dir;

  @override
  State<_ImportPicker> createState() => _ImportPickerState();
}

class _ImportPickerState extends State<_ImportPicker> {
  List<File> _files = const <File>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = <File>[];
    try {
      if (await widget.dir.exists()) {
        await for (final e in widget.dir.list()) {
          if (e is File && e.path.toLowerCase().endsWith('.json')) list.add(e);
        }
      }
    } catch (_) {}
    list.sort((a, b) {
      try {
        return b.statSync().modified.compareTo(a.statSync().modified);
      } catch (_) {
        return 0;
      }
    });
    if (!mounted) return;
    setState(() {
      _files = list;
      _loading = false;
    });
  }

  Future<void> _pickOther() async {
    try {
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      final path = f?.path;
      if (path != null && mounted) Navigator.of(context).pop(File(path));
    } catch (e) {
      if (mounted) Toast.show(context, '打开文件选择器失败：$e');
    }
  }

  String _meta(File f) {
    try {
      final s = f.statSync();
      final kb = s.size / 1024;
      final size = kb >= 1024 ? '${(kb / 1024).toStringAsFixed(1)} MB' : '${kb.toStringAsFixed(1)} KB';
      final t = s.modified;
      return '$size · ${dateStr(t).substring(5)} ${pad2(t.hour)}:${pad2(t.minute)}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('导入备份', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text(
            '默认是导出目录里的备份文件，也可以选其他位置',
            style: TextStyle(fontSize: 12, color: C.text3),
          ),
          const SizedBox(height: 12),
          Container(
            constraints: const BoxConstraints(maxHeight: 250),
            decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(22),
                    child: Center(
                      child: Text('读取中…', style: TextStyle(fontSize: 12, color: C.text3)),
                    ),
                  )
                : _files.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 20),
                        child: Center(
                          child: Text(
                            '导出目录里还没有备份文件',
                            style: TextStyle(fontSize: 12, color: C.text3),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: _files.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, color: C.line),
                        itemBuilder: (context, i) {
                          final f = _files[i];
                          final name = f.uri.pathSegments.isEmpty ? f.path : f.uri.pathSegments.last;
                          return InkWell(
                            onTap: () => Navigator.of(context).pop(f),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                const SizedBox(height: 2),
                                Text(_meta(f), style: const TextStyle(fontSize: 10.5, color: C.text3)),
                              ]),
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: GhostButton(label: '其他位置…', onTap: _pickOther)),
            const SizedBox(width: 10),
            Expanded(child: PrimaryButton(label: '取消', onTap: () => Navigator.of(context).pop())),
          ]),
        ]),
      ),
    );
  }
}
