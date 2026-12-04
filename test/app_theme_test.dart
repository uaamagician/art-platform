import 'package:art_platform/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads and persists the selected appearance mode', () async {
    SharedPreferences.setMockInitialValues({'appearance_theme_mode': 'dark'});
    final controller = AppThemeController.instance;
    await controller.load();
    expect(controller.themeMode, ThemeMode.dark);

    SharedPreferences.setMockInitialValues({});
    await controller.load();
    var notifications = 0;
    void listener() => notifications++;
    controller.addListener(listener);

    await controller.setThemeMode(ThemeMode.dark);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appearance_theme_mode'), 'dark');
    expect(notifications, 1);
    controller.removeListener(listener);
  });

  test('light and dark themes provide contrasting app surfaces', () {
    final light = buildAppTheme(Brightness.light);
    final dark = buildAppTheme(Brightness.dark);

    expect(light.scaffoldBackgroundColor, Colors.white);
    expect(dark.scaffoldBackgroundColor, const Color(0xFF101010));
    expect(
      light.extension<AppPalette>()!.ink,
      isNot(dark.extension<AppPalette>()!.ink),
    );
    expect(light.colorScheme.secondary, const Color(0xFF47787B));
    expect(dark.colorScheme.secondary, const Color(0xFF65CACD));
    expect(light.colorScheme.primary, const Color(0xFF47787B));
    expect(dark.colorScheme.primary, const Color(0xFF65CACD));
    expect(dark.colorScheme.primaryContainer, const Color(0xFF18393A));
    expect(light.extension<AppPalette>()!.cancelColor, const Color(0xFF757575));
    expect(dark.extension<AppPalette>()!.cancelColor, const Color(0xFFBDBDBD));
    expect(light.extension<AppPalette>()!.auxiliary, const Color(0xFF47787B));
    expect(
      light.extension<AppPalette>()!.toggleSelected,
      const Color(0xFF95CACC),
    );
    expect(dark.extension<AppPalette>()!.auxiliary, const Color(0xFF65CACD));
    expect(
      dark.extension<AppPalette>()!.toggleSelected,
      const Color(0xFFF2F2F2),
    );
  });
}
