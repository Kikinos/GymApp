import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/theme/app_theme.dart';

/// Náhradní obrazovka, když chybí adresa nebo klíč Supabase.
///
/// Typicky nový vývojář bez souboru `.env` — místo pádu dostane návod.
class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      theme: AppTheme.dark(),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.settings_outlined, size: 40),
                SizedBox(height: 16),
                Text(
                  AppStrings.missingConfigTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 10),
                Text(AppStrings.missingConfigBody, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
