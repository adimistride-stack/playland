import 'package:material_ui/material_ui.dart';

import '../features/etat_serveur/page_etat_serveur.dart';
import 'espace.dart';
import 'theme.dart';

class Application extends StatelessWidget {
  const Application({required this.espace, super.key});

  final Espace espace;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Playland',
    debugShowCheckedModeBanner: false,
    theme: themePlayland(Brightness.light),
    darkTheme: themePlayland(Brightness.dark),
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: PageEtatServeur(espace: espace),
  );
}
