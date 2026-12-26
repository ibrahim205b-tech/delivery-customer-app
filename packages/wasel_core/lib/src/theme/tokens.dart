import 'package:flutter/material.dart';

/// لوحة ألوان كاملة لتطبيق واحد. كل تطبيق يختار لوحته عند التشغيل ([WColors.palette]).
///
/// الأدوار (نفسها بكل اللوحات حتى ما تتغيّر الشاشات):
/// - [ink]: أغمق لون؛ نص فوق [lime] ونص أساسي بالنهاري.
/// - [lime]: لون التمييز (تعبئة الأزرار الرئيسية والشارات) ونصه دائماً [ink].
/// - [blue]: لون التفاعل (روابط، أسعار، تعبئة نصها أبيض).
/// - [night]: الأسطح المميِّزة الداكنة/الملوّنة ونصها أبيض.
class WPalette {
  const WPalette({
    required this.name,
    required this.ink,
    required this.lime,
    required this.blue,
    required this.graphite,
    required this.inkSurface,
    required this.limeDeep,
    required this.night,
    required this.nightDark,
    required this.fgDark,
    required this.linkDark,
    required this.paper,
    required this.paperDark,
    required this.surfaceDark,
    required this.surfaceAlt,
    required this.surfaceAltDark,
    required this.line,
    required this.lineDark,
    required this.inkMuted,
    required this.inkMutedDark,
    required this.inkFaint,
    required this.inkFaintDark,
    required this.limeSoft,
    required this.limeSoftDark,
    required this.blueSoft,
    required this.blueSoftDark,
    this.bodyFont = kWaselFont,
    this.displayFont = kWaselFont,
    this.coral = const Color(0xFFFF6A4D),
    this.mint = const Color(0xFF14B88F),
  });
  final String name;
  final Color ink, lime, blue, graphite, inkSurface, limeDeep, night, nightDark, fgDark, linkDark;
  final Color paper, paperDark, surfaceDark, surfaceAlt, surfaceAltDark, line, lineDark;
  final Color inkMuted, inkMutedDark, inkFaint, inkFaintDark, limeSoft, limeSoftDark, blueSoft, blueSoftDark;
  final Color coral, mint;

  /// خط النص وخط العناوين/الأرقام لهاي الهوية
  final String bodyFont, displayFont;

  /// هوية واصل الأصلية (حبر + ليموني + أزرق) — تطبيقا التاجر/السائق والإدارة
  static const classic = WPalette(
    name: 'classic',
    ink: Color(0xFF17191B),
    lime: Color(0xFFC7F464),
    blue: Color(0xFF3979E8),
    graphite: Color(0xFF2E3135),
    inkSurface: Color(0xFF232629),
    limeDeep: Color(0xFF8FB02B),
    night: Color(0xFF17191B),
    nightDark: Color(0xFF1F2124),
    fgDark: Color(0xFFEFEDE6),
    linkDark: Color(0xFF86AEF5),
    paper: Color(0xFFF3F0E8),
    paperDark: Color(0xFF0D0E0F),
    surfaceDark: Color(0xFF17191B),
    surfaceAlt: Color(0xFFE9E5DA),
    surfaceAltDark: Color(0xFF222427),
    line: Color(0xFFE2DED3),
    lineDark: Color(0xFF2D3034),
    inkMuted: Color(0xFF5E6368),
    inkMutedDark: Color(0xFFA5A9AE),
    inkFaint: Color(0xFF9A9EA3),
    inkFaintDark: Color(0xFF6F7378),
    limeSoft: Color(0xFFEDF8CB),
    limeSoftDark: Color(0xFF283214),
    blueSoft: Color(0xFFE2ECFC),
    blueSoftDark: Color(0xFF16264A),
  );

