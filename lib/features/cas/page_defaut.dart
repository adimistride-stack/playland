import 'package:material_ui/material_ui.dart';

import 'page_retour.dart';

/// F33 : l'onglet « Article défectueux » de la planche 09.
class PageDefaut extends StatelessWidget {
  const PageDefaut({super.key});

  @override
  Widget build(BuildContext context) => const PageRetour(defectueux: true);
}
