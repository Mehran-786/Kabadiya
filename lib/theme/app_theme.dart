import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';

// Kabadiya colours: green, white and black, with a dark mode.
// Most colours are getters: they give the light or the dark value depending on AppColors.dark.
// (The names stay the same as before, so every screen follows the mode.)
class AppColors {
  static bool dark = false; // set by ThemeController

  static Color get green900 => dark ? const Color(0xFFE8F0E3) : const Color(0xFF10231A); // main text
  static Color get green700 => dark ? const Color(0xFF9BD84A) : const Color(0xFF2F6B1F); // green accent
  static Color get green600 => dark ? const Color(0xFF8ACB45) : const Color(0xFF4E9A2A);
  static Color get green100 => dark ? const Color(0xFF1E3A22) : const Color(0xFFE6F6C4);
  static Color get green50 => dark ? const Color(0xFF16261A) : const Color(0xFFF4FBE3);
  static const Color lime = Color(0xFFC9F36B); // lime highlight (website), same in both modes
  static const Color limeDark = Color(0xFF7CC52B);
  static const Color onLime = Color(0xFF10231A); // text and icons ON lime or on always-white areas
  static const Color accent = Color(0xFFF2B544);
  static Color get accent600 => dark ? const Color(0xFFF2B544) : const Color(0xFFC27C0E);
  static Color get red => dark ? const Color(0xFFFF7A70) : const Color(0xFFC62E2E);
  static Color get red100 => dark ? const Color(0xFF3A1D1B) : const Color(0xFFFDE8E6);
  static Color get blue => dark ? const Color(0xFF6AB0F0) : const Color(0xFF1C6FB8);
  static Color get blue100 => dark ? const Color(0xFF15283A) : const Color(0xFFE2F0FB);
  static Color get yellow100 => dark ? const Color(0xFF3A2E12) : const Color(0xFFFFF3D6);
  static Color get yellow700 => dark ? const Color(0xFFF2C14E) : const Color(0xFF8A5A00);
  static Color get muted => dark ? const Color(0xFF9AA79F) : const Color(0xFF6B7470);
  static Color get border => dark ? const Color(0xFF27322B) : const Color(0xFFE3E8DC);
  static Color get background => dark ? const Color(0xFF070A08) : const Color(0xFFF5F7F1);
  static Color get surface => dark ? const Color(0xFF121815) : Colors.white; // cards, fields, sheets

  // dark surfaces (tutorial, nav bar, black cards); a little lighter in dark mode so they stand out
  static Color get ink => dark ? const Color(0xFF1B2620) : const Color(0xFF10231A);
  static Color get ink2 => dark ? const Color(0xFF27352D) : const Color(0xFF213329);
  static const Color ink3 = Color(0xFF33473C);

  // lime gradient of the website hero (light top, deeper green bottom)
  static const LinearGradient limeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD4F77C), Color(0xFF8ED33A)],
  );
}

// Light / dark switch. The choice is saved (PrefsService) and loaded in main().
class ThemeController {
  static final ValueNotifier<bool> isDark = ValueNotifier<bool>(false);

  static void set(bool value) {
    AppColors.dark = value;
    isDark.value = value;
    // every widget reads the colours when it builds, so build the whole app again
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
    });
  }
}

// Round dark back button (top left of every inner screen).
class _RoundBackIcon extends StatelessWidget {
  final IconData icon;
  const _RoundBackIcon(this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.dark ? const Color(0xFF26342C) : const Color(0xFF10231A),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }
}

ThemeData buildTheme() {
  final dark = AppColors.dark;
  final base = ThemeData(useMaterial3: true, brightness: dark ? Brightness.dark : Brightness.light);
  final text = base.textTheme.apply(bodyColor: AppColors.green900, displayColor: AppColors.green900);
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(40));
  // main button: black in light mode, lime in dark mode
  final mainBg = dark ? AppColors.lime : const Color(0xFF10231A);
  final mainFg = dark ? AppColors.onLime : Colors.white;
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF2F6B1F),
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: AppColors.green700,
      onPrimary: dark ? AppColors.onLime : Colors.white,
      secondary: AppColors.lime,
      surface: AppColors.surface,
      onSurface: AppColors.green900,
    ),
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.background,
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    iconTheme: IconThemeData(color: AppColors.green900),
    // the back arrow and the menu button are round and dark everywhere
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const _RoundBackIcon(Icons.arrow_back_ios_new_rounded),
      closeButtonIconBuilder: (_) => const _RoundBackIcon(Icons.close_rounded),
      drawerButtonIconBuilder: (_) => const _RoundBackIcon(Icons.menu_rounded),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.green900,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      centerTitle: false,
      leadingWidth: 64,
      toolbarHeight: 64,
      titleSpacing: 8,
      // status bar icons: dark on the light page, light on the dark page
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.green900, letterSpacing: -0.4),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      labelStyle: TextStyle(color: AppColors.muted),
      hintStyle: TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: dark ? AppColors.lime : const Color(0xFF10231A), width: 1.6),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: mainBg,
        foregroundColor: mainFg,
        disabledBackgroundColor: AppColors.border,
        elevation: 0,
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: pill,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.lime,
        foregroundColor: AppColors.onLime,
        minimumSize: const Size(64, 54),
        shape: pill,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.green900,
        backgroundColor: AppColors.surface,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: BorderSide(color: AppColors.border, width: 1.4),
        shape: pill,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.green700,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: AppColors.green900)),
    // flat design: no shadows anywhere
    shadowColor: Colors.transparent,
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      backgroundColor: mainBg,
      foregroundColor: mainFg,
      shape: const StadiumBorder(),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.lime,
      side: BorderSide(color: AppColors.border),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(fontWeight: FontWeight.w600, color: AppColors.green900),
      secondaryLabelStyle: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.onLime),
      checkmarkColor: AppColors.onLime,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: mainFg,
      unselectedLabelColor: AppColors.muted,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      indicator: BoxDecoration(color: mainBg, borderRadius: BorderRadius.circular(30)),
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.green900,
      textColor: AppColors.green900,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    dividerTheme: DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(
      elevation: 0,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.green900),
      contentTextStyle: TextStyle(fontSize: 15, color: AppColors.green900),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      elevation: 0,
      modalElevation: 0,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentTextStyle: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
    ),
    drawerTheme: DrawerThemeData(
      elevation: 0,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? mainBg : null),
      checkColor: WidgetStateProperty.all(mainFg),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.onLime : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.lime : null),
    ),
    popupMenuTheme: PopupMenuThemeData(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: AppColors.border)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.green700),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}
