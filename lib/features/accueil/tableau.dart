import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../../core/theme.dart';
import '../cas/page_inventaire.dart';
import '../cas/page_retour.dart';
import '../connexion/compte.dart';
import '../reception/envoi.dart';
import '../reception/page_envoi.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/fiche_article.dart';
import '../vente/page_vente.dart';
import '../vente/stock.dart';
import '../vente/vente.dart';
import '../versement/page_versements.dart';
import 'barre.dart';

/// Les ventes non annulées faites le jour de `maintenant`.
List<Vente> ventesDuJour(List<Vente> ventes, DateTime maintenant) => [
  for (final vente in ventes)
    if (!vente.annulee &&
        DateUtils.isSameDay(vente.faiteLe.toLocal(), maintenant))
      vente,
];

/// La première lettre des deux premiers mots du nom.
String initiales(String nom) => nom
    .split(RegExp(r'\s+'))
    .where((mot) => mot.isNotEmpty)
    .take(2)
    .map((mot) => mot[0].toUpperCase())
    .join();

void _pousser(BuildContext context, Widget page) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

/// L'onglet « Accueil ».
class Tableau extends ConsumerStatefulWidget {
  const Tableau({
    required this.compte,
    required this.actualiser,
    required this.ouvrirOnglet,
    super.key,
  });

  final Compte compte;
  final Future<void> Function() actualiser;
  final ValueChanged<Onglet> ouvrirOnglet;

  @override
  ConsumerState<Tableau> createState() => _TableauState();
}

class _TableauState extends ConsumerState<Tableau> {
  final _envois = GlobalKey();

  void _receptionner(List<Envoi> envois) {
    if (envois case [final seul]) {
      _pousser(context, PageEnvoi(id: seul.id));
    } else {
      Scrollable.ensureVisible(
        _envois.currentContext!,
        duration: const Duration(milliseconds: 200),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final nom = widget.compte.nom;
    final bleu = bleuPlayland(theme.brightness);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const _Marque(),
        actions: [
          if (etat != null) _Reseau(horsLigne: etat.horsLigne),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: 16,
            backgroundColor: couleurs.tertiaryContainer,
            foregroundColor: couleurs.onTertiaryContainer,
            child: Text(
              initiales(nom),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          const Bandeau(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.actualiser,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.compte.pointDeVente case final boutique?)
                          Row(
                            children: [
                              Icon(
                                Icons.storefront_outlined,
                                size: 16,
                                color: couleurs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  boutique,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: couleurs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        Text(
                          'Bonjour, ${nom.split(' ').first}',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ],
                    ),
                    if (stock != null)
                      _Jour(
                        stock: stock,
                        ventes: ventesDuJour(etat!.ventes, DateTime.now()),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Raccourci(
                          libelle: 'Réception',
                          icone: Icons.local_shipping_outlined,
                          fond: bleu.fond,
                          encre: bleu.encre,
                          toucher: () =>
                              _receptionner(etat?.envois ?? const <Envoi>[]),
                        ),
                        if (stock != null) ...[
                          _Raccourci(
                            libelle: 'Inventaire',
                            icone: Icons.assignment_outlined,
                            fond: couleurs.primaryContainer,
                            encre: couleurs.onPrimaryContainer,
                            toucher: () =>
                                _pousser(context, const PageInventaire()),
                          ),
                          if (etat?.argent != null)
                            _Raccourci(
                              libelle: 'Versement',
                              icone: Icons.account_balance_wallet_outlined,
                              fond: couleurs.tertiaryContainer,
                              encre: couleurs.onTertiaryContainer,
                              toucher: () =>
                                  _pousser(context, const PageVersements()),
                            ),
                          _Raccourci(
                            libelle: 'Retour',
                            icone: Icons.undo,
                            fond: bleu.fond,
                            encre: bleu.encre,
                            toucher: () =>
                                _pousser(context, const PageRetour()),
                          ),
                        ],
                      ],
                    ),
                    KeyedSubtree(
                      key: _envois,
                      child: switch (etat) {
                        EtatLocal(dejaLu: false, horsLigne: true) => Echec(
                          reessayer: widget.actualiser,
                        ),
                        null || EtatLocal(dejaLu: false) =>
                          const LinearProgressIndicator(
                            semanticsLabel: 'Chargement',
                          ),
                        EtatLocal(envois: []) => const Text(
                          'Aucun envoi en attente. Tirez l\'écran vers le bas pour actualiser.',
                        ),
                        EtatLocal(:final envois) => _Envois(envois: envois),
                      },
                    ),
                    if (stock != null && etat!.ventes.any((v) => !v.annulee))
                      _DernieresVentes(
                        stock: stock,
                        ventes: etat.ventes
                            .where((v) => !v.annulee)
                            .take(2)
                            .toList(),
                        voirTout: () => widget.ouvrirOnglet(Onglet.ventes),
                      ),
                    if (stock?.faibles.length case final nombre?
                        when nombre > 0)
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: _Pictogramme(
                            icone: Icons.warning_amber,
                            fond: couleurs.tertiaryContainer,
                            encre: couleurs.onTertiaryContainer,
                          ),
                          title: Text(
                            nombre == 1
                                ? 'Stock faible : 1 modèle'
                                : 'Stock faible : $nombre modèles',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => widget.ouvrirOnglet(Onglet.stock),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Marque extends StatelessWidget {
  const _Marque();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // Le symbole n'est lisible que sur fond blanc, même en thème sombre.
      DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Image.asset(
            'assets/marque/symbole.png',
            height: 26,
            excludeFromSemantics: true,
          ),
        ),
      ),
      const SizedBox(width: 8),
      // Violet sur blanc : lisible aussi en thème sombre.
      Flexible(
        child: ColoredBox(
          color: Colors.white,
          child: Image.asset(
            'assets/marque/nom.png',
            height: 30,
            semanticLabel: 'Playland',
          ),
        ),
      ),
    ],
  );
}

class _Reseau extends StatelessWidget {
  const _Reseau({required this.horsLigne});

  final bool horsLigne;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final encre = horsLigne
        ? couleurs.onTertiaryContainer
        : couleurs.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: horsLigne
            ? couleurs.tertiaryContainer
            : couleurs.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(horsLigne ? Icons.wifi_off : Icons.wifi, size: 14, color: encre),
          const SizedBox(width: 4),
          Text(
            horsLigne ? 'Hors ligne' : 'En ligne',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: encre,
            ),
          ),
        ],
      ),
    );
  }
}

