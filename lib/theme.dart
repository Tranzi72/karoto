import 'package:flutter/material.dart';

/// Палитра и тема Karoto.
///
/// По умолчанию: белый фон, тёмно-синие («глубокое море») заголовки и кнопки,
/// чёрный текст, белый текст на заголовках и кнопках.
class KarotoTheme {
  static const deepSeaBlue = Color(0xFF1B4F72);
  static const white = Colors.white;
  static const black = Color(0xFF111111);

  /// Акцентный цвет можно менять в настройках.
  static const accentKey = 'accent_color';
  static const backgroundKey = 'background_style';

  static const backgroundStyles = <String, String>{
    'white': 'Белый',
    'dark': 'Тёмный',
    'sepia': 'Тёплый',
  };

  static ThemeData build({Color accent = deepSeaBlue, String background = 'white'}) {
    final isDark = background == 'dark';
    final bg = switch (background) {
      'dark' => const Color(0xFF121212),
      'sepia' => const Color(0xFFF6EFE3),
      _ => Colors.white,
    };
    final fg = isDark ? const Color(0xFFEDEDED) : black;
    final surface = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: accent,
      onPrimary: Colors.white,
      surface: surface,
      onSurface: fg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'OpenSans',
      appBarTheme: AppBarTheme(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontFamily: 'OpenSans',
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(
            fontFamily: 'OpenSans',
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: Colors.white,
      ),
      listTileTheme: ListTileThemeData(
        textColor: fg,
        iconColor: fg,
      ),
      dividerTheme: DividerThemeData(
        color: fg.withValues(alpha: 0.12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF262626) : const Color(0xFFF4F6F8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      textTheme: ThemeData(
        brightness: isDark ? Brightness.dark : Brightness.light,
      ).textTheme.apply(
            fontFamily: 'OpenSans',
            bodyColor: fg,
            displayColor: fg,
          ),
    );
  }
}
