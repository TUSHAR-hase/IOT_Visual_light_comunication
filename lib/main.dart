/// VLC Receiver — Visual Light Communication Receiver App.
///
/// Detects LED blink patterns via the phone camera and decodes them into
/// ASCII text using On-Off Keying (OOK) modulation.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/detection_provider.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VlcReceiverApp());
}

/// Root application widget.
class VlcReceiverApp extends StatelessWidget {
  const VlcReceiverApp({super.key});

  static const Color _primaryGreen = Color(0xFF1B7A4B);
  static const Color _offWhiteBg = Color(0xFFF7FAF8);
  static const Color _offGreenSurface = Color(0xFFEAF4EE);
  static const Color _textPrimary = Color(0xFF112219);
  static const Color _textSecondary = Color(0xFF52685C);
  static const Color _borderColor = Color(0xFFDCE8E0);

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => DetectionProvider(),
      child: MaterialApp(
        title: 'VLC Receiver',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.light,
          useMaterial3: true,
          scaffoldBackgroundColor: _offWhiteBg,
          colorScheme: const ColorScheme.light(
            primary: _primaryGreen,
            onPrimary: Colors.white,
            primaryContainer: _offGreenSurface,
            onPrimaryContainer: _textPrimary,
            secondary: Color(0xFF2E8B57),
            onSecondary: Colors.white,
            surface: Colors.white,
            onSurface: _textPrimary,
            onSurfaceVariant: _textSecondary,
            outline: _borderColor,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: _textPrimary,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 1,
            titleTextStyle: TextStyle(
              color: _textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: _borderColor),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: _primaryGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          textTheme: const TextTheme(
            headlineMedium: TextStyle(
              color: _textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
            titleLarge: TextStyle(
              color: _textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
            bodyMedium: TextStyle(
              color: _textSecondary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