/// La carte verte : le total du jour et « Nouvelle vente ».
class _Jour extends StatelessWidget {
  const _Jour({required this.stock, required this.ventes});

  final Stock stock;
  final List<Vente> ventes;

  // Les mêmes verts dans les deux thèmes : le texte y reste blanc.
  static const _fonce = Color(0xFF006A4E);
  static const _vert = Color(0xFF008460);

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [_fonce, _vert],
        ),
      ),
      child: CustomPaint(
        painter: const _Anneaux(),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Aujourd\'hui · ${ventes.length} '
                '${ventes.length > 1 ? 'ventes' : 'vente'}',
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              Text(
                stock.ecrire(ventes.fold<num>(0, (t, v) => t + v.total)),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _fonce,
                ),
                onPressed: () => _pousser(context, const PageVente()),
                icon: const Icon(Icons.qr_code_scanner, size: 18),
                label: const Text('Nouvelle vente'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Anneaux extends CustomPainter {
  const _Anneaux();

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..color = const Color(0x12FFFFFF);
    final centre = Offset(size.width * 0.9, size.height * 0.25);
    canvas
      ..drawCircle(centre, 60, trait)
      ..drawCircle(centre, 100, trait);
  }

  @override
  bool shouldRepaint(_Anneaux ancien) => false;
}

class _Pictogramme extends StatelessWidget {
  const _Pictogramme({
    required this.icone,
    required this.fond,
    required this.encre,
  });

  final IconData icone;
  final Color fond;
  final Color encre;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: fond,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icone, color: encre, size: 20),
  );
}

class _Raccourci extends StatelessWidget {
  const _Raccourci({
    required this.libelle,
    required this.icone,
    required this.fond,
    required this.encre,
    required this.toucher,
  });

  final String libelle;
  final IconData icone;
  final Color fond;
  final Color encre;
  final VoidCallback toucher;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: toucher,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        children: [
          _Pictogramme(icone: icone, fond: fond, encre: encre),
          const SizedBox(height: 6),
          Text(
            libelle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

class _Envois extends StatelessWidget {
  const _Envois({required this.envois});

  final List<Envoi> envois;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final titre = envois.length == 1
        ? '1 envoi à réceptionner'
        : '${envois.length} envois à réceptionner';
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (envois.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(titre, style: Theme.of(context).textTheme.titleSmall),
            ),
          for (final envoi in envois)
            ListTile(
              leading: _Pictogramme(
                icone: Icons.inventory_2_outlined,
                fond: couleurs.tertiaryContainer,
                encre: couleurs.onTertiaryContainer,
              ),
              title: Text(envois.length == 1 ? titre : envoi.reference),
              subtitle: Text(
                [
                  if (envois.length == 1) envoi.reference,
                  envoi.recu == 0
                      ? '${envoi.attendu} ${envoi.attendu > 1 ? 'articles' : 'article'}'
                      : ecrireRecus(envoi.recu, envoi.attendu),
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _pousser(context, PageEnvoi(id: envoi.id)),
            ),
        ],
      ),
    );
  }
}

class _DernieresVentes extends StatelessWidget {
  const _DernieresVentes({
    required this.stock,
    required this.ventes,
    required this.voirTout,
  });

  final Stock stock;
  final List<Vente> ventes;
  final VoidCallback voirTout;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Mes dernières ventes',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(onPressed: voirTout, child: const Text('Voir tout')),
              ],
            ),
          ),
          for (final vente in ventes) ...[
            const Divider(height: 1),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              horizontalTitleGap: 10,
              leading: _Vignette(
                photo: stock.produitDe(vente.lignes.firstOrNull?.modele)?.photo,
              ),
              title: Text(
                vente.lignes.firstOrNull?.nom ?? 'Vente',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(switch ((
                vente.faiteLe.toLocal(),
                vente.lignes.fold(0, (total, l) => total + l.quantite),
              )) {
                (final heure, final nombre) => [
                  if (!DateUtils.isSameDay(heure, DateTime.now()))
                    dates.formatShortDate(heure),
                  dates.formatTimeOfDay(
                    TimeOfDay.fromDateTime(heure),
                    alwaysUse24HourFormat: true,
                  ),
                  '$nombre ${nombre > 1 ? 'articles' : 'article'}',
                ].join(' · '),
              }),
              trailing: Text(
                stock.ecrire(vente.total),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              onTap: voirTout,
            ),
          ],
        ],
      ),
    );
  }
}

class _Vignette extends ConsumerWidget {
  const _Vignette({required this.photo});

  final String? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = switch (photo) {
      final nom? => ref.watch(photoProvider(nom)).value,
      null => null,
    };
    return Container(
      width: 40,
      height: 40,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: image == null
          ? const Icon(Icons.devices_other, size: 20)
          : Image.memory(image, fit: BoxFit.cover, excludeFromSemantics: true),
    );
  }
}
