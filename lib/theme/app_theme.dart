import 'package:material_ui/material_ui.dart';

import 'package:shared_preferences/shared_preferences.dart';


class AppPalette extends ThemeExtension<AppPalette> {
  static const likeColor = Color(0xFFE53935);
  static const deleteColor = Color(0xFFFB7185);

  final Color cancelColor;
  final Color vermilion;
  final Color ink;
  final Color paper;
  final Color line;
  final Color muted;
  final Color tint;
  final Color onPrimary;
  final Color auxiliary;
  final Color onAuxiliary;
  final Color auxiliaryBg;
  final Color onAuxiliaryBg;
  final Color toggleSelected;
  final Color onToggleSelected;
  final Color faint;
  final Color panel;
  final Color card;
  final Color viewer;
  final Color fill;
  final Color fillLine;
  final Color cyanBg;
  final Color green;
  final Color greenBg;
  final Color danger;
  final Color dangerBg;
  final Color avatarBg;
  final Color avatarText;
  final List<Color> tileTints;

  const AppPalette({
    required this.cancelColor,
    required this.vermilion,
    required this.ink,
    required this.paper,
    required this.line,
    required this.muted,
    required this.tint,
    required this.onPrimary,
    required this.auxiliary,
    required this.onAuxiliary,
    required this.auxiliaryBg,
    required this.onAuxiliaryBg,
    required this.toggleSelected,
    required this.onToggleSelected,
    required this.faint,
    required this.panel,
    required this.card,
    required this.viewer,
    required this.fill,
    required this.fillLine,
    required this.cyanBg,
    required this.green,
    required this.greenBg,
    required this.danger,
    required this.dangerBg,
    required this.avatarBg,
    required this.avatarText,
    required this.tileTints,
  });

  static const light = AppPalette(
    cancelColor: Color(0xFF757575),
    vermilion: Color(0xFF47787B),
    ink: Color(0xFF243637),
    paper: Colors.white,
    line: Color(0xFFD7E8E8),
    muted: Color(0xFF657A7B),
    tint: Color(0xFFF0F7F7),
    onPrimary: Colors.white,
    auxiliary: Color(0xFF47787B),
    onAuxiliary: Colors.white,
    auxiliaryBg: Color(0xFFE5F1F1),
    onAuxiliaryBg: Color(0xFF294647),
    toggleSelected: Color(0xFF95CACC),
    onToggleSelected: Color(0xFF243637),
    faint: Color(0xFF829697),
    panel: Colors.white,
    card: Colors.white,
    viewer: Color(0xFF1F3031),
    fill: Color(0xFFF0F7F7),
    fillLine: Color(0xFFC8E1E2),
    cyanBg: Color(0xFFE1F0F0),
    green: Color(0xFF3F7477),
    greenBg: Color(0xFFE6F1EE),
    danger: Color(0xFFB3261E),
    dangerBg: Color(0xFFFCE8E6),
    avatarBg: Color(0xFFE8F2F2),
    avatarText: Color(0xFF47787B),
    tileTints: [
      Color(0xFFE7F2F2),
      Color(0xFFDDEDEE),
      Color(0xFFEDF6F6),
      Color(0xFFE2F0F0),
      Color(0xFFF2F8F8),
    ],
  );

  static const dark = AppPalette(
    cancelColor: Color(0xFFBDBDBD),
    vermilion: Color(0xFF65CACD),
    ink: Color(0xFFF4F1EF),
    paper: Color(0xFF101010),
    line: Color(0xFF343434),
    muted: Color(0xFFB9B2AD),
    tint: Color(0xFF242424),
    onPrimary: Color(0xFF102829),
    auxiliary: Color(0xFF65CACD),
    onAuxiliary: Color(0xFF102829),
    auxiliaryBg: Color(0xFF18393A),
    onAuxiliaryBg: Color(0xFFBDEBED),
    toggleSelected: Color(0xFFF2F2F2),
    onToggleSelected: Color(0xFF111111),
    faint: Color(0xFF9B9490),
    panel: Color(0xFF181818),
    card: Color(0xFF1E1E1E),
    viewer: Color(0xFF080808),
    fill: Color(0xFF242424),
    fillLine: Color(0xFF454545),
    cyanBg: Color(0xFF18393A),
    green: Color(0xFF83C995),
    greenBg: Color(0xFF1C3022),
    danger: Color(0xFFFFC857),
    dangerBg: Color(0xFF352F20),
    avatarBg: Color(0xFF243234),
    avatarText: Color(0xFF65CACD),
    tileTints: [
      Color(0xFF203536),
      Color(0xFF202C23),
      Color(0xFF202731),
      Color(0xFF302C20),
      Color(0xFF2C2331),
    ],
  );

