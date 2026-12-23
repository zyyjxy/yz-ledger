import 'package:flutter/material.dart';

/// 与 Web 版 style.css 的 :root 变量一一对应
class C {
  static const brand = Color(0xFF3FBF7C);
  static const brandDark = Color(0xFF33A869);
  static const brandLight = Color(0xFFE9F8F1);
  static const income = Color(0xFFF0A02A);
  static const incomeBg = Color(0xFFFDF5E7);
  static const incomeInk = Color(0xFFC9821A);
  static const danger = Color(0xFFE5484D);
  static const dangerBg = Color(0xFFFDECEC);
  static const dangerInk = Color(0xFFC93A3F);
  static const text = Color(0xFF1B1F24);
  static const text2 = Color(0xFF5D6570);
  static const text3 = Color(0xFF9AA2AC);
  static const bg = Color(0xFFF2F4F6);
  static const card = Colors.white;
  static const line = Color(0xFFEEF0F3);
  static const chip = Color(0xFFF4F6F8);
  static const field = Color(0xFFF7F8FA);
  static const key = Color(0xFFF5F7F9);

  /// 头部绿色渐变（160deg #45c885 → #3fbf7c → #37b473）
  static const header = LinearGradient(
    begin: Alignment(-0.94, -1),
    end: Alignment(0.94, 1),
    colors: [Color(0xFF45C885), Color(0xFF3FBF7C), Color(0xFF37B473)],
    stops: [0.0, 0.55, 1.0],
  );
}

class T {
  static const h1 = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0.2);
  static const cardTitle = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600);
  static const muted = TextStyle(fontSize: 11.5, color: C.text3);
  static const body = TextStyle(fontSize: 14, color: C.text);
  static const body2 = TextStyle(fontSize: 13, color: C.text2);
  static const small = TextStyle(fontSize: 11.5, color: C.text3);
  static const recName = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500);
  static const recSub = TextStyle(fontSize: 11.5, color: C.text3);
  static const amount = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]);
  static const bigTotal = TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.15, fontFeatures: [FontFeature.tabularFigures()]);
  static const curBig = TextStyle(fontSize: 19, fontWeight: FontWeight.w600);
  static const amountLine = TextStyle(fontSize: 38, fontWeight: FontWeight.w700, letterSpacing: -0.8, fontFeatures: [FontFeature.tabularFigures()]);
  static const curAmountLine = TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: C.text2);
}

/// 圆角常量
class R {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
}
