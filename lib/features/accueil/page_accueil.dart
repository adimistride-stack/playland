import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../cas/page_defaut.dart';
import '../cas/page_inventaire.dart';
import '../cas/page_retour.dart';
import '../connexion/compte.dart';
import '../connexion/depot_comptes.dart';
import '../reception/envoi.dart';
import '../reception/page_envoi.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/page_mon_stock.dart';
import '../vente/page_vente.dart';
import '../vente/page_ventes.dart';
import '../versement/page_versements.dart';

class PageAccueil extends ConsumerStatefulWidget {
  const PageAccueil({required this.compte, super.key});

  final Compte compte;

  @override
  ConsumerState<PageAccueil> createState() => _PageAccueilState();
}

class _PageAccueilState extends ConsumerState<PageAccueil> {
  late final AppLifecycleListener _retour;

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

  void _ouvrir(Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  Future<void> _actualiser() =>
      ref.read(synchronisationProvider.notifier).synchroniser();

  Future<void> _seDeconnecter() async {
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
    await ref.read(depotComptesProvider).seDeconnecter();
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final etat = ref.watch(synchronisationProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Espace vendeur'),
        actions: [
          IconButton(
            onPressed: _seDeconnecter,
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      bottomNavigationBar: etat?.stock == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const PageVente()),
                ),
                icon: const Icon(Icons.point_of_sale),
                label: const Text('Vendre'),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _actualiser,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Bonjour, ${widget.compte.nom}',
                      style: textes.headlineSmall,
                    ),
                    if (widget.compte.pointDeVente case final nom?) Text(nom),
                    if (etat?.stock case final stock?) ...[
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: () => _ouvrir(const PageMonStock()),
                            icon: const Icon(Icons.inventory_2_outlined),
                            label: const Text('Mon stock'),
                          ),
                          TextButton.icon(
                            onPressed: () => _ouvrir(const PageVentes()),
                            icon: const Icon(Icons.receipt_long),
                            label: const Text('Mes ventes'),
                          ),
                          if (etat?.argent != null)
                            TextButton.icon(
                              onPressed: () => _ouvrir(const PageVersements()),
                              icon: const Icon(Icons.payments_outlined),
                              label: const Text('Mon argent'),
                            ),
                          TextButton.icon(
                            onPressed: () => _ouvrir(const PageRetour()),
                            icon: const Icon(Icons.undo),
                            label: const Text('Retour client'),
                          ),
                          TextButton.icon(
                            onPressed: () => _ouvrir(const PageDefaut()),
                            icon: const Icon(Icons.broken_image_outlined),
                            label: const Text('Défectueux'),
                          ),
                          TextButton.icon(
                            onPressed: () => _ouvrir(const PageInventaire()),
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Inventaire'),
                          ),
                        ],
                      ),
                      if (stock.faibles.length case final nombre
                          when nombre > 0)
                        Card.filled(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: ListTile(
                            textColor: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                            iconColor: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                            leading: const Icon(Icons.warning_amber),
                            title: Text(
                              nombre == 1
                                  ? 'Stock faible : 1 modèle'
                                  : 'Stock faible : $nombre modèles',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _ouvrir(const PageMonStock()),
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Text('Envois à recevoir', style: textes.titleMedium),
                    const SizedBox(height: 8),
                    ...switch (etat) {
                      EtatLocal(dejaLu: false, horsLigne: true) => [
                        Echec(reessayer: _actualiser),
                      ],
                      null || EtatLocal(dejaLu: false) => const [
                        LinearProgressIndicator(semanticsLabel: 'Chargement'),
                      ],
                      EtatLocal(envois: []) => const [
                        Text(
                          'Aucun envoi en attente. Tirez l\'écran vers le bas pour actualiser.',
                        ),
                      ],
                      EtatLocal(:final envois) => [
                        for (final envoi in envois) _CarteEnvoi(envoi: envoi),
                      ],
                    },
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CarteEnvoi extends StatelessWidget {
  const _CarteEnvoi({required this.envoi});

  final Envoi envoi;

  @override
  Widget build(BuildContext context) => Card.outlined(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      title: Text(
        envoi.reference,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: Text(
        'Envoyé le ${MaterialLocalizations.of(context).formatShortDate(envoi.date)}\n'
        '${ecrireRecus(envoi.recu, envoi.attendu)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => PageEnvoi(id: envoi.id))),
    ),
  );
}
