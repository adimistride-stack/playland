import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../connexion/depot_comptes.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/elements.dart';
import '../vente/stock.dart';
import 'envoi.dart';
import 'page_cloture.dart';
import 'page_recus.dart';
import 'page_scan.dart';
import 'page_signalement.dart';
import 'quantite.dart';

/// L'envoi demandé, ou null s'il n'est plus à recevoir.
final envoiProvider = Provider.family<Envoi?, String>(
  (ref, id) => ref
      .watch(synchronisationProvider)
      .value
      ?.envois
      .where((envoi) => envoi.id == id)
      .firstOrNull,
);

/// Planche 05 : la réception d'un envoi.
class PageEnvoi extends ConsumerWidget {
  const PageEnvoi({required this.id, super.key});

  final String id;

  void _pousser(BuildContext context, Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  /// Un produit que l'envoi ne connaît pas : son code, puis sa photo.
  Future<void> _signaler(BuildContext context) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _CodeInconnu(),
    );
    if (code != null && context.mounted) {
      _pousser(context, PageSignalement(envoi: id, code: code));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envoi = ref.watch(envoiProvider(id));
    if (envoi == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Cet envoi n\'est plus à recevoir.'),
        ),
      );
    }
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final bleu = bleuPlayland(theme.brightness);
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final boutique = ref.watch(compteProvider).value?.compte?.pointDeVente;
    final avis = _avis(envoi, stock);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Réception'),
        actions: [
          MenuPoints({
            'Téléphones reçus': () => _pousser(context, PageRecus(envoi: id)),
            'Actualiser': () =>
                ref.read(synchronisationProvider.notifier).synchroniser(),
          }),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: () => _pousser(context, PageCloture(envoi: id)),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Clôturer la réception'),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          envoi.reference,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Pastille('En cours', fond: bleu.fond, encre: bleu.encre),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _Avancement(envoi: envoi, boutique: boutique),
                  const SizedBox(height: 12),
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final (rang, ligne) in envoi.lignes.indexed) ...[
                          if (rang > 0) const Divider(height: 1),
                          _LigneEnvoi(
                            envoi: envoi,
                            ligne: ligne,
                            photo: stock?.produitDe(ligne.modele)?.photo,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: couleurs.surface,
                      foregroundColor: couleurs.onSurface,
                    ),
                    onPressed: () => _pousser(context, PageScan(envoi: id)),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scanner un article'),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () =>
                        _pousser(context, PageScan(envoi: id, saisie: true)),
                    child: const Text('Saisir un code manuellement'),
                  ),
                  if (avis != null) ...[
                    const SizedBox(height: 4),
                    Encart(
                      avis,
                      fond: couleurs.tertiaryContainer,
                      encre: couleurs.onTertiaryContainer,
                    ),
                  ],
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => _signaler(context),
                    child: const Text('Signaler un produit inconnu'),
                  ),
                  if (envoi.signalements.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Produits signalés',
                      style: theme.textTheme.titleSmall,
                    ),
                    for (final signale in envoi.signalements)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(signale.code),
                        subtitle: Text(signale.reponse),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// « Il manque 2 chargeurs. » ; null quand tout est arrivé.
  static String? _avis(Envoi envoi, Stock? stock) {
    final manquantes = [
      for (final ligne in envoi.lignes)
        if (ligne.attendue > envoi.recuDe(ligne)) ligne,
    ];
    if (manquantes.isEmpty) return null;
    final nombre = manquantes.fold(
      0,
      (total, l) => total + l.attendue - envoi.recuDe(l),
    );
    final famille = manquantes.length == 1
        ? stock?.produitDe(manquantes.single.modele)?.famille ?? ''
        : '';
    return 'Il manque $nombre ${motPiece(famille, nombre)}. Si vous clôturez maintenant, le '
        'responsable recevra un rapport d\'écart.';
  }
}

class _Avancement extends StatelessWidget {
  const _Avancement({required this.envoi, required this.boutique});

  final Envoi envoi;
  final String? boutique;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gras = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              children: [
                Expanded(child: Text('Articles reçus', style: gras)),
                Text('${envoi.recu} / ${envoi.attendu}', style: gras),
              ],
            ),
            LinearProgressIndicator(
              value: envoi.attendu == 0
                  ? 0
                  : (envoi.recu / envoi.attendu).clamp(0, 1),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              semanticsLabel: 'Articles reçus',
            ),
            if (boutique case final boutique?)
              Text(
                boutique,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Un accessoire se compte au toucher ; un modèle de téléphone ouvre la liste des reçus.
class _LigneEnvoi extends ConsumerWidget {
  const _LigneEnvoi({
    required this.envoi,
    required this.ligne,
    required this.photo,
  });

  final Envoi envoi;
  final Ligne ligne;
  final String? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couleurs = Theme.of(context).colorScheme;
    final recu = envoi.recuDe(ligne);
    final ecart = ligne.attendue - recu;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      leading: Vignette(photo: photo, taille: 40),
      title: Text(ligne.nom),
      subtitle: Text(switch (ecart) {
        > 0 => ecart == 1 ? '1 article manquant' : '$ecart articles manquants',
        < 0 => '${-ecart} en surplus',
        _ when ligne.parUnite =>
          recu == 1 ? '1 code unique' : '$recu codes uniques',
        _ => 'Complet',
      }),
      trailing: Pastille(
        '$recu / ${ligne.attendue}',
        fond: ecart == 0
            ? couleurs.primaryContainer
            : couleurs.tertiaryContainer,
        encre: ecart == 0
            ? couleurs.onPrimaryContainer
            : couleurs.onTertiaryContainer,
      ),
      onTap: ligne.parUnite
          ? () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => PageRecus(envoi: envoi.id)),
            )
          : () => saisirQuantite(context, ref, envoi.id, ligne),
    );
  }
}

class _CodeInconnu extends StatefulWidget {
  const _CodeInconnu();

  @override
  State<_CodeInconnu> createState() => _CodeInconnuState();
}

class _CodeInconnuState extends State<_CodeInconnu> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _valider() {
    final code = _code.text.trim().toUpperCase();
    if (code.isNotEmpty) Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Produit inconnu'),
    content: TextField(
      controller: _code,
      autofocus: true,
      autocorrect: false,
      maxLength: 200,
      onSubmitted: (_) => _valider(),
      decoration: const InputDecoration(labelText: 'Code lu sur le produit'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(onPressed: _valider, child: const Text('Continuer')),
    ],
  );
}
