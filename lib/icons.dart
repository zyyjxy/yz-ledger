import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// 可选的分类图标（对应 assets/icost/category/<name>.webp）
/// 目录里还有 food_1 / daily_1 这类编号图标，属素材库细节，不进选择器。
const categoryIconNames = <String>[
  '餐饮', '购物', '服饰', '日用', '数码', '交通', '住房', '娱乐', '医疗', '教育',
  '书籍', '旅行', '度假', '宠物', '美妆', '护肤', '运动', '水果', '蔬菜', '烟酒',
  '通讯', '汽车', '维修', '社交', '礼物', '礼金', '红包', '工资', '奖金', '兼职',
  '投资', '退款', '报销', '彩票', '捐赠', '收债', '家人', '育儿', '办公', '福利',
  '应付', '应收-借出', '应付-借入', '分期本金', '金额调整', '转账', '其他',
];

const _accIconDir = 'assets/icost/asset_icons/';
const _accIconPrefix = 'account_';

/// 常用账户图标排在最前，其余按 manifest 顺序（字母序）跟在后面。
const _accIconPreferred = <String>[
  '微信钱包', '支付宝', '储蓄卡', '现金钱包', '信用卡', '云闪付', '数字人民币', '虚拟账户',
  '余额宝', '微信零钱通', '蚂蚁财富', '京东金融', 'QQ钱包', '抖音钱包', '美团钱包',
  '花呗', '京东白条', '微信分付', '借呗', '微粒贷',
  '饭卡', '公交卡', '加油卡', '话费', '会员卡', '医保卡', '公积金', '养老金', '保险',
  '存折', '定期存款', '基金', '股票', '期货', '黄金', '数字货币', '贷款',
  '备用金', '押金', '应收', '应付', '借出', '借入', '其他资产', '其他信用', '其他应付', '其他应收',
];

/// 兜底清单：manifest 读不到时用（都是 assets 里确实存在的图）
const _accIconFallback = <String>[
  '微信钱包', '支付宝', '储蓄卡', '现金钱包', '信用卡', '虚拟账户', '余额宝', '云闪付',
  '微信零钱通', '腾讯理财通', 'QQ钱包', '抖音钱包', '美团钱包', '京东金融', '京东小金库',
  '蚂蚁财富', '蚂蚁花呗', '京东白条', '微信分付', '美团月付', '抖音月付', '借呗', '微粒贷',
  '贷款', '基金', '股票', '黄金', '定期存款', '存折', '公积金', '保险', '养老金',
  '医保卡', '饭卡', '公交卡', '加油卡', '话费', '会员卡', '备用金', '押金', '其他资产',
  '其他信用', '其他应付', '其他应收', '应收', '应付', '借出', '借入', '数字货币',
];

List<String> _accIcons = List<String>.of(_accIconFallback);

/// 可选的账户图标：启动时从 AssetManifest 读取 assets/icost/asset_icons/ 下全部 account_*.webp，
/// 所以素材目录里补图后无需改代码。
List<String> get accountIconNames => _accIcons;

/// 在 main() 里 await 一次；失败也不影响使用（保留兜底清单）。
Future<void> loadIconManifest() async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final found = <String>[];
    for (final path in manifest.listAssets()) {
      if (!path.startsWith('${_accIconDir}${_accIconPrefix}') || !path.endsWith('.webp')) continue;
      final name = path.substring(_accIconDir.length + _accIconPrefix.length, path.length - '.webp'.length);
      if (name.isNotEmpty) found.add(name);
    }
    if (found.isEmpty) return;
    found.sort();
    final ordered = <String>[];
    for (final n in _accIconPreferred) {
      if (found.contains(n)) ordered.add(n);
    }
    for (final n in found) {
      if (!ordered.contains(n)) ordered.add(n);
    }
    _accIcons = ordered;
  } catch (_) {
    // 保持兜底清单
  }
}

