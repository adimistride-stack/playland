import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import 'champ_mot_de_passe.dart';
import 'depot_comptes.dart';

/// Première connexion : le serveur n'ouvre aucune donnée tant que le mot de passe est provisoire.
class PageMotDePasse extends ConsumerStatefulWidget {
  const PageMotDePasse({required this.nom, super.key});

  final String nom;

  @override
  ConsumerState<PageMotDePasse> createState() => _PageMotDePasseState();
}

class _PageMotDePasseState extends ConsumerState<PageMotDePasse> {
  // Même minimum que GOTRUE_PASSWORD_MIN_LENGTH.
  static const _minimum = 10;

  final _provisoire = TextEditingController();
  final _nouveau = TextEditingController();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _provisoire.dispose();
    _nouveau.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_enCours) return;
    if (_provisoire.text.isEmpty || _nouveau.text.length < _minimum) {
      setState(
        () => _erreur = _provisoire.text.isEmpty
            ? 'Entrez le mot de passe provisoire.'
            : 'Le nouveau mot de passe fait $_minimum caractères au moins.',
      );
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final echec = await ref
        .read(depotComptesProvider)
        .changerMotDePasse(_provisoire.text, _nouveau.text);
    if (!mounted) return;
    if (echec == null) {
      TextInput.finishAutofillContext();
      ref.invalidate(compteProvider);
      return;
    }
    setState(() {
      _enCours = false;
      _erreur = switch (echec) {
        EchecChangement.actuelIncorrect =>
          'Le mot de passe provisoire est incorrect.',
        EchecChangement.identique =>
          'Choisissez un mot de passe différent du provisoire.',
        EchecChangement.refuse =>
          'Ce mot de passe est refusé. Choisissez-en un autre.',
        EchecChangement.sessionFermee =>
          'Reconnectez-vous avec le mot de passe provisoire.',
        EchecChangement.panne => messagePanne,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Bienvenue, ${widget.nom}',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Remplacez le mot de passe provisoire par le vôtre pour commencer.',
                    ),
                    const SizedBox(height: 24),
                    ChampMotDePasse(
                      controleur: _provisoire,
                      libelle: 'Mot de passe provisoire',
                      remplissage: AutofillHints.password,
                    ),
                    const SizedBox(height: 16),
                    ChampMotDePasse(
                      controleur: _nouveau,
                      libelle: 'Nouveau mot de passe',
                      remplissage: AutofillHints.newPassword,
                      aide: '$_minimum caractères au moins',
                      valider: _enregistrer,
                    ),
                    if (_erreur case final erreur?) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          erreur,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _enCours ? null : _enregistrer,
                      child: Text(
                        _enCours ? 'Enregistrement en cours' : 'Enregistrer',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: ref.read(depotComptesProvider).seDeconnecter,
                      child: const Text('Utiliser un autre compte'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
