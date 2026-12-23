import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 当前版本号（与 pubspec.yaml 的 version 保持一致：2.5.0+8）
const String kAppVersion = '2.5.0';
const int kAppVersionCode = 8;

/// 更新源：GitHub 仓库（owner/repo），默认指向正式发布仓库；构建时可用 --dart-define=UPDATE_REPO=owner/repo 覆盖
const String kUpdateRepo = String.fromEnvironment('UPDATE_REPO', defaultValue: 'zyyjxy/yz-ledger');

/// 自定义更新源主机（例如 https://your.host）。为空时走 GitHub API。
const String kUpdateHost = String.fromEnvironment('UPDATE_HOST', defaultValue: '');

class UpdateException implements Exception {
  UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

class UpdateInfo {
  UpdateInfo({
    required this.version,
    required this.versionCode,
    required this.apkUrl,
    required this.notes,
    required this.size,
    this.sha256,
    this.name = '',
  });

  /// 不带 v 前缀的版本号，如 2.6.0
  final String version;
  final int versionCode;
  final String apkUrl;
  final String notes;
  final int size;
  final String? sha256;
  final String name;
}

class Updater {
  static const MethodChannel _channel = MethodChannel('yz_ledger/update');

  /// 解析更新源根地址：优先用设置里手填的，其次内置的正式发布仓库。返回 null 表示没有可用来源。
  static String? baseUrl([String override = '']) {
    final o = override.trim();
    if (o.isNotEmpty) return _normalize(o);
    if (kUpdateHost.trim().isNotEmpty) return _normalize(kUpdateHost);
    if (kUpdateRepo.trim().isNotEmpty && kUpdateRepo.contains('/')) {
      return 'https://api.github.com/repos/${kUpdateRepo.trim()}';
    }
    return null;
  }

