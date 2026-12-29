import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/connexion/aiguillage.dart';
import 'apparence.dart';
import 'theme.dart';

class Application extends ConsumerWidget {
  const Application({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'Playland',
    debugShowCheckedModeBanner: false,
    theme: themePlayland(Brightness.light),
    darkTheme: themePlayland(Brightness.dark),
    themeMode: ref.watch(themeSombreProvider)
        ? ThemeMode.dark
        : ThemeMode.light,
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    // Sans le voile gris qu'Android pose derrière ses boutons du bas.
    builder: (context, page) {
      final theme = Theme.of(context);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          systemNavigationBarColor: theme.colorScheme.surface,
          systemNavigationBarDividerColor: theme.colorScheme.surface,
          systemNavigationBarContrastEnforced: false,
          systemNavigationBarIconBrightness:
              theme.brightness == Brightness.light
              ? Brightness.dark
              : Brightness.light,
        ),
        child: page!,
      );
    },
    home: const Aiguillage(),
  );
}