/// 根据账户名称猜一个图标（新建账户时用）
String guessAccIcon(String name) {
  final n = name.trim();
  if (n.isEmpty) return '现金钱包';
  final aliases = <String, String>{
    '微信': '微信钱包',
    '支付宝': '支付宝',
    '花呗': '蚂蚁花呗',
    '余额宝': '余额宝',
    '白条': '京东白条',
    '银行卡': '储蓄卡',
    '银行': '储蓄卡',
    '信用卡': '信用卡',
    '现金': '现金钱包',
    '零钱': '微信零钱通',
    '云闪付': '云闪付',
    '医保': '医保卡',
    '社保': '医保卡',
    '公积金': '公积金',
    '饭卡': '饭卡',
    '公交': '公交卡',
    '加油': '加油卡',
    '话费': '话费',
    '基金': '基金',
    '股票': '股票',
    '黄金': '黄金',
    '定期': '定期存款',
    '存折': '存折',
    '贷款': '贷款',
    '借': '借入',
  };
  for (final e in aliases.entries) {
    if (n.contains(e.key) && _accIcons.contains(e.value)) return e.value;
  }
  for (final icon in _accIcons) {
    if (n.contains(icon)) return icon;
  }
  return '现金钱包';
}

String catIconAsset(String name) => 'assets/icost/category/$name.webp';

String accIconAsset(String name) => '$_accIconDir$_accIconPrefix$name.webp';

Color colorOf(String hex) {
  var h = hex.replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16) ?? 0xFF3FBF7C;
  return Color(v);
}

/// 分类图标：圆形底 + webp 图；找不到图就退化成圆点
class CatIcon extends StatelessWidget {
  const CatIcon({
    super.key,
    required this.name,
    this.size = 38,
    this.bg,
    this.radius,
    this.color = C.brand,
    this.iconSize,
  });

  final String name;
  final double size;
  final Color? bg;
  final double? radius;
  final Color color;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg ?? _tint(color),
        borderRadius: BorderRadius.circular(radius ?? size / 2),
      ),
      padding: EdgeInsets.all(size * 0.18),
      child: Image.asset(
        catIconAsset(name),
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => Icon(Icons.local_offer_outlined, size: size * 0.5, color: color),
      ),
    );
  }

  static Color _tint(Color c) => Color.alphaBlend(c.withValues(alpha: 0.10), Colors.white);
}

/// 账户图标：圆角方底 + webp 图。
/// 素材里有一半账户图是「白色线稿」（储蓄卡/信用卡/现金/基金…），画在浅底上等于看不见，
/// 这批改成「实色底 + 白色线稿」，颜色按账户类型取，保证每个账户图标都看得清。
class AccIcon extends StatelessWidget {
  const AccIcon({super.key, required this.name, this.size = 38, this.radius = 12});

  final String name;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final whiteGlyph = whiteGlyphAccIcons.contains(name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: whiteGlyph ? accTileColor(name) : C.chip,
        borderRadius: BorderRadius.circular(radius),
      ),
      padding: EdgeInsets.all(size * (whiteGlyph ? 0.20 : 0.16)),
      child: Image.asset(
        accIconAsset(name),
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => Icon(
          Icons.credit_card,
          size: size * 0.55,
          color: whiteGlyph ? Colors.white : C.text3,
        ),
      ),
    );
  }
}

/// 白色线稿的账户图标（Pillow 扫过一遍：亮度 ≥0.85 且饱和度 <0.25）
const Set<String> whiteGlyphAccIcons = {
  'Apple ID', 'PASMO', 'Paga', 'QQ钱包', 'Tmoney', 'WOWPASS', '京东小金库', '京东金条',
  '亲情账户', '会员卡', '保险', '信用卡', '借入', '借出', '储蓄卡', '八达通', '公交卡',
  '公积金', '其他信用', '其他充值卡', '其他应付', '其他应收', '其他资产', '其它理财',
  '养老金', '加油卡', '医保卡', '基金', '存折', '定期存款', '小荷包', '应付', '应收',
  '微信分付', '微信零钱通', '微粒贷', '押金', '数字货币', '期货', '澳门通', '现金钱包',
  '股票', '腾讯理财通', '虚拟账户', '蚂蚁财富', '话费', '贷款', '饭卡', '黄金',
};

