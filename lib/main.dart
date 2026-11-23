import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/app_navigation.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko_KR');
  try {
    await NotificationService.instance.initialize();
  } catch (_) {
    // Local notifications are unavailable in the web preview.
  }
  await AuthService.instance.restoreSession();
  runApp(const CleanPlateApp());
}

class CleanPlateApp extends StatelessWidget {
  const CleanPlateApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF285B43);
    return MaterialApp(
      title: '오늘도 완식',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final app = child ?? const SizedBox.shrink();
        if (!kIsWeb) return app;

        return LayoutBuilder(
          builder: (context, constraints) {
            const mobileWidth = 430.0;
            final width = constraints.maxWidth < mobileWidth
                ? constraints.maxWidth
                : mobileWidth;
            final isDesktopPreview = constraints.maxWidth > mobileWidth;
            final height = constraints.maxHeight;

            return ColoredBox(
              color: isDesktopPreview
                  ? const Color(0xFFE8EAE4)
                  : const Color(0xFFF8F7F2),
              child: Center(
                child: Container(
                  width: width,
                  height: height,
                  decoration: isDesktopPreview
                      ? BoxDecoration(
                          color: const Color(0xFFF8F7F2),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x22000000),
                              blurRadius: 32,
                              offset: Offset(0, 12),
                            ),
                          ],
                        )
                      : null,
                  clipBehavior:
                      isDesktopPreview ? Clip.antiAlias : Clip.none,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: Size(width, height),
                    ),
                    child: app,
                  ),
                ),
              ),
            );
          },
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F7F2),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF8F7F2),
          surfaceTintColor: Colors.transparent,
        ),
        dividerColor: const Color(0xFFE6E7DE),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFFEFA),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFF285B43),
        ),
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
      home: const AuthGate(),
    );
  }
}