  /// هوية «كاشي» لتطبيق الزبون (٢٠٢٦): أزرق الكاشي البغدادي + فيروزي، على أبيض نظيف، ونص كحلي.
  /// الفيروزي = تعبئة الفعل الرئيسي (نصه كحلي)، والأزرق = الروابط والأسعار والأسطح المميِّزة.
  static const kashi = WPalette(
    name: 'kashi',
    ink: Color(0xFF0E1838),
    lime: Color(0xFF19B5AE),
    blue: Color(0xFF1B3FA0),
    graphite: Color(0xFF2A3658),
    inkSurface: Color(0xFF16224A),
    limeDeep: Color(0xFF0E8C87),
    night: Color(0xFF1B3FA0),
    nightDark: Color(0xFF16224A),
    fgDark: Color(0xFFEEF2FB),
    linkDark: Color(0xFF8FA8F0),
    paper: Color(0xFFF7F9FE),
    paperDark: Color(0xFF0A1128),
    surfaceDark: Color(0xFF111B3A),
    surfaceAlt: Color(0xFFF2F5FC),
    surfaceAltDark: Color(0xFF1A2650),
    line: Color(0xFFE3E8F4),
    lineDark: Color(0xFF26335E),
    inkMuted: Color(0xFF5A6482),
    inkMutedDark: Color(0xFFA9B3D3),
    inkFaint: Color(0xFF8A93AE),
    inkFaintDark: Color(0xFF6E7899),
    limeSoft: Color(0xFFDDF4F2),
    limeSoftDark: Color(0xFF0F3533),
    blueSoft: Color(0xFFE4EAFA),
    blueSoftDark: Color(0xFF16245A),
    coral: Color(0xFFE8432E),
    mint: Color(0xFF1F9A73),
  );

  /// «وصل»: باذنجاني غامق + ليموني على ورق كريمي، وفكرة الوصل (الفاتورة) بالحواف المسننة والخطوط المتقطعة.
  /// الليموني سطح الفعل الرئيسي ونصه دائماً حبر، والباذنجاني للأسعار والروابط والأسطح المميِّزة.
  static const wasl = WPalette(
    name: 'wasl',
    ink: Color(0xFF241631),
    lime: Color(0xFFC8E64A),
    blue: Color(0xFF4A2A6B),
    graphite: Color(0xFF4A3D57),
    inkSurface: Color(0xFF2F1E40),
    limeDeep: Color(0xFF4C6A00),
    night: Color(0xFF4A2A6B),
    nightDark: Color(0xFF2F1E40),
    fgDark: Color(0xFFF3EEF7),
    linkDark: Color(0xFFC9B2E6),
    paper: Color(0xFFFBF6EC),
    paperDark: Color(0xFF17101F),
    surfaceDark: Color(0xFF211830),
    surfaceAlt: Color(0xFFF6F0E4),
    surfaceAltDark: Color(0xFF2A2038),
    line: Color(0xFFE9E0D2),
    lineDark: Color(0xFF3A2E48),
    inkMuted: Color(0xFF6E6178),
    inkMutedDark: Color(0xFFB7ABC2),
    inkFaint: Color(0xFF9A8FA3),
    inkFaintDark: Color(0xFF7D718A),
    limeSoft: Color(0xFFEEF6CC),
    limeSoftDark: Color(0xFF2E3A10),
    blueSoft: Color(0xFFEDE5F5),
    blueSoftDark: Color(0xFF33244A),
    coral: Color(0xFFE4572E),
    mint: Color(0xFF2E8B57),
    bodyFont: 'packages/wasel_core/Tajawal',
    displayFont: 'packages/wasel_core/BalooBhaijaan2',
  );

  /// هوية «نبض» لتطبيق الزبون: أرضية فاتحة دافئة، أسود للأفعال المهمة،
  /// بنفسجي واصل للتفاعل والأسعار، وأصفر برتقالي للعروض والتنبيهات.
  static const nabd = WPalette(
    name: 'nabd',
    ink: Color(0xFF111014),
    lime: Color(0xFFFFB21E),
    blue: Color(0xFF5B2EFF),
    graphite: Color(0xFF2A2830),
    inkSurface: Color(0xFF1C1A22),
    limeDeep: Color(0xFF9A6200),
    night: Color(0xFF111014),
    nightDark: Color(0xFF1C1A22),
    fgDark: Color(0xFFF3F1EC),
    linkDark: Color(0xFFA48BFF),
    paper: Color(0xFFF5F3EF),
    paperDark: Color(0xFF0E0D12),
    surfaceDark: Color(0xFF18171D),
    surfaceAlt: Color(0xFFEDE9E2),
    surfaceAltDark: Color(0xFF222128),
    line: Color(0xFFE6E2DA),
    lineDark: Color(0xFF2E2C35),
    inkMuted: Color(0xFF6B6875),
    inkMutedDark: Color(0xFFA8A4B0),
    inkFaint: Color(0xFF9A96A0),
    inkFaintDark: Color(0xFF75717E),
    limeSoft: Color(0xFFFFF0CF),
    limeSoftDark: Color(0xFF3A2A08),
    blueSoft: Color(0xFFEDE7FF),
    blueSoftDark: Color(0xFF241A4D),
    coral: Color(0xFFE5484D),
    mint: Color(0xFF0B7A5A),
    bodyFont: 'IBMPlexArabic', // من أصول تطبيق الزبون
    displayFont: 'packages/wasel_core/Alexandria',
  );