  /// 支持三种写法：完整地址 https://host、GitHub 简写 owner/repo、裸主机 host
  static String _normalize(String s) {
    final t = _clean(s);
    if (t.contains('://')) return t;
    if (RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$').hasMatch(t)) return 'https://api.github.com/repos/$t';
    return 'https://$t';
  }

  static String _clean(String s) {
    var t = s.trim();
    while (t.endsWith('/')) {
      t = t.substring(0, t.length - 1);
    }
    return t;
  }

  /// 更新源地址的展示文本
  static String describeSource([String override = '']) => baseUrl(override) ?? '未配置';

  /// 拉取最新版本信息。返回 null 表示更新源上还没有发布任何版本（HTTP 404）。
  ///
  /// 默认的正式发布仓库走两条路：先读 Release 附带的 latest.json 清单
  /// （静态资源，不限流，国内也更容易访问），读不到再走 GitHub API。
  static Future<UpdateInfo?> fetchLatest({String override = '', Duration timeout = const Duration(seconds: 12)}) async {
    final base = baseUrl(override);
    if (base == null) {
      throw UpdateException('还没有配置更新源。点下方「设置更新源」填入发布地址（GitHub 仓库 owner/repo 或自建地址）。');
    }
    final custom = override.trim().isNotEmpty || kUpdateHost.trim().isNotEmpty;
    if (!custom && base.startsWith('https://api.github.com/repos/')) {
      final repo = base.substring('https://api.github.com/repos/'.length);
      final manifestUrl = Uri.parse('https://github.com/$repo/releases/latest/download/latest.json');
      try {
        final body = await _getText(manifestUrl, timeout: timeout);
        if (body != null) return parseRelease(body);
      } catch (_) {
        // 清单读不到或格式不对时回落到 GitHub API
      }
    }
    final body = await _getText(Uri.parse('$base/releases/latest'), timeout: timeout);
    if (body == null) return null;
    return parseRelease(body);
  }

  /// GET 文本；404 返回 null，其余非 200 抛出带提示的 UpdateException。
  static Future<String?> _getText(Uri url, {required Duration timeout}) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.getUrl(url).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'YZLedger/$kAppVersion');
      req.followRedirects = true;
      req.maxRedirects = 6;
      final resp = await req.close().timeout(timeout);
      final body = await resp.transform(utf8.decoder).join().timeout(timeout);
      if (resp.statusCode == 404) return null;
      if (resp.statusCode != 200) {
        throw UpdateException('更新源返回 ${resp.statusCode}，稍后再试');
      }
      return body;
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw UpdateException('连接更新源超时，请检查网络后再试');
    } on SocketException {
      throw UpdateException('连不上更新源，请检查网络后再试');
    } on HandshakeException {
      throw UpdateException('更新源的 HTTPS 证书校验失败');
    } on FormatException {
      throw UpdateException('更新源返回的数据格式不对');
    } finally {
      client.close(force: true);
    }
  }

  /// 解析 GitHub Release（或同结构自建接口）的 JSON
  static UpdateInfo parseRelease(String body) {
    final data = jsonDecode(body);
    if (data is! Map) throw UpdateException('更新源返回的数据格式不对');
    if (data['draft'] == true) throw UpdateException('最新版本还是草稿，稍后再试');
    final rawTag = (data['tag_name'] ?? data['version'] ?? '').toString();
    final version = rawTag.replaceFirst(RegExp(r'^[vV]'), '').trim();
    if (version.isEmpty) throw UpdateException('更新源没有给出可用的版本号');
    String? apkUrl;
    var apkName = '';
    var size = 0;
    final assets = data['assets'];
    if (assets is List) {
      for (final a in assets) {
        if (a is Map && a['name'].toString().toLowerCase().endsWith('.apk')) {
          apkUrl = a['browser_download_url']?.toString();
          apkName = a['name'].toString();
          size = int.tryParse('${a['size'] ?? 0}') ?? 0;
          break;
        }
      }
    }
    apkUrl ??= data['apk_url']?.toString();
    // 自建清单（Release 附带的 latest.json）把文件名和大小放在顶层
    if (apkName.isEmpty) apkName = (data['apk_name'] ?? '').toString();
    if (size == 0) size = int.tryParse('${data['size'] ?? 0}') ?? 0;
    if (apkUrl == null || apkUrl.isEmpty) throw UpdateException('这个版本没有附带 APK 安装包');
    final code = int.tryParse('${data['version_code'] ?? data['versionCode'] ?? 0}') ?? 0;
    return UpdateInfo(
      version: version,
      versionCode: code,
      apkUrl: apkUrl,
      notes: (data['body'] ?? data['notes'] ?? '').toString().trim(),
      size: size,
      sha256: data['sha256']?.toString(),
      name: apkName,
    );
  }

  /// 比较两个版本号（忽略 v 前缀与 +build 后缀），a > b 返回正数
  static int compareVersions(String a, String b) {
    List<int> parts(String v) {
      final core = v.replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
      return core.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    }

    final pa = parts(a);
    final pb = parts(b);
    final n = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < n; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x - y;
    }
    return 0;
  }

  /// 更新源上的版本是否比当前新
  static bool isNewer(UpdateInfo info, {String current = kAppVersion, int currentCode = kAppVersionCode}) {
    final c = compareVersions(info.version, current);
    if (c != 0) return c > 0;
    return info.versionCode > currentCode;
  }

  /// 下载 APK 到应用缓存目录，返回文件。下载中断或校验失败会抛 UpdateException。
  static Future<File> download(
    UpdateInfo info, {
    void Function(int received, int total)? onProgress,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final cache = await getTemporaryDirectory();
    final dir = Directory('${cache.path}/update');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safeName = info.name.isNotEmpty && info.name.endsWith('.apk') ? info.name : 'yz_ledger_${info.version}.apk';
    final target = File('${dir.path}/$safeName');
    final part = File('${target.path}.part');
    if (await part.exists()) await part.delete();
    final client = HttpClient()..connectionTimeout = timeout;
    IOSink? sink;
    try {
      final req = await client.getUrl(Uri.parse(info.apkUrl)).timeout(timeout);
      req.headers.set(HttpHeaders.userAgentHeader, 'YZLedger/$kAppVersion');
      req.followRedirects = true;
      req.maxRedirects = 6;
      final resp = await req.close().timeout(timeout);
      if (resp.statusCode != 200) {
        throw UpdateException('下载安装包失败（${resp.statusCode}）');
      }
      final total = resp.contentLength > 0 ? resp.contentLength : info.size;
      var received = 0;
      sink = part.openWrite();
      await for (final chunk in resp.timeout(timeout)) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (received <= 0) throw UpdateException('下载到的安装包是空的');
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      return target;
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw UpdateException('下载超时，请检查网络后再试');
    } on SocketException {
      throw UpdateException('下载中断，请检查网络后再试');
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      client.close(force: true);
    }
  }

  /// 调起系统安装界面。返回 started（已打开安装界面）/ permission（已打开「安装未知应用」授权页）/
  /// missing（文件不存在）/ failed（没有可用的安装器）。
  static Future<String> installApk(String path) async {
    try {
      final status = await _channel.invokeMethod<String>('installApk', {'path': path});
      return status ?? 'failed';
    } on PlatformException {
      return 'failed';
    } on MissingPluginException {
      return 'failed';
    }
  }
}
