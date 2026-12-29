import 'package:material_ui/material_ui.dart';

enum Onglet {
  accueil('Accueil', Icons.dashboard_outlined),
  stock('Stock', Icons.inventory_2_outlined),
  ventes('Ventes', Icons.shopping_bag_outlined),
  plus('Plus', Icons.menu);

  const Onglet(this.libelle, this.icone);

  final String libelle;
  final IconData icone;
}

/// La barre du bas : les onglets, et « Vendre » au centre quand le stock est connu.
class Barre extends StatelessWidget {
  const Barre({
    required this.courant,
    required this.choisir,
    this.vendre,
    super.key,
  });

  final Onglet courant;
  final ValueChanged<Onglet> choisir;

  /// Null tant que le stock n'est pas connu : ni « Stock » ni « Vendre ».
  final VoidCallback? vendre;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;

    Widget entree(Onglet onglet) {
      final teinte = onglet == courant
          ? couleurs.primary
          : couleurs.onSurfaceVariant;
      return _Entree(
        libelle: onglet.libelle,
        teinte: teinte,
        choisie: onglet == courant,
        toucher: () => choisir(onglet),
        child: Icon(onglet.icone, color: teinte),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: couleurs.surface,
        border: Border(top: BorderSide(color: couleurs.outlineVariant)),
      ),
      // Transparent : le trait du haut reste sous le bouton « Vendre ».
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                entree(Onglet.accueil),
                if (vendre != null) ...[
                  entree(Onglet.stock),
                  _Entree(
                    libelle: 'Vendre',
                    teinte: couleurs.onSurfaceVariant,
                    toucher: vendre!,
                    releve: 8,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: couleurs.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.qr_code_scanner,
                        color: couleurs.onPrimary,
                      ),
                    ),
                  ),
                ],
                entree(Onglet.ventes),
                entree(Onglet.plus),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Entree extends StatelessWidget {
  const _Entree({
    required this.libelle,
    required this.teinte,
    required this.toucher,
    required this.child,
    this.choisie = false,
    this.releve = 0,
  });

  final String libelle;
  final Color teinte;
  final VoidCallback toucher;
  final Widget child;
  final bool choisie;

  /// De combien l'entrée dépasse au-dessus de la barre.
  final double releve;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      selected: choisie,
      child: InkResponse(
        onTap: toucher,
        child: Transform.translate(
          offset: Offset(0, -releve),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              child,
              const SizedBox(height: 4),
              Text(
                libelle,
                maxLines: 1,
                style: TextStyle(
                  color: teinte,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
