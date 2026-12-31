import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/avatar_studio.dart';
import 'screens/dashboard.dart';
import 'screens/history.dart';
import 'screens/settings.dart';
import 'screens/sign_to_speech.dart';
import 'screens/speech_to_sign.dart';
import 'state.dart';
import 'widgets/common.dart';
import 'auth/auth_service.dart';
import 'screens/auth_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.init();
  auth.onStart = app.startSession;
  auth.onEnd = app.endSession;
  await auth.init();
  runApp(const EchoApp());
}

class EchoApp extends StatelessWidget {
  const EchoApp({super.key});
  // Blue-only palette: navy surfaces, one cobalt primary, a cyan-blue secondary, an indigo tertiary.
  // Status colors (green/orange/red) stay in the screens because they carry meaning.
  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final base = ColorScheme.fromSeed(seedColor: const Color(0xFF1D5FD1), brightness: b);
    final cs = dark
        ? base.copyWith(
            primary: const Color(0xFF8DB6FF),
            onPrimary: const Color(0xFF002B6B),
            primaryContainer: const Color(0xFF14409A),
            onPrimaryContainer: const Color(0xFFD6E4FF),
            secondary: const Color(0xFF6CC3F0),
            onSecondary: const Color(0xFF00334A),
            secondaryContainer: const Color(0xFF0E4A6B),
            onSecondaryContainer: const Color(0xFFCDEBFB),
            tertiary: const Color(0xFFA5ADFF),
            tertiaryContainer: const Color(0xFF2E3A9E),
            surface: const Color(0xFF0A1220),
            onSurface: const Color(0xFFE6EEF9),
            onSurfaceVariant: const Color(0xFF9FB1CA),
            surfaceContainerLowest: const Color(0xFF070D18),
            surfaceContainerLow: const Color(0xFF0E182A),
            surfaceContainer: const Color(0xFF111D31),
            surfaceContainerHigh: const Color(0xFF182843),
            surfaceContainerHighest: const Color(0xFF1E3050),
            outline: const Color(0xFF7F93B0),
            outlineVariant: const Color(0xFF22344F),
          )
        : base.copyWith(
            primary: const Color(0xFF1D5FD1),
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFD6E4FF),
            onPrimaryContainer: const Color(0xFF001B45),
            secondary: const Color(0xFF0B7FB5),
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFD2EBFA),
            onSecondaryContainer: const Color(0xFF00283C),
            tertiary: const Color(0xFF4F5BD5),
            tertiaryContainer: const Color(0xFFE0E2FF),
            surface: const Color(0xFFF6F9FE),
            onSurface: const Color(0xFF0E1B2E),
            onSurfaceVariant: const Color(0xFF475A75),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFEEF3FB),
            surfaceContainer: const Color(0xFFE8EFFA),
            surfaceContainerHigh: const Color(0xFFE1E9F6),
            surfaceContainerHighest: const Color(0xFFDAE3F2),
            outline: const Color(0xFF6B7C97),
            outlineVariant: const Color(0xFFC3CEE0),
          );
    return ThemeData(useMaterial3: true, colorScheme: cs, scaffoldBackgroundColor: cs.surface);
  }
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => MaterialApp(
          title: 'Echo Vision Control',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: switch (app.settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const AuthGate(),
        ),
      );
}

/// Shows the sign-in page until a user is signed in; then the app with only that user's data.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: auth,
        builder: (context, _) => switch (auth.status) {
          AuthStatus.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
          AuthStatus.signedOut => const AuthScreen(),
          AuthStatus.signedIn => const Shell(),
        },
      );
}

const _tabs = [
  ('الرئيسية', Icons.dashboard_outlined, Icons.dashboard),
  ('إشارة ← صوت', Icons.sign_language_outlined, Icons.sign_language),
  ('صوت ← إشارة', Icons.mic_none, Icons.mic),
  ('الأفاتار', Icons.face_outlined, Icons.face),
  ('السجل', Icons.history, Icons.history),
  ('الإعدادات', Icons.settings_outlined, Icons.settings),
];

class Shell extends StatelessWidget {
  const Shell({super.key});

  Widget _screen(int i) => switch (i) {
        0 => DashboardScreen(),
        1 => SignToSpeechScreen(),
        2 => SpeechToSignScreen(),
        3 => AvatarStudioScreen(),
        4 => HistoryScreen(),
        _ => SettingsScreen(),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, navIndex]),
        builder: (context, _) {
          final i = navIndex.value;
          final wide = MediaQuery.of(context).size.width >= 900;
          final cs = Theme.of(context).colorScheme;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Echo Vision', style: TextStyle(fontWeight: FontWeight.w700)),
              actions: [
                Pill(app.running ? 'النظام يعمل' : 'النظام متوقف', app.running ? Colors.green : cs.outline),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => toast(context, app.toggleSystem()),
                  icon: const Icon(Icons.power_settings_new, size: 18),
                  label: Text(app.running ? 'إيقاف' : 'تشغيل'),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: Row(children: [
              if (wide)
                NavigationRail(
                  selectedIndex: i,
                  onDestinationSelected: (v) => navIndex.value = v,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final t in _tabs)
                      NavigationRailDestination(icon: Icon(t.$2), selectedIcon: Icon(t.$3), label: Text(t.$1)),
                  ],
                ),
              Expanded(child: KeyedSubtree(key: ValueKey(i), child: _screen(i))),
            ]),
            bottomNavigationBar: wide
                ? null
                : NavigationBar(
                    selectedIndex: i,
                    onDestinationSelected: (v) => navIndex.value = v,
                    height: 68,
                    labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 10.5)),
                    destinations: [
                      for (final t in _tabs)
                        NavigationDestination(icon: Icon(t.$2), selectedIcon: Icon(t.$3), label: t.$1),
                    ],
                  ),
          );
        },
      );
}
