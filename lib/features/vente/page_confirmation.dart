import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'elements.dart';
import '../../core/theme.dart';
import 'page_ventes.dart';
import 'stock.dart';
import 'vente.dart';

/// « Vente enregistrée » : ce qui a été vendu, et l'annulation tant que le délai court.
class PageConfirmation extends ConsumerWidget {
  const PageConfirmation({required this.vente, this.neuve = true, super.key});

  /// Juste après l'encaissement ; sinon, ouverte depuis « Mes ventes ».
  final bool neuve;

  /// L'identifiant de l'opération, qui est aussi celui de la vente.
  final String vente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final faite = etat?.ventes.where((v) => v.id == vente).firstOrNull;
    final refus = etat?.refusees.where((o) => o.id == vente).firstOrNull?.refus;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          faite?.reference == null ? 'Vente' : 'Vente ${faite!.reference}',
        ),
        actions: [
          MenuPoints({
            'Actualiser': () =>
                ref.read(synchronisationProvider.notifier).synchroniser(),
          }),
        ],
      ),
      bottomNavigationBar: !neuve
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Nouvelle vente'),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: faite == null || stock == null
                    ? Text(
                        refus ??
                            'Voyez « Ventes » pour l\'état de cette vente.',
                      )
                    : _Resume(
                        neuve: neuve,
                        vente: faite,
                        stock: stock,
                        delai: etat!.delaiAnnulation,
                        annuler: () => annulerVente(context, ref, faite.id),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Resume extends StatelessWidget {
  const _Resume({
    required this.neuve,
    required this.vente,
    required this.stock,
    required this.delai,
    required this.annuler,
  });

  final bool neuve;
  final Vente vente;
  final Stock stock;
  final int delai;
  final VoidCallback annuler;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final bleu = bleuPlayland(theme.brightness);
    final dates = MaterialLocalizations.of(context);
    String heure(DateTime moment) => dates.formatTimeOfDay(
      TimeOfDay.fromDateTime(moment),
      alwaysUse24HourFormat: true,
    );
    final faite = vente.faiteLe.toLocal();
    final discret = theme.textTheme.bodySmall?.copyWith(
      color: couleurs.onSurfaceVariant,
    );
    Widget rangee(String libelle, String valeur) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(libelle, style: discret)),
          Text(
            valeur,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    final telephones = [
      for (final ligne in vente.lignes)
        if (ligne.code case final code?)
          'Le téléphone $code est marqué comme vendu.',
    ];
    final pieces = [
      for (final ligne in vente.lignes)
        if (ligne.code == null)
          _deduit(stock.produitDe(ligne.modele)?.famille ?? '', ligne.quantite),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Center(
          child: CircleAvatar(
            radius: 32,
            backgroundColor: vente.annulee
                ? couleurs.errorContainer
                : couleurs.primaryContainer,
            child: Icon(
              vente.annulee ? Icons.close : Icons.check,
              size: 32,
              color: vente.annulee ? couleurs.error : couleurs.primary,
            ),
          ),
        ),
        Column(
          children: [
            Text(
              vente.annulee
                  ? 'Vente annulée'
                  : neuve
                  ? 'Vente enregistrée'
                  : 'Total encaissé',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              stock.ecrire(vente.total),
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              '${dates.formatShortDate(faite)} · ${heure(faite)}',
              style: discret,
            ),
          ],
        ),
        if (!vente.annulee)
          for (final ligne in vente.lignes)
            if (ligne.prixAffiche != null)
              Center(
                child: Pastille(
                  switch (ligne.decision) {
                    'confirme' => 'Prix confirmé',
                    'conteste' => ['Prix contesté', ?ligne.reponse].join(' : '),
                    _ => 'Prix à confirmer',
                  },
                  fond: couleurs.tertiaryContainer,
                  encre: couleurs.onTertiaryContainer,
                ),
              ),
        if (vente.lignes.any((l) => l.retourne))
          Center(
            child: Pastille(
              'Retourné par le client',
              fond: couleurs.errorContainer,
              encre: couleurs.error,
            ),
          ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final ligne in vente.lignes) ...[
                  rangee(
                    ligne.quantite > 1
                        ? '${ligne.quantite} × ${ligne.nom}'
                        : ligne.nom,
                    stock.ecrire(ligne.prix * ligne.quantite),
                  ),
                  const Divider(height: 1),
                ],
                rangee('Paiement', vente.paiement?.libelle ?? 'Non renseigné'),
              ],
            ),
          ),
        ),
        if (!vente.annulee)
          Encart(
            [...telephones, ...pieces].join(' '),
            fond: bleu.fond,
            encre: bleu.encre,
          ),
        if (vente.annulable(delai, DateTime.now())) ...[
          TextButton(onPressed: annuler, child: const Text('Annuler la vente')),
          Text(
            'Annulation avec motif possible jusqu\'à '
            '${heure(faite.add(Duration(minutes: delai)))}.',
            textAlign: TextAlign.center,
            style: discret,
          ),
        ],
      ],
    );
  }
}

/// « Un chargeur a été déduit du stock. »
String _deduit(String famille, int quantite) => quantite > 1
    ? '$quantite ${motPiece(famille, quantite)} ont été déduits du stock.'
    : 'Un ${motPiece(famille, 1)} a été déduit du stock.';