  Color get primary => vermilion;
  Color get onLight => ink;
  Color get text => ink;
  Color get sub => muted;

  @override
  AppPalette copyWith({
    Color? cancelColor,
    Color? vermilion,
    Color? ink,
    Color? paper,
    Color? line,
    Color? muted,
    Color? tint,
    Color? onPrimary,
    Color? auxiliary,
    Color? onAuxiliary,
    Color? auxiliaryBg,
    Color? onAuxiliaryBg,
    Color? toggleSelected,
    Color? onToggleSelected,
    Color? faint,
    Color? panel,
    Color? card,
    Color? viewer,
    Color? fill,
    Color? fillLine,
    Color? cyanBg,
    Color? green,
    Color? greenBg,
    Color? danger,
    Color? dangerBg,
    Color? avatarBg,
    Color? avatarText,
    List<Color>? tileTints,
  }) => AppPalette(
    cancelColor: cancelColor ?? this.cancelColor,
    vermilion: vermilion ?? this.vermilion,
    ink: ink ?? this.ink,
    paper: paper ?? this.paper,
    line: line ?? this.line,
    muted: muted ?? this.muted,
    tint: tint ?? this.tint,
    onPrimary: onPrimary ?? this.onPrimary,
    auxiliary: auxiliary ?? this.auxiliary,
    onAuxiliary: onAuxiliary ?? this.onAuxiliary,
    auxiliaryBg: auxiliaryBg ?? this.auxiliaryBg,
    onAuxiliaryBg: onAuxiliaryBg ?? this.onAuxiliaryBg,
    toggleSelected: toggleSelected ?? this.toggleSelected,
    onToggleSelected: onToggleSelected ?? this.onToggleSelected,
    faint: faint ?? this.faint,
    panel: panel ?? this.panel,
    card: card ?? this.card,
    viewer: viewer ?? this.viewer,
    fill: fill ?? this.fill,
    fillLine: fillLine ?? this.fillLine,
    cyanBg: cyanBg ?? this.cyanBg,
    green: green ?? this.green,
    greenBg: greenBg ?? this.greenBg,
    danger: danger ?? this.danger,
    dangerBg: dangerBg ?? this.dangerBg,
    avatarBg: avatarBg ?? this.avatarBg,
    avatarText: avatarText ?? this.avatarText,
    tileTints: tileTints ?? this.tileTints,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      cancelColor: mix(cancelColor, other.cancelColor),
      vermilion: mix(vermilion, other.vermilion),
      ink: mix(ink, other.ink),
      paper: mix(paper, other.paper),
      line: mix(line, other.line),
      muted: mix(muted, other.muted),
      tint: mix(tint, other.tint),
      onPrimary: mix(onPrimary, other.onPrimary),
      auxiliary: mix(auxiliary, other.auxiliary),
      onAuxiliary: mix(onAuxiliary, other.onAuxiliary),
      auxiliaryBg: mix(auxiliaryBg, other.auxiliaryBg),
      onAuxiliaryBg: mix(onAuxiliaryBg, other.onAuxiliaryBg),
      toggleSelected: mix(toggleSelected, other.toggleSelected),
      onToggleSelected: mix(onToggleSelected, other.onToggleSelected),
      faint: mix(faint, other.faint),
      panel: mix(panel, other.panel),
      card: mix(card, other.card),
      viewer: mix(viewer, other.viewer),
      fill: mix(fill, other.fill),
      fillLine: mix(fillLine, other.fillLine),
      cyanBg: mix(cyanBg, other.cyanBg),
      green: mix(green, other.green),
      greenBg: mix(greenBg, other.greenBg),
      danger: mix(danger, other.danger),
      dangerBg: mix(dangerBg, other.dangerBg),
      avatarBg: mix(avatarBg, other.avatarBg),
      avatarText: mix(avatarText, other.avatarText),
      tileTints: List.generate(
        tileTints.length,
        (index) => mix(tileTints[index], other.tileTints[index]),
      ),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get appColors => Theme.of(this).extension<AppPalette>()!;
}

class AppThemeController extends ChangeNotifier {
  AppThemeController._();

