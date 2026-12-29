import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reception/fiche_telephone.dart';
import '../synchronisation/depot_synchronisation.dart';
import '../synchronisation/synchronisation.dart';

const _defauts = ['bon', 'rayé', 'cassé', 'remplacé'];

/// F55 : le vendeur met lui-même en stock l'appareil qu'il a en main, sans prix d'achat.
class PageAjout extends ConsumerStatefulWidget {
  const PageAjout({super.key});

  @override
  ConsumerState<PageAjout> createState() => _PageAjoutState();
}

class _PageAjoutState extends ConsumerState<PageAjout> {
  final _marque = TextEditingController(text: 'iPhone');
  final _modele = TextEditingController();
  final _imei = TextEditingController();
  final _batterie = TextEditingController();
  String? _ecran;
  String? _coque;
  String? _message;
  bool _enCours = false;
  // Change après un ajout : les listes repartent vides.
  int _tour = 0;

  @override
  void dispose() {
    for (final champ in [_marque, _modele, _imei, _batterie]) {
      champ.dispose();
    }
    super.dispose();
  }

  Future<void> _scanner() async {
    final lu = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const ScanImei()));
    if (lu != null) _imei.text = lu;
  }

  Future<void> _ajouter() async {
    final batterie = int.tryParse(_batterie.text);
    final imei = _imei.text.trim();
    final erreur = _marque.text.trim().isEmpty || _modele.text.trim().isEmpty
        ? 'Indiquez la marque et le modèle.'
        : batterie != null && batterie > 100
        ? 'La batterie se note de 0 à 100.'
        : imei.isNotEmpty && imei.length != 15
        ? 'Un IMEI a 15 chiffres.'
        : null;
    if (erreur != null) return setState(() => _message = erreur);
    setState(() => _enCours = true);
    final refus = await ref.read(depotSynchronisationProvider).ajouterAppareil({
      'marque': _marque.text.trim(),
      'nom': _modele.text.trim(),
      'imei': imei,
      'batterie': batterie,
      'etat': [
        if (_ecran != null) 'Écran $_ecran',
        if (_coque != null) 'coque $_coque',
      ].join(', '),
    });
    if (refus == null) {
      await ref.read(synchronisationProvider.notifier).synchroniser();
    }
    if (!mounted) return;
    setState(() {
      _enCours = false;
      _message = refus ?? '${_marque.text} ${_modele.text} ajouté au stock.';
      if (refus == null) {
        _imei.clear();
        _batterie.clear();
        _ecran = _coque = null;
        _tour++;
      }
    });
  }

  InputDecoration _cadre(String libelle) =>
      InputDecoration(labelText: libelle, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ajouter un appareil')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _marque, decoration: _cadre('Marque')),
          const SizedBox(height: 12),
          TextField(
            controller: _modele,
            decoration: _cadre('Modèle (ex. 11 128GB)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _imei,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(15),
            ],
            decoration: _cadre('IMEI (facultatif)').copyWith(
              suffixIcon: IconButton(
                onPressed: _scanner,
                tooltip: 'Scanner l\'IMEI',
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _batterie,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _cadre('Batterie %'),
          ),
          for (final (libelle, choisir) in [
            ('Écran', (String? d) => _ecran = d),
            ('Coque', (String? d) => _coque = d),
          ]) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('$libelle$_tour'),
              decoration: _cadre(libelle),
              items: [
                for (final defaut in _defauts)
                  DropdownMenuItem(value: defaut, child: Text(defaut)),
              ],
              onChanged: choisir,
            ),
          ],
          if (_message case final message?) ...[
            const SizedBox(height: 16),
            Semantics(liveRegion: true, child: Text(message)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _enCours ? null : _ajouter,
            child: const Text('Ajouter au stock'),
          ),
        ],
      ),
    ),
  );
}
