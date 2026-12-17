import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// الثيم الموحد (نهاري/ليلي حسب [WColors.isDark]). الفعل الرئيسي ليموني، والتفاعل الثانوي أزرق.
ThemeData buildWaselTheme() {
  final dark = WColors.isDark;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: WColors.fg,
    onPrimary: WColors.paper,
    primaryContainer: WColors.lime,
    onPrimaryContainer: WColors.ink,
    secondary: WColors.blue,
    onSecondary: WColors.white,
    secondaryContainer: WColors.blueSoft,
    onSecondaryContainer: WColors.fg,
    tertiary: WColors.lime,
    onTertiary: WColors.ink,
    error: WColors.danger,
    onError: WColors.white,
    surface: WColors.surface,
    onSurface: WColors.fg,
    onSurfaceVariant: WColors.inkMuted,
    outline: WColors.line,
    outlineVariant: WColors.line,
    surfaceContainerLowest: WColors.surface,
    surfaceContainerLow: WColors.surface,
    surfaceContainer: WColors.paper,
    surfaceContainerHigh: WColors.surfaceAlt,
    surfaceContainerHighest: WColors.surfaceAlt,
    surfaceTint: Colors.transparent,
    shadow: const Color(0x3317191B),
  );

  final textTheme = TextTheme(
    displaySmall: WText.display,
    headlineMedium: WText.h1,
    headlineSmall: WText.h2,
    titleLarge: WText.h2,
    titleMedium: WText.h3,
    titleSmall: WText.bodyStrong,
    bodyLarge: WText.body,
    bodyMedium: WText.body,
    bodySmall: WText.small,
    labelLarge: WText.button,
    labelMedium: WText.label,
    labelSmall: WText.caption,
  );

  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: WRadius.all(WRadius.md), borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: WColors.palette.bodyFont,
    fontFamilyFallback: kWaselFallback,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    scaffoldBackgroundColor: WColors.paper,
    splashFactory: InkRipple.splashFactory,
    highlightColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: WColors.paper,
      foregroundColor: WColors.fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: WText.h2,
      systemOverlayStyle: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: WColors.lime,
        foregroundColor: WColors.ink,
        disabledBackgroundColor: WColors.surfaceAlt,
        disabledForegroundColor: WColors.inkFaint,
        textStyle: WText.button,
        shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.md)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        minimumSize: const Size(64, 52),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: WColors.fg,
        side: BorderSide(color: WColors.fg, width: 1.5),
        textStyle: WText.button,
        shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.md)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        minimumSize: const Size(64, 52),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: WColors.link, textStyle: WText.button, shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.sm))),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: WColors.lime,
      foregroundColor: WColors.ink,
      elevation: 2,
      highlightElevation: 4,
      extendedTextStyle: WText.button,
      shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.lg)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: WColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: WText.body.copyWith(color: WColors.inkFaint),
      labelStyle: WText.body.copyWith(color: WColors.inkMuted),
      floatingLabelStyle: WText.label.copyWith(color: WColors.link),
      prefixIconColor: WColors.inkMuted,
      suffixIconColor: WColors.inkMuted,
      border: border(WColors.line),
      enabledBorder: border(WColors.line),
      focusedBorder: border(WColors.fg, 1.6),
      errorBorder: border(WColors.danger),
      focusedErrorBorder: border(WColors.danger, 1.6),
      errorStyle: WText.caption.copyWith(color: WColors.danger),
    ),
    cardTheme: CardThemeData(
      color: WColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.lg), side: BorderSide(color: WColors.line)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: WColors.surface,
      selectedColor: WColors.fg,
      // المختار خلفيته داكنة، فنصّه فاتح (بدونها يختفي نص FilterChip المختار)
      labelStyle: WText.label.copyWith(
        color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.paper : WColors.fg),
      ),
      secondaryLabelStyle: WText.label.copyWith(color: WColors.paper),
      side: BorderSide(color: WColors.line),
      shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.pill)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      showCheckmark: false,
      checkmarkColor: WColors.lime,
      iconTheme: IconThemeData(size: 16, color: WColors.inkMuted),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.fg : WColors.surface),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.paper : WColors.fg),
        side: WidgetStatePropertyAll(BorderSide(color: WColors.line)),
        textStyle: WidgetStatePropertyAll(WText.label),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.md))),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
      ),
    ),
    dividerTheme: DividerThemeData(color: WColors.line, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: WColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: WColors.line,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(WRadius.xl))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: WColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.lg)),
      titleTextStyle: WText.h2,
      contentTextStyle: WText.body,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? WColors.surfaceAlt : WColors.ink,
      contentTextStyle: WText.body.copyWith(color: WColors.white),
      shape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.md)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: WColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: WColors.lime,
      indicatorShape: RoundedRectangleBorder(borderRadius: WRadius.all(WRadius.md)),
      height: 70,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => WText.label.copyWith(
          fontSize: 12,
          color: s.contains(WidgetState.selected) ? WColors.fg : WColors.inkMuted,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? WColors.ink : WColors.inkMuted, size: 24)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: WColors.night,
      indicatorColor: WColors.lime,
      selectedIconTheme: IconThemeData(color: WColors.ink),
      unselectedIconTheme: const IconThemeData(color: Color(0xFF9A9EA3)),
      selectedLabelTextStyle: WText.label.copyWith(color: WColors.white),
      unselectedLabelTextStyle: WText.label.copyWith(color: const Color(0xFF9A9EA3)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.ink : WColors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.lime : WColors.surfaceAlt),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.limeDeep : WColors.line),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.link : WColors.inkFaint)),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? WColors.lime : Colors.transparent),
      checkColor: WidgetStatePropertyAll(WColors.ink),
      side: BorderSide(color: WColors.inkMuted, width: 1.6),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: WColors.link, linearTrackColor: WColors.line, circularTrackColor: Colors.transparent),
    listTileTheme: ListTileThemeData(
      iconColor: WColors.inkMuted,
      titleTextStyle: WText.bodyStrong,
      subtitleTextStyle: WText.small,
      contentPadding: const EdgeInsets.symmetric(horizontal: WSpace.lg, vertical: WSpace.xs),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: WColors.fg,
      unselectedLabelColor: WColors.inkMuted,
      labelStyle: WText.bodyStrong.copyWith(fontWeight: FontWeight.w600),
      unselectedLabelStyle: WText.body,
      indicator: UnderlineTabIndicator(borderSide: BorderSide(color: WColors.fg, width: 3), borderRadius: BorderRadius.vertical(top: Radius.circular(3))),
      dividerColor: WColors.line,
      indicatorSize: TabBarIndicatorSize.label,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: dark ? WColors.surfaceAlt : WColors.ink, borderRadius: WRadius.all(WRadius.sm)),
      textStyle: WText.caption.copyWith(color: WColors.white),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
