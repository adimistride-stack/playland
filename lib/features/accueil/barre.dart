import 'package:material_ui/material_ui.dart';

enum Onglet {
  accueil('Accueil', Icons.dashboard_outlined, Icons.dashboard),
  stock('Stock', Icons.view_in_ar_outlined, Icons.view_in_ar),
  ventes('Ventes', Icons.shopping_bag_outlined, Icons.shopping_bag),
  plus('Plus', Icons.menu, Icons.menu);

  const Onglet(this.libelle, this.icone, this.pleine);

  final String libelle;
  final IconData icone;

  /// L'icône de l'onglet ouvert.
  final IconData pleine;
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
        // La pastille glisse en fondu sous l'onglet ouvert.
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          width: onglet == courant ? 56 : 40,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: onglet == courant
                ? couleurs.primaryContainer
                : couleurs.primaryContainer.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(16),
          ),
          child: onglet == Onglet.stock
              ? CustomPaint(
                  size: const Size.square(22),
                  painter: _Cubes(teinte),
                )
              : Icon(
                  onglet == courant ? onglet.pleine : onglet.icone,
                  color: teinte,
                ),
        ),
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
            height: 70,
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
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: couleurs.primary,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: couleurs.primary.withValues(alpha: .35),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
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

/// Les trois cubes de la maquette, que la police d'icônes n'a pas.
class _Cubes extends CustomPainter {
  const _Cubes(this.teinte);

  final Color teinte;

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..color = teinte
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;
    final cote = size.width / 4;
    for (final centre in [
      Offset(size.width / 2, size.height * .27),
      Offset(size.width / 4, size.height * .73),
      Offset(size.width * 3 / 4, size.height * .73),
    ]) {
      final haut = centre.translate(0, -cote);
      final bas = centre.translate(0, cote);
      final gauche = centre.translate(-cote, -cote / 2);
      final droite = centre.translate(cote, -cote / 2);
      canvas.drawPath(
        Path()
          ..addPolygon([
            haut,
            droite,
            centre.translate(cote, cote / 2),
            bas,
            centre.translate(-cote, cote / 2),
            gauche,
          ], true)
          ..moveTo(gauche.dx, gauche.dy)
          ..lineTo(centre.dx, centre.dy)
          ..lineTo(droite.dx, droite.dy)
          ..moveTo(centre.dx, centre.dy)
          ..lineTo(bas.dx, bas.dy),
        trait,
      );
    }
  }

  @override
  bool shouldRepaint(_Cubes ancien) => ancien.teinte != teinte;
}
