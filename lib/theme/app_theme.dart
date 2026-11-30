import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Color tokens from the team's design guideline (design_guideline.png). Screens use these,
/// so a color change happens here and nowhere else.
class AppColors {
  // Surfaces
  static const bg = Color(0xFF121214); // L0 app background
  static const panel = Color(0xFF18181B); // L1 bottom nav, composer, dialogs, sheets
  static const card = Color(0xFF1E1E22); // L2 cards, inputs, unselected chips
  static const line = Color(0xFF2C2C32); // 1px borders
  static const viewer = Color(0xFF0A0A0B); // full screen image backdrop
  static const fill = Color(0xFF27272A); // secondary buttons, other people's chat bubble
  static const fillLine = Color(0xFF3F3F46);

  // Accents and text
  static const primary = Color(0xFF2EC4C6); // teal: main actions
  static const onPrimary = Color(0xFF121214);
  static const text = Color(0xFFF4F4F5); // main text, selected segment pill
  static const onLight = Color(0xFF121214); // text on the selected segment pill
  static const sub = Color(0xFFA1A1AA); // secondary text
  static const faint = Color(0xFF71717A); // hints, timestamps

  // Status
  static const cyanBg = Color(0xFF163234);
  static const green = Color(0xFF34D399);
  static const greenBg = Color(0xFF142E24);
  static const danger = Color(0xFFFB7185);
  static const dangerBg = Color(0xFF2C1A1E);

  // Avatar fallback
  static const avatarBg = Color(0xFF1D2C2E);
  static const avatarText = Color(0xFF5EEAD4);

  /// Dark tints behind the big character on category and group tiles.
  static const tileTints = [
    Color(0xFF2A1D1F),
    Color(0xFF19271F),
    Color(0xFF1C2330),
    Color(0xFF272318),
    Color(0xFF231E2D),
  ];
}

/// Rounded, filled field border that keeps the floating label inside the box.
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
    // The label sits inside the box, so the outline never needs a gap.
    super.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) =>
      FieldBorder(
        borderSide: borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
      );
}

/// Outlined red button for destructive actions that sit on the page (刪除委託、退出群組).
final dangerButtonStyle = OutlinedButton.styleFrom(
  foregroundColor: AppColors.danger,
  backgroundColor: AppColors.dangerBg,
  side: const BorderSide(color: AppColors.danger),
);

/// Standard card look.
BoxDecoration cardDecoration({double radius = 18, Color color = AppColors.card}) =>
    BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.line),
    );

/// Pill shaped input used by the search bar and the message / comment composers.
InputDecoration pillInputDecoration(String hint) {
  const border = FieldBorder(
    borderRadius: BorderRadius.all(Radius.circular(24)),
    borderSide: BorderSide(color: AppColors.fillLine),
  );
  return InputDecoration(
    hintText: hint,
    isDense: true,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.primary)),
  );
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.cyanBg,
    onPrimaryContainer: AppColors.primary,
    secondary: AppColors.primary,
    onSecondary: AppColors.onPrimary,
    secondaryContainer: AppColors.fill,
    onSecondaryContainer: AppColors.text,
    surface: AppColors.bg,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.sub,
    surfaceContainerLowest: AppColors.viewer,
    surfaceContainerLow: AppColors.panel,
    surfaceContainer: AppColors.panel,
    surfaceContainerHigh: AppColors.panel,
    surfaceContainerHighest: AppColors.fill,
    outline: AppColors.fillLine,
    outlineVariant: AppColors.line,
    error: AppColors.danger,
    onError: AppColors.onPrimary,
  );

  const fieldRadius = BorderRadius.all(Radius.circular(16));
  const fieldBorder = FieldBorder(
    borderRadius: fieldRadius,
    borderSide: BorderSide(color: AppColors.line),
  );
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const buttonText = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    dividerColor: AppColors.line,
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => const Icon(Icons.arrow_back_ios_new, size: 20),
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: TextStyle(
        color: AppColors.text,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
      ),
      hintStyle: const TextStyle(color: AppColors.faint),
      labelStyle: const TextStyle(color: AppColors.faint),
      floatingLabelStyle: const TextStyle(color: AppColors.sub),
      counterStyle: const TextStyle(color: AppColors.faint, fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? AppColors.cyanBg : AppColors.card,
      ),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.line,
        ),
      ),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.primary : AppColors.sub,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape, textStyle: buttonText),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        elevation: 0,
        minimumSize: const Size(90, 42),
        padding: const EdgeInsets.symmetric(horizontal: 30),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        backgroundColor: AppColors.fill,
        side: const BorderSide(color: AppColors.fillLine),
        minimumSize: const Size(0, 42),
        shape: buttonShape,
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: buttonText),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? AppColors.bg : AppColors.sub,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? AppColors.primary : AppColors.fill,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : AppColors.fillLine,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      textColor: AppColors.text,
      subtitleTextStyle: TextStyle(color: AppColors.faint, fontSize: 13),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.fill,
      refreshBackgroundColor: AppColors.card,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: const TextStyle(color: AppColors.onLight, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.panel,
      modalBackgroundColor: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: Color(0xFF52525B),
      dragHandleSize: Size(60, 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: AppColors.fillLine),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.text,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(color: AppColors.sub, fontSize: 14, height: 1.5),
    ),
  );
}
