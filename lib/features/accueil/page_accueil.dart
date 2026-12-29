import '../../core/apparence.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cas/page_defaut.dart';
import '../connexion/compte.dart';
import '../connexion/depot_comptes.dart';
import '../synchronisation/page_synchronisation.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/page_refus.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/page_ajout.dart';
import '../vente/page_mon_stock.dart';
import '../vente/page_vente.dart';
import '../vente/page_ventes.dart';
import 'barre.dart';
import 'tableau.dart';

/// L'espace vendeur : les onglets de la barre du bas.
class PageAccueil extends ConsumerStatefulWidget {
  const PageAccueil({required this.compte, super.key});

  final Compte compte;

  @override
  ConsumerState<PageAccueil> createState() => _PageAccueilState();
}

class _PageAccueilState extends ConsumerState<PageAccueil> {
  late final AppLifecycleListener _retour;
  Onglet _onglet = Onglet.accueil;

  @override
  void initState() {
    super.initState();
    _retour = AppLifecycleListener(onResume: _actualiser);
  }

  @override
  void dispose() {
    _retour.dispose();
    super.dispose();
  }

  Future<void> _actualiser() =>
      ref.read(synchronisationProvider.notifier).synchroniser();

  void _choisir(Onglet onglet) => setState(() => _onglet = onglet);

  @override
  Widget build(BuildContext context) {
    final stockConnu = ref.watch(synchronisationProvider).value?.stock != null;
    return PopScope(
      canPop: _onglet == Onglet.accueil,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _choisir(Onglet.accueil);
      },
      child: Scaffold(
        body: switch (_onglet) {
          Onglet.accueil => Tableau(
            compte: widget.compte,
            actualiser: _actualiser,
            ouvrirOnglet: _choisir,
          ),
          Onglet.stock => PageMonStock(retour: () => _choisir(Onglet.accueil)),
          Onglet.ventes => const PageVentes(),
          Onglet.plus => const _Plus(),
        },
        bottomNavigationBar: Barre(
          courant: _onglet,
          choisir: _choisir,
          vendre: stockConnu
              ? () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const PageVente()),
                )
              : null,
        ),
      ),
    );
  }
}

class _Plus extends ConsumerWidget {
  const _Plus();

  Future<void> _seDeconnecter(BuildContext context, WidgetRef ref) async {
    final depot = ref.read(depotComptesProvider);
    final attente = ref.read(synchronisationProvider).value?.enAttente ?? 0;
    if (attente > 0) {
      final confirme = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Se déconnecter ?'),
          content: Text(
            'Opérations en attente d\'envoi : $attente. Elles restent sur ce téléphone et partiront '
            'à votre prochaine connexion ici.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Se déconnecter'),
            ),
          ],
        ),
      );
      if (confirme != true) return;
    }
    await depot.seDeconnecter();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(synchronisationProvider).value;

    Widget entree(IconData icone, String libelle, Widget page) => ListTile(
      leading: Icon(icone),
      title: Text(libelle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context)
              .push<void>(MaterialPageRoute(builder: (_) => page)),
    );

    return Scaffold(
      appBar: AppBar(titleSpacing: 16, title: const Text('Plus')),
      body: Column(
        children: [
          const Bandeau(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: ListTile.divideTiles(
                      context: context,
                      tiles: [
                        if (etat?.stock != null) ...[
                          entree(
                            Icons.add,
                            'Ajouter un appareil',
                            const PageAjout(),
                          ),
                          entree(
                            Icons.broken_image_outlined,
                            'Produit défectueux',
                            const PageDefaut(),
                          ),
                        ],
                        entree(
                          Icons.sync,
                          'Synchronisation',
                          const PageSynchronisation(),
                        ),
                        if (etat != null && etat.refusees.isNotEmpty)
                          entree(
                            Icons.error_outline,
                            'Opérations refusées',
                            const PageRefus(),
                          ),
                        SwitchListTile(
                          secondary: const Icon(Icons.dark_mode_outlined),
                          title: const Text('Thème sombre'),
                          value: ref.watch(themeSombreProvider),
                          onChanged: ref
                              .read(themeSombreProvider.notifier)
                              .choisir,
                        ),
                        ListTile(
                          leading: const Icon(Icons.logout),
                          title: const Text('Se déconnecter'),
                          onTap: () => _seDeconnecter(context, ref),
                        ),
                      ],
                    ).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