  /// هوية تطبيق الزبون (الإصدار 6): برتقالي واصل الغامق + أصفر مشمس، على أبيض دافئ.
  /// البرتقالي الغامق = العلامة والأسطح المميِّزة والروابط، الأصفر = الفعل السريع والتكسي، والإسبريسو للنص.
  static const customer = WPalette(
    name: 'customer',
    ink: Color(0xFF0B1B33),
    lime: Color(0xFFFD5A17),
    blue: Color(0xFF003060),
    graphite: Color(0xFF23344F),
    inkSurface: Color(0xFF0A2A55),
    limeDeep: Color(0xFFD9470B),
    night: Color(0xFF003060),
    nightDark: Color(0xFF0A2A55),
    fgDark: Color(0xFFF2F5FA),
    linkDark: Color(0xFFFF8A57),
    paper: Color(0xFFF5F7FB),
    paperDark: Color(0xFF071324),
    surfaceDark: Color(0xFF0D1D35),
    surfaceAlt: Color(0xFFEAF0F8),
    surfaceAltDark: Color(0xFF142843),
    line: Color(0xFFE1E8F2),
    lineDark: Color(0xFF22385A),
    inkMuted: Color(0xFF5A6B85),
    inkMutedDark: Color(0xFFA7B6CC),
    inkFaint: Color(0xFF98A6BA),
    inkFaintDark: Color(0xFF6B7C96),
    limeSoft: Color(0xFFFFE7DC),
    limeSoftDark: Color(0xFF3D1A0A),
    blueSoft: Color(0xFFE1EAF7),
    blueSoftDark: Color(0xFF10294D),
    coral: Color(0xFFE8432E),
    mint: Color(0xFF1F9A73),
  );
}

/// ألوان واصل، بوضعين نهاري وليلي، حسب لوحة التطبيق الحالية.
/// الليموني ([lime]) ما يُستخدم أبداً كنص على خلفية فاتحة — للنص الملوّن على الفاتح استخدم [link].
abstract final class WColors {
  /// لوحة التطبيق. يضبطها التطبيق قبل التشغيل (الافتراضي: الهوية الأصلية).
  static WPalette palette = WPalette.classic;

  /// الوضع الحالي. يغيّره [WaselThemeController] فقط.
  static bool isDark = false;
  static Color _m(Color light, Color dark) => isDark ? dark : light;

  // ---- الهوية ----
  static Color get ink => palette.ink;
  static Color get graphite => palette.graphite;
  static Color get lime => palette.lime;
  static Color get limeDeep => palette.limeDeep;
  static Color get inkSurface => palette.inkSurface;
  static Color get blue => palette.blue;
  static Color get coral => palette.coral;
  static Color get mint => palette.mint;
  static const white = Color(0xFFFFFFFF); // نص/أيقونات فوق الأسطح الداكنة
  static const success = Color(0xFF1E8A5A);
  static const warning = Color(0xFFB57514);
  static const danger = Color(0xFFD2412F);

