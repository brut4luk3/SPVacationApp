import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sp_vacation_app/app/theme_mode_controller.dart';
import 'package:sp_vacation_app/core/theme/app_theme.dart';
import 'package:sp_vacation_app/features/trip/presentation/pages/trip_home_page.dart';

class SpVacationApp extends ConsumerWidget {
  const SpVacationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'SP Trip Planner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const TripHomePage(),
    );
  }
}