  static final instance = AppThemeController._();
  static const _preferenceKey = 'appearance_theme_mode';

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final savedMode = preferences.getString(_preferenceKey);
    _themeMode = switch (savedMode) {
      null || 'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => throw FormatException('Unknown saved appearance mode: $savedMode'),
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode != ThemeMode.light && mode != ThemeMode.dark) {
      throw ArgumentError.value(
        mode,
        'mode',
        'Only light and dark modes are supported.',
      );
    }

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _preferenceKey,
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
    if (!saved) throw StateError('Failed to save appearance preference.');

    if (_themeMode != mode) {
      _themeMode = mode;
      notifyListeners();
    }
  }
}

class FieldBorder extends OutlineInputBorder {
  const FieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    super.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );
}

ButtonStyle dangerButtonStyle(BuildContext context) => OutlinedButton.styleFrom(
  foregroundColor: context.appColors.danger,
  backgroundColor: context.appColors.dangerBg,
  side: BorderSide(color: context.appColors.danger),
);

ButtonStyle cancelButtonStyle(BuildContext context) =>
    TextButton.styleFrom(foregroundColor: context.appColors.cancelColor);

BoxDecoration cardDecoration(
  BuildContext context, {
  double radius = 18,
  Color? color,
}) {
  final colors = context.appColors;
  return BoxDecoration(
    color: color ?? colors.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: colors.line),
  );
}

InputDecoration pillInputDecoration(BuildContext context, String hint) {
  final colors = context.appColors;
  final border = FieldBorder(
    borderRadius: const BorderRadius.all(Radius.circular(24)),
    borderSide: BorderSide(color: colors.line),
  );
  return InputDecoration(
    hintText: hint,
    isDense: true,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: colors.primary),
    ),
  );
}

ThemeData buildAppTheme(Brightness brightness) {
  final colors = brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: colors.primary,
        brightness: brightness,
      ).copyWith(
        primary: colors.primary,
        onPrimary: colors.onPrimary,
        secondary: colors.auxiliary,
        onSecondary: colors.onAuxiliary,
        secondaryContainer: colors.auxiliaryBg,
        onSecondaryContainer: colors.onAuxiliaryBg,
        surface: colors.paper,
        onSurface: colors.ink,
        primaryContainer: colors.auxiliaryBg,
        onPrimaryContainer: colors.onAuxiliaryBg,
      );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: colors.line),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [colors],
    scaffoldBackgroundColor: colors.paper,
    dividerColor: colors.line,
    textTheme: Typography.material2021().black.apply(
      bodyColor: colors.ink,
      displayColor: colors.ink,
    ),
    appBarTheme: AppBarTheme(
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: colors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: colors.ink,
      titleTextStyle: TextStyle(
        color: colors.ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.card,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      hintStyle: TextStyle(color: colors.muted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.tint,
      selectedColor: brightness == Brightness.dark
          ? colors.toggleSelected
          : scheme.primaryContainer,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      // 深色模式下「選中」的底色是近白色，文字也要換成深色，不然標籤（FilterChip）會整個變白。
      labelStyle: TextStyle(
        color: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) &&
                  brightness == Brightness.dark
              ? colors.onToggleSelected
              : colors.ink,
        ),
      ),
      secondaryLabelStyle: TextStyle(
        color: brightness == Brightness.dark
            ? colors.onToggleSelected
            : colors.ink,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        // 淺色模式用實心主色，不然淡底色看起來像沒選到。
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (!states.contains(WidgetState.selected)) return null;
          return brightness == Brightness.dark
              ? colors.toggleSelected
              : colors.primary;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brightness == Brightness.dark
                ? colors.onToggleSelected
                : colors.onPrimary;
          }
          return brightness == Brightness.dark ? colors.muted : null;
        }),
        side: brightness == Brightness.dark
            ? WidgetStateProperty.all(BorderSide.none)
            : null,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        side: BorderSide(color: colors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.ink,
      contentTextStyle: TextStyle(color: colors.paper),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.panel,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
  );
}
