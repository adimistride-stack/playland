import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../reception/page_signalement.dart' show appareilPhotoProvider;
import '../synchronisation/synchronisation.dart';
import 'versement.dart';

/// Null si la saisie n'est pas un montant de cette devise.
num? lireMontant(String saisie, int decimales) {
  final texte = saisie.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final forme = decimales == 0 ? r'^\d+$' : '^\\d+(\\.\\d{1,$decimales})?\$';
  if (!RegExp(forme).hasMatch(texte)) return null;
  final montant = num.parse(texte);
  return montant > 0 && montant < 1e11 ? montant : null;
}

/// F44 : l'argent remis à l'administrateur, avec la photo du reçu si le vendeur en a une.
class PageDeclaration extends ConsumerStatefulWidget {
  const PageDeclaration({super.key});

  @override
  ConsumerState<PageDeclaration> createState() => _PageDeclarationState();
}

class _PageDeclarationState extends ConsumerState<PageDeclaration> {
  final _montant = TextEditingController();
  String? _devise;
  Moyen _moyen = Moyen.especes;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  Uint8List? _photo;
  String? _erreur;

  @override
  void dispose() {
    _montant.dispose();
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final aujourdhui = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: aujourdhui.subtract(const Duration(days: 365)),
      lastDate: aujourdhui,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _photographier() async {
    try {
      final photo = await ref.read(appareilPhotoProvider)();
      if (photo != null && mounted) setState(() => _photo = photo);
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _erreur = 'L\'appareil photo ne s\'ouvre pas. Autorisez la caméra dans les réglages du téléphone.',
      );
    }
  }

  Future<void> _declarer(MonArgent argent) async {
    final devise = _devise ?? argent.devise;
    final montant = lireMontant(_montant.text, argent.devises[devise] ?? 2);
    if (montant == null) {
      setState(() => _erreur = 'Donnez un montant valable en $devise.');
      return;
    }
    final navigation = Navigator.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.versement,
        {
          'montant': montant,
          'devise': devise,
          'date': _date.toIso8601String().substring(0, 10),
          'moyen': _moyen.code,
          'recu': _photo != null,
        },
        photo: _photo,
      );
      navigation.pop();
    } on Exception {
      if (!mounted) return;
      setState(
        () => _erreur = 'Ce versement n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final argent = ref.watch(synchronisationProvider).value?.argent;
    final theme = Theme.of(context);
    final bouton = OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    if (argent == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('Déclarer un versement')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: () => _declarer(argent),
          child: const Text('Déclarer'),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _montant,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Montant remis',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _devise ?? argent.devise,
              decoration: const InputDecoration(
                labelText: 'Devise',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final code in argent.devises.keys)
                  DropdownMenuItem(value: code, child: Text(code)),
              ],
              onChanged: (code) => _devise = code,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<Moyen>(
              initialValue: _moyen,
              decoration: const InputDecoration(
                labelText: 'Moyen utilisé',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final moyen in Moyen.values)
                  DropdownMenuItem(value: moyen, child: Text(moyen.libelle)),
              ],
              onChanged: (moyen) => _moyen = moyen ?? _moyen,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: bouton,
              onPressed: _choisirDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                'Remis le ${MaterialLocalizations.of(context).formatShortDate(_date)}',
              ),
            ),
            const SizedBox(height: 8),
            if (_photo case final photo?) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(photo, semanticLabel: 'Photo du reçu'),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              style: bouton,
              onPressed: _photographier,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(
                _photo == null
                    ? 'Photo du reçu (facultative)'
                    : 'Reprendre la photo',
              ),
            ),
            if (_erreur case final erreur?) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  erreur,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
