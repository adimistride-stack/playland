import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../connexion/compte.dart';
import '../connexion/depot_comptes.dart';
import '../reception/envoi.dart';
import '../reception/page_envoi.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/page_vente.dart';
import '../vente/page_ventes.dart';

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
                    if (etat?.stock != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => const PageVentes(),
                            ),
                          ),
                          icon: const Icon(Icons.receipt_long),
                          label: const Text('Mes ventes'),
                        ),
                      ),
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
