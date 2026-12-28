import 'package:material_ui/material_ui.dart';

const _clair = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF561990),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFEDE1F9),
  onPrimaryContainer: Color(0xFF35095F),
  secondary: Color(0xFFA3238F),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFFBE0F6),
  onSecondaryContainer: Color(0xFF5B0A4E),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFBE4E2),
  onErrorContainer: Color(0xFF6E130E),
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF1F1726),
  onSurfaceVariant: Color(0xFF5C5266),
  surfaceContainerLow: Color(0xFFF8F6FA),
  surfaceContainer: Color(0xFFF2EEF6),
  outline: Color(0xFF85798F),
  outlineVariant: Color(0xFFDDD6E3),
);

const _sombre = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFD3B0F5),
  onPrimary: Color(0xFF35095F),
  primaryContainer: Color(0xFF4A2370),
  onPrimaryContainer: Color(0xFFEDE1F9),
  secondary: Color(0xFFF3A5E6),
  onSecondary: Color(0xFF5B0A4E),
  secondaryContainer: Color(0xFF6B1A5E),
  onSecondaryContainer: Color(0xFFFBE0F6),
  error: Color(0xFFF2B0AB),
  onError: Color(0xFF6E130E),
  errorContainer: Color(0xFF7A221C),
  onErrorContainer: Color(0xFFFBE4E2),
  surface: Color(0xFF18121E),
  onSurface: Color(0xFFECE6F0),
  onSurfaceVariant: Color(0xFFC4B9CD),
  surfaceContainerLow: Color(0xFF1F1726),
  surfaceContainer: Color(0xFF271E30),
  outline: Color(0xFF93879D),
  outlineVariant: Color(0xFF43384D),
);

ThemeData themePlayland(Brightness luminosite) {
  final couleurs = luminosite == Brightness.light ? _clair : _sombre;
  final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  final base = ThemeData(colorScheme: couleurs, fontFamily: 'Manrope');
  final textes = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: couleurs.surface,
    textTheme: textes.copyWith(
      headlineSmall: textes.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleMedium: textes.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: textes.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: forme,
      ),
    ),
  );
}