  // ---- تتغيّر حسب الوضع ----
  static Color get fg => _m(palette.ink, palette.fgDark); // النص الأساسي
  static Color get link => _m(palette.blue, palette.linkDark);
  static Color get paper => _m(palette.paper, palette.paperDark);
  static Color get surface => _m(white, palette.surfaceDark);
  static Color get surfaceAlt => _m(palette.surfaceAlt, palette.surfaceAltDark);
  static Color get line => _m(palette.line, palette.lineDark);
  static Color get inkMuted => _m(palette.inkMuted, palette.inkMutedDark);
  static Color get inkFaint => _m(palette.inkFaint, palette.inkFaintDark);
  static Color get limeSoft => _m(palette.limeSoft, palette.limeSoftDark);
  static Color get blueSoft => _m(palette.blueSoft, palette.blueSoftDark);
  static Color get successSoft => _m(const Color(0xFFDDF1E6), const Color(0xFF12301F));
  static Color get warningSoft => _m(const Color(0xFFF7EBD3), const Color(0xFF33270F));
  static Color get dangerSoft => _m(const Color(0xFFFAE3DF), const Color(0xFF3A1A15));

  /// الأسطح المميِّزة (البطاقة الرئيسية، الشريط الجانبي)
  static Color get night => _m(palette.night, palette.nightDark);
}

/// المسافات على شبكة 4
abstract final class WSpace {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
  static const page = 20.0;
}

/// الزوايا: مدروسة لا دائرية بالكامل. الأزرار 14، البطاقات 20، الأقسام الكبيرة 28.
abstract final class WRadius {
  static const xs = 6.0;
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
  static const pill = 999.0;
  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// ظل واحد خفيف للعناصر الطافية فقط (شريط السلة، الأوراق السفلية)
abstract final class WShadow {
  static List<BoxShadow> get soft => [BoxShadow(color: WColors.isDark ? const Color(0x66000000) : WColors.ink.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, 6))];
  static List<BoxShadow> get lifted => [BoxShadow(color: WColors.isDark ? const Color(0x99000000) : WColors.ink.withValues(alpha: 0.15), blurRadius: 30, offset: const Offset(0, 12))];
}

abstract final class WDurations {
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 360);
  static const curve = Curves.easeOutCubic;
}

const kWaselFont = 'packages/wasel_core/Alexandria';
const kWaselFallback = [kWaselFont, 'packages/wasel_core/NotoSansArabic'];

/// نظام الخطوط (Alexandria). الأوزان: 400 للنص، 500 للعناوين الصغيرة، 600 للتأكيد، 700 للعناوين والأسعار.
abstract final class WText {
  static TextStyle get _base => TextStyle(
        fontFamily: WColors.palette.bodyFont,
        fontFamilyFallback: kWaselFallback,
        color: WColors.fg,
        height: 1.5,
        letterSpacing: 0,
      );

  /// Display — العناوين الكبيرة جداً (الترحيب، الأرقام الرئيسية)
  /// خط العناوين والأرقام حسب الهوية (بـ«وصل» يصير Baloo وبباقي الهويات نفس خط النص)
  static TextStyle get _disp => _base.copyWith(fontFamily: WColors.palette.displayFont);

  static TextStyle get display => _disp.copyWith(fontSize: 32, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.4);

  /// Heading — عناوين الصفحات والأقسام
  static TextStyle get h1 => _disp.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: -0.2);
  static TextStyle get h2 => _disp.copyWith(fontSize: 19, fontWeight: FontWeight.w600, height: 1.35);

  /// Title — أسماء المحلات والمنتجات
  static TextStyle get h3 => _base.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4);

  /// Body
  static TextStyle get body => _base.copyWith(fontSize: 14.5, fontWeight: FontWeight.w400);
  static TextStyle get bodyStrong => _base.copyWith(fontSize: 14.5, fontWeight: FontWeight.w500);
  static TextStyle get small => _base.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: WColors.inkMuted);

  /// Caption — تفاصيل ثانوية
  static TextStyle get caption => _base.copyWith(fontSize: 12, fontWeight: FontWeight.w400, color: WColors.inkMuted, height: 1.4);

  /// Label — الأزرار والحقول والوسوم
  static TextStyle get button => _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600, height: 1.2);
  static TextStyle get label => _base.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500, height: 1.2);

  /// Price — الأسعار والأرقام (أرقام متساوية العرض حتى ما تتراقص عند التحديث)
  static TextStyle get price => _disp.copyWith(fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()]);
  static TextStyle get number => _disp.copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()]);

  /// Overline — عناوين صغيرة فوق الأقسام
  static TextStyle get overline => _base.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: WColors.inkMuted, letterSpacing: 0.4);
}
