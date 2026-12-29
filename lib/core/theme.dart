import 'package:material_ui/material_ui.dart';

// Couleurs relevées sur la maquette (docs/refonte.md).
const _clair = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF008460),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE3F7EF),
  onPrimaryContainer: Color(0xFF007E59),
  secondary: Color(0xFF657384),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE3F7EF),
  onSecondaryContainer: Color(0xFF007E59),
  tertiary: Color(0xFFBC590B),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFFEFDF),
  onTertiaryContainer: Color(0xFFBC590B),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFBE4E2),
  onErrorContainer: Color(0xFF6E130E),
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF162636),
  onSurfaceVariant: Color(0xFF657384),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainer: Color(0xFFF2F5F7),
  surfaceContainerHigh: Color(0xFFFFFFFF),
  surfaceContainerHighest: Color(0xFFF2F5F7),
  outline: Color(0xFFD9E2E7),
  outlineVariant: Color(0xFFE4E9ED),
);

const _sombre = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF5FD3A8),
  onPrimary: Color(0xFF00382A),
  primaryContainer: Color(0xFF12392D),
  onPrimaryContainer: Color(0xFFB5EFD8),
  secondary: Color(0xFFA5B4C1),
  onSecondary: Color(0xFF162636),
  secondaryContainer: Color(0xFF12392D),
  onSecondaryContainer: Color(0xFFB5EFD8),
  tertiary: Color(0xFFF5B27A),
  onTertiary: Color(0xFF4A2200),
  tertiaryContainer: Color(0xFF46290F),
  onTertiaryContainer: Color(0xFFF5B27A),
  error: Color(0xFFF2B0AB),
  onError: Color(0xFF6E130E),
  errorContainer: Color(0xFF7A221C),
  onErrorContainer: Color(0xFFFBE4E2),
  surface: Color(0xFF18222C),
  onSurface: Color(0xFFE6EDF2),
  onSurfaceVariant: Color(0xFFA5B4C1),
  surfaceContainerLow: Color(0xFF18222C),
  surfaceContainer: Color(0xFF202C37),
  surfaceContainerHigh: Color(0xFF202C37),
  surfaceContainerHighest: Color(0xFF26333F),
  outline: Color(0xFF445565),
  outlineVariant: Color(0xFF2B3946),
);

/// Le bleu de la maquette, que `ColorScheme` ne porte pas.
({Color fond, Color encre}) bleuPlayland(Brightness luminosite) =>
    luminosite == Brightness.light
    ? (fond: const Color(0xFFEAF3FF), encre: const Color(0xFF286BCE))
    : (fond: const Color(0xFF152C4A), encre: const Color(0xFFA8C8F5));

ThemeData themePlayland(Brightness luminosite) {
  final clair = luminosite == Brightness.light;
  final couleurs = clair ? _clair : _sombre;
  final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  final base = ThemeData(colorScheme: couleurs, fontFamily: 'Manrope');
  final textes = base.textTheme;
  OutlineInputBorder champ(Color trait, [double epaisseur = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: trait, width: epaisseur),
      );
  return base.copyWith(
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          const Icon(Icons.arrow_back_ios_new, size: 18),
    ),
    scaffoldBackgroundColor: clair
        ? const Color(0xFFF6F8FA)
        : const Color(0xFF0F171F),
    textTheme: textes.copyWith(
      headlineSmall: textes.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleMedium: textes.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: textes.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: textes.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: couleurs.surface,
      foregroundColor: couleurs.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 4,
      shape: Border(bottom: BorderSide(color: couleurs.outlineVariant)),
      titleTextStyle: textes.titleMedium?.copyWith(
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w700,
        color: couleurs.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: couleurs.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: couleurs.outlineVariant),
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: textes.bodyMedium?.copyWith(
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: textes.bodySmall?.copyWith(
        fontFamily: 'Manrope',
        color: couleurs.onSurfaceVariant,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: couleurs.surface,
      border: champ(couleurs.outline),
      enabledBorder: champ(couleurs.outline),
      focusedBorder: champ(couleurs.primary, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: forme,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: forme,
      ),
    ),
  );
}