const Map<String, Color> _accTileColors = {
  '微信钱包': Color(0xFF07C160), '微信零钱通': Color(0xFF07C160), '微信分付': Color(0xFF07C160),
  '支付宝': Color(0xFF1677FF), '蚂蚁财富': Color(0xFF1677FF), '余额宝': Color(0xFF1677FF), '余利宝': Color(0xFF1677FF),
  'QQ钱包': Color(0xFF12B7F5), '云闪付': Color(0xFFE60012), '数字人民币': Color(0xFFD6271F),
  '京东小金库': Color(0xFFE1251B), '京东金条': Color(0xFFE1251B), '京东白条': Color(0xFFE1251B),
  '京东金融': Color(0xFFE1251B), '京东E卡': Color(0xFFE1251B), '京东超市卡': Color(0xFFE1251B),
  '抖音钱包': Color(0xFF161823), '抖音月付': Color(0xFF161823),
  '美团钱包': Color(0xFFFFB300), '美团月付': Color(0xFFFFB300), '美团借钱': Color(0xFFFFB300),
  '储蓄卡': Color(0xFF3B7EF0), '信用卡': Color(0xFFF0A02A), '现金钱包': Color(0xFF3FBF7C),
  '虚拟账户': Color(0xFF6C7BFF), '亲情账户': Color(0xFFF06292), '小荷包': Color(0xFFF2994A),
  '公交卡': Color(0xFF2F80ED), '加油卡': Color(0xFFEB5757), '话费': Color(0xFF27AE60),
  '会员卡': Color(0xFF9B51E0), '饭卡': Color(0xFFF0A02A), '医保卡': Color(0xFF2D9CDB),
  '公积金': Color(0xFF219653), '养老金': Color(0xFFF2994A), '保险': Color(0xFF6C7BFF),
  '存折': Color(0xFF3B7EF0), '定期存款': Color(0xFF12B886), '押金': Color(0xFF8A94A6),
  '基金': Color(0xFFE5484D), '股票': Color(0xFFE5484D), '期货': Color(0xFFE5484D),
  '黄金': Color(0xFFC99A18), '其它理财': Color(0xFF12B886), '腾讯理财通': Color(0xFF12B886),
  '数字货币': Color(0xFFF7931A), '贷款': Color(0xFFE5484D), '微粒贷': Color(0xFF12B886),
  '借出': Color(0xFF12B886), '借入': Color(0xFFE5484D),
  '应收': Color(0xFF12B886), '其他应收': Color(0xFF12B886),
  '应付': Color(0xFFE5484D), '其他应付': Color(0xFFE5484D),
  '其他资产': Color(0xFF5D6570), '其他信用': Color(0xFF6B7280), '其他充值卡': Color(0xFF9B51E0),
  '八达通': Color(0xFFE1251B), '澳门通': Color(0xFFE1251B), '澳门钱包': Color(0xFFE1251B),
  'Apple ID': Color(0xFF1B1F24), 'PASMO': Color(0xFF2F80ED), 'Suica': Color(0xFFF2994A),
  'ICOCA': Color(0xFF2F80ED), 'Tmoney': Color(0xFFE5484D), 'WOWPASS': Color(0xFF6C7BFF),
  'YouTrip': Color(0xFFF0A02A), 'TNG eWallet': Color(0xFF1677FF), 'PayMe': Color(0xFFE5484D),
  'PayPay': Color(0xFFE5484D), 'LINE Pay': Color(0xFF06C755), 'PayPal': Color(0xFF003087),
  'Chipper Cash': Color(0xFF12B886), 'Paga': Color(0xFF00B0F0), 'UseTimon': Color(0xFFF0A02A),
};

const _accTileFallback = <Color>[
  Color(0xFF3FBF7C), Color(0xFF3B7EF0), Color(0xFFF0A02A), Color(0xFFE5484D),
  Color(0xFF6C7BFF), Color(0xFF12B886), Color(0xFF9B51E0), Color(0xFF2D9CDB),
];

Color accTileColor(String name) {
  final c = _accTileColors[name];
  if (c != null) return c;
  var h = 0;
  for (final u in name.codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return _accTileFallback[h % _accTileFallback.length];
}
