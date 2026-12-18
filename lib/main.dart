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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.init();
  runApp(const EchoApp());
}

class EchoApp extends StatelessWidget {
  const EchoApp({super.key});
  ThemeData _theme(Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2C68CC), brightness: b),
      );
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
          home: const Shell(),
        ),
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
