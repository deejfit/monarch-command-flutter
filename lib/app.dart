import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/command_screen.dart';
import 'screens/jobs_screen.dart';
import 'screens/missions_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_state.dart';

class MonarchCommandApp extends StatelessWidget {
  const MonarchCommandApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        title: 'Monarch Command',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4A148C), // dark purple
            brightness: Brightness.light,
          ),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4A148C),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        initialRoute: '/',
        routes: {
          '/': (_) => const CommandScreen(),
          '/jobs': (_) => const JobsScreen(),
          '/missions': (_) => const MissionsScreen(),
          '/settings': (_) => const SettingsScreen(),
        },
      ),
    );
  }
}
