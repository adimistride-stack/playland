import 'package:material_ui/material_ui.dart';

import '../features/etat_serveur/page_etat_serveur.dart';
import 'theme.dart';

class Application extends StatelessWidget {
  const Application({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Playland',
    debugShowCheckedModeBanner: false,
    theme: themePlayland(Brightness.light),
    darkTheme: themePlayland(Brightness.dark),
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const PageEtatServeur(),
  );
}
