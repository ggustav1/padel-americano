import 'package:material_ui/material_ui.dart';

import 'storage.dart';
import 'tournament_controller.dart';
import 'ui/setup_screen.dart';
import 'ui/tournament_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = TournamentController(
    await SharedPreferencesStore.create(),
  );
  await controller.load();
  runApp(PadelApp(controller: controller));
}

class PadelApp extends StatelessWidget {
  const PadelApp({super.key, required this.controller});

  final TournamentController controller;

  static const Color _courtBlue = Color(0xFF1565C0);
  static const Color _ballLime = Color(0xFFC6E548);

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _courtBlue,
      tertiary: _ballLime,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainer,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Padel Americano',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => controller.tournament == null
            ? SetupScreen(controller: controller)
            : TournamentScreen(controller: controller),
      ),
    );
  }
}
