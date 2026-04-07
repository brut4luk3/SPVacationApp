import 'package:flutter/material.dart';
import 'package:sp_vacation_app/core/theme/app_theme.dart';
import 'package:sp_vacation_app/features/trip/presentation/pages/trip_home_page.dart';

class SpVacationApp extends StatelessWidget {
  const SpVacationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SP Trip Planner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const TripHomePage(),
    );
  }
}
