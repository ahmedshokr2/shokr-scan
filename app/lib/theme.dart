import 'package:flutter/material.dart';

/// نفس ألوان الموقع بالظبط، عشان التطبيق والأداة يبقوا حاجة واحدة.
class ScanColors {
  static const bg = Color(0xFF0B1220);
  static const card = Color(0xFF121B2E);
  static const card2 = Color(0xFF0F1728);
  static const line = Color(0xFF1E2A42);
  static const text = Color(0xFFE8EEFC);
  static const muted = Color(0xFF93A4C3);
  static const accent = Color(0xFF22D3A6);
  static const accent2 = Color(0xFF3B82F6);
  static const crit = Color(0xFFFF5D5D);
  static const high = Color(0xFFFF8A4C);
  static const med = Color(0xFFFFB020);
  static const low = Color(0xFF7CC4FF);
  static const ok = Color(0xFF35D07F);
}

/// خط Cairo متغيّر (variable)، فبنحدد الوزن بالـ fontVariations كمان.
TextStyle cairo({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color color = ScanColors.text,
  double height = 1.65,
}) {
  return TextStyle(
    fontFamily: 'Cairo',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
  );
}

/// هل النص فيه حروف عربي؟ (بنستخدمها عشان النصوص الإنجليزية تتكتب LTR).
bool hasArabic(String value) => RegExp(r'[\u0600-\u06FF]').hasMatch(value);

Color severityColor(String severity) {
  switch (severity) {
    case 'critical':
      return ScanColors.crit;
    case 'high':
      return ScanColors.high;
    case 'medium':
      return ScanColors.med;
    case 'low':
      return ScanColors.low;
    case 'info':
    case 'informational':
      return ScanColors.accent2;
    default:
      return ScanColors.muted;
  }
}

String severityLabel(String severity) {
  switch (severity) {
    case 'critical':
      return 'خطير';
    case 'high':
      return 'عالي';
    case 'medium':
      return 'متوسط';
    case 'low':
      return 'منخفض';
    case 'info':
    case 'informational':
      return 'معلومة';
    default:
      return 'معلومة';
  }
}

Color gradeColor(String? grade) {
  switch (grade) {
    case 'A':
      return ScanColors.ok;
    case 'B':
      return ScanColors.accent;
    case 'C':
      return ScanColors.med;
    case 'D':
      return ScanColors.high;
    default:
      return ScanColors.crit;
  }
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: ScanColors.bg,
    canvasColor: ScanColors.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: ScanColors.accent,
      onPrimary: const Color(0xFF04231B),
      secondary: ScanColors.accent2,
      surface: ScanColors.card,
      onSurface: ScanColors.text,
      error: ScanColors.crit,
    ),
    textTheme: base.textTheme.apply(fontFamily: 'Cairo'),
    appBarTheme: AppBarTheme(
      backgroundColor: ScanColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: cairo(size: 18, weight: FontWeight.w700),
      iconTheme: const IconThemeData(color: ScanColors.text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ScanColors.card2,
      hintStyle: cairo(size: 14, color: ScanColors.muted),
      labelStyle: cairo(size: 13, color: ScanColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ScanColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ScanColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A4A7A), width: 1.6),
      ),
    ),
    dividerColor: ScanColors.line,
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ScanColors.card,
      contentTextStyle: cairo(size: 13.5),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
