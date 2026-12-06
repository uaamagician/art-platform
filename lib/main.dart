import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/main_screen.dart';
import 'widgets/intro_gate.dart';
import 'services/content_filter_service.dart';
import 'services/id_set_store.dart';
import 'services/session_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await AppThemeController.instance.load();
  ContentFilterService.instance.init();
  UserStores.init();
  SessionService.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = AppThemeController.instance;
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) => MaterialApp(
        title: '藝術投稿平台',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        themeMode: themeController.themeMode,
        home: const IntroGate(child: MainScreen()),
      ),
    );
  }
}
