import 'package:material_ui/material_ui.dart';

const _clair = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF1F1F1F),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE8E8E8),
  onPrimaryContainer: Color(0xFF1F1F1F),
  secondary: Color(0xFF525252),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE8E8E8),
  onSecondaryContainer: Color(0xFF1F1F1F),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFBE4E2),
  onErrorContainer: Color(0xFF6E130E),
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF1F1F1F),
  onSurfaceVariant: Color(0xFF595959),
  surfaceContainerLow: Color(0xFFF7F7F7),
  surfaceContainer: Color(0xFFF0F0F0),
  outline: Color(0xFF7A7A7A),
  outlineVariant: Color(0xFFDBDBDB),
);

const _sombre = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFEDEDED),
  onPrimary: Color(0xFF1F1F1F),
  primaryContainer: Color(0xFF363636),
  onPrimaryContainer: Color(0xFFE8E8E8),
  secondary: Color(0xFFC2C2C2),
  onSecondary: Color(0xFF1F1F1F),
  secondaryContainer: Color(0xFF363636),
  onSecondaryContainer: Color(0xFFE8E8E8),
  error: Color(0xFFF2B0AB),
  onError: Color(0xFF6E130E),
  errorContainer: Color(0xFF7A221C),
  onErrorContainer: Color(0xFFFBE4E2),
  surface: Color(0xFF141414),
  onSurface: Color(0xFFEDEDED),
  onSurfaceVariant: Color(0xFFBDBDBD),
  surfaceContainerLow: Color(0xFF1F1F1F),
  surfaceContainer: Color(0xFF262626),
  outline: Color(0xFF8F8F8F),
  outlineVariant: Color(0xFF3D3D3D),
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
