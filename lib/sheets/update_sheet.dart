import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';
import '../updater.dart';
import '../widgets/common.dart';

/// 检查更新：拉取更新源的最新版本，下载 APK 并调起系统安装
Future<void> openUpdateSheet(BuildContext context) {
  return showAppSheet<void>(context, const _UpdateSheet());
}

class _UpdateSheet extends StatefulWidget {
  const _UpdateSheet();

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  bool _loading = true;
  String? _error;
  UpdateInfo? _info;
  bool _downloading = false;
  int _received = 0;
  int _total = 0;
  String? _downloadError;
  bool _installRequested = false;
  bool _needPermission = false;
  String? _apkPath;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
      _downloading = false;
      _received = 0;
      _total = 0;
      _downloadError = null;
      _installRequested = false;
      _needPermission = false;
      _apkPath = null;
    });
    try {
      final info = await Updater.fetchLatest(override: Store.I.updateUrl);
      if (!mounted) return;
      setState(() {
        _info = info;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is UpdateException ? e.message : '检查更新失败：$e';
        _loading = false;
      });
    }
  }

  Future<void> _editSource() async {
    final ctrl = TextEditingController(text: Store.I.updateUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('设置更新源', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: '例如 https://your.host 或 owner/repo',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '填 GitHub 仓库 owner/repo，或一个自建地址（会请求 该地址/releases/latest，返回 GitHub Release 同结构的 JSON）。',
            style: TextStyle(fontSize: 11.5, color: C.text3, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text('当前生效：${Updater.describeSource(Store.I.updateUrl)}', style: const TextStyle(fontSize: 11.5, color: C.text2)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    if (saved == null) return;
    Store.I.setUpdateUrl(saved);
    if (!mounted) return;
    await _check();
  }

  Future<void> _downloadAndInstall() async {
    final info = _info;
    if (info == null || _downloading) return;
    setState(() {
      _downloading = true;
      _downloadError = null;
      _installRequested = false;
      _needPermission = false;
      if (_apkPath == null) {
        _received = 0;
        _total = info.size;
      }
    });
    try {
      var path = _apkPath;
      if (path == null) {
        final file = await Updater.download(
          info,
          onProgress: (r, t) {
            if (!mounted) return;
            setState(() {
              _received = r;
              if (t > 0) _total = t;
            });
          },
        );
        path = file.path;
        _apkPath = path;
      }
      if (!mounted) return;
      final status = await Updater.installApk(path);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        if (status == 'started') {
          _installRequested = true;
        } else if (status == 'permission') {
          _needPermission = true;
        } else {
          _downloadError = '安装包已下载到：$path\n没有找到可用的系统安装器，可在文件管理里手动打开安装。';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadError = e is UpdateException ? e.message : '下载失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return SheetShell(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom + 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetHead(title: '检查更新', cancelLabel: '关闭', onCancel: () => Navigator.of(context).pop()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _body(),
          ),
        ]),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: C.brand)),
          const SizedBox(height: 14),
          Text('正在检查更新…', style: TextStyle(fontSize: 13, color: C.text2.withValues(alpha: 0.9))),
        ]),
      );
    }
    final children = <Widget>[];
    children.add(_versionRow('当前版本', 'v$kAppVersion', '构建号 $kAppVersionCode'));
    if (_error != null) {
      children.add(_notice(Icons.cloud_off_outlined, _error!, color: C.text2));
      children.add(const SizedBox(height: 10));
      children.add(GhostButton(label: '重试', onTap: _check));
    } else if (_info == null) {
      children.add(_notice(Icons.inbox_outlined, '更新源上还没有发布版本', color: C.text2));
      children.add(const SizedBox(height: 10));
      children.add(GhostButton(label: '重新检查', onTap: _check));
    } else {
      final info = _info!;
      final newer = Updater.isNewer(info);
      children.add(_versionRow('最新版本', 'v${info.version}', [
        if (info.versionCode > 0) '构建号 ${info.versionCode}',
        if (info.size > 0) _sizeLabel(info.size),
      ].join(' · ')));
      if (newer) {
        children.add(const SizedBox(height: 10));
        children.add(Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.brandLight, borderRadius: BorderRadius.circular(R.md)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.new_releases_outlined, size: 16, color: C.brandDark),
              SizedBox(width: 6),
              Text('发现新版本', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.brandDark)),
            ]),
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 160),
                child: SingleChildScrollView(
                  child: Text(info.notes, style: const TextStyle(fontSize: 12.5, color: C.text, height: 1.55)),
                ),
              ),
            ],
          ]),
        ));
        children.add(const SizedBox(height: 14));
        if (_downloading) {
          final frac = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
          children.add(ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 6,
              backgroundColor: C.line,
              valueColor: const AlwaysStoppedAnimation(C.brand),
            ),
          ));
          children.add(const SizedBox(height: 8));
          children.add(Text(
            frac == null
                ? '正在下载… ${_sizeLabel(_received)}'
                : '正在下载… ${(frac * 100).round()}%  ·  ${_sizeLabel(_received)} / ${_sizeLabel(_total)}',
            style: const TextStyle(fontSize: 12, color: C.text2),
          ));
        } else if (_installRequested) {
          children.add(_notice(Icons.check_circle_outline, '安装包已下载完成，已调起系统安装界面。\n按系统提示确认安装即可；如果系统提示「允许安装未知应用」，请先允许。', color: C.brandDark));
        } else if (_needPermission) {
          children.add(_notice(Icons.lock_open_outlined, '已打开系统设置：请允许 YZ记账本「安装未知应用」，返回后点下面的「继续安装」（安装包已下载好，不用重新下载）。', color: C.text2));
          children.add(const SizedBox(height: 10));
          children.add(PrimaryButton(label: '继续安装', onTap: _downloadAndInstall));
        } else {
          children.add(PrimaryButton(label: _apkPath != null ? '重新安装' : '下载并安装', onTap: _downloadAndInstall));
        }
        if (_downloadError != null) {
          children.add(const SizedBox(height: 10));
          children.add(_notice(Icons.error_outline, _downloadError!, color: C.dangerInk));
        }
      } else {
        children.add(const SizedBox(height: 6));
        children.add(_notice(Icons.check_circle_outline, '已是最新版本', color: C.brandDark));
        children.add(const SizedBox(height: 10));
        children.add(GhostButton(label: '重新检查', onTap: _check));
      }
    }
    children.add(const SizedBox(height: 14));
    children.add(Row(children: [
      Expanded(
        child: Text(
          '更新源：${Updater.describeSource(Store.I.updateUrl)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: C.text3, height: 1.4),
        ),
      ),
      const SizedBox(width: 8),
      GestureDetector(
        onTap: _downloading ? null : _editSource,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text('设置更新源', style: TextStyle(fontSize: 12, color: C.brandDark, fontWeight: FontWeight.w500)),
        ),
      ),
    ]));
    return SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  String _sizeLabel(int bytes) {
    if (bytes >= 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '$bytes B';
  }

  Widget _versionRow(String label, String value, String sub) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(R.md)),
      child: Row(children: [
        Text(label, style: const TextStyle(fontSize: 13, color: C.text2)),
        const Spacer(),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(fontSize: 11, color: C.text3)),
        ]),
      ]),
    );
  }

  Widget _notice(IconData icon, String text, {required Color color}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color == C.brandDark ? C.brandLight : C.field, borderRadius: BorderRadius.circular(R.md)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 16, color: color)),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: color, height: 1.5))),
      ]),
    );
  }
}
