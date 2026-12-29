import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../../core/theme.dart';
import '../vente/elements.dart';
import 'champ_mot_de_passe.dart';
import 'depot_comptes.dart';
import 'identifiant.dart';

/// Planche 02.
class PageConnexion extends ConsumerStatefulWidget {
  const PageConnexion({super.key});

  @override
  ConsumerState<PageConnexion> createState() => _PageConnexionState();
}

class _PageConnexionState extends ConsumerState<PageConnexion> {
  final _identifiant = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _garder = true;
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _identifiant.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _seConnecter() async {
    if (_enCours) return;
    final email = lireEmail(_identifiant.text);
    if (email == null || _motDePasse.text.isEmpty) {
      setState(
        () => _erreur = email == null
            ? 'Entrez votre e-mail.'
            : 'Entrez votre mot de passe.',
      );
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final echec = await ref
        .read(depotComptesProvider)
        .seConnecter(email, _motDePasse.text, garder: _garder);
    if (!mounted) return;
    if (echec == null) TextInput.finishAutofillContext();
    setState(() {
      _enCours = false;
      _erreur = switch (echec) {
        null => null,
        EchecConnexion.refus => 'Identifiant ou mot de passe incorrect.',
        EchecConnexion.desactive =>
          'Ce compte est désactivé. Contactez votre administrateur.',
        EchecConnexion.tropDeTentatives =>
          'Trop de tentatives. Réessayez dans quelques minutes.',
        EchecConnexion.panne => messagePanne,
      };
    });
  }

  Future<void> _oubli() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Mot de passe oublié ?'),
      content: const Text(
        'Demandez à votre administrateur de le réinitialiser. Il vous donnera un mot de passe '
        'provisoire.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Compris'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final bleu = bleuPlayland(theme.brightness);
    return Scaffold(
      backgroundColor: couleurs.surface,
      // En bas de l'écran, sous le clavier quand il est ouvert.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bleu.fond,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 18, color: bleu.encre),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Votre administrateur crée votre compte et peut réinitialiser votre mot de passe.',
                  style: TextStyle(fontSize: 12, color: bleu.encre),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Logo(),
                    const SizedBox(height: 16),
                    Text(
                      'Connexion',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    Text(
                      'Accédez à votre boutique.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: couleurs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 28),
                    Champ(
                      'E-mail',
                      child: TextField(
                        controller: _identifiant,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          suffixIcon: Icon(Icons.mail_outline),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Champ(
                      'Mot de passe',
                      child: ChampMotDePasse(
                        controleur: _motDePasse,
                        remplissage: AutofillHints.password,
                        valider: _seConnecter,
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => setState(() => _garder = !_garder),
                      borderRadius: BorderRadius.circular(8),
                      child: Semantics(
                        checked: _garder,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            spacing: 8,
                            children: [
                              Icon(
                                _garder
                                    ? Icons.check_circle_outline
                                    : Icons.radio_button_unchecked,
                                size: 20,
                                color: _garder
                                    ? couleurs.primary
                                    : couleurs.onSurfaceVariant,
                              ),
                              const Expanded(
                                child: Text('Garder ma session ouverte'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_erreur case final erreur?) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          erreur,
                          style: TextStyle(color: couleurs.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _enCours ? null : _seConnecter,
                      child: Text(
                        _enCours ? 'Connexion en cours' : 'Se connecter',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _oubli,
                      child: const Text('Mot de passe oublié ?'),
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

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Center(
    child: DecoratedBox(
      decoration: BoxDecoration(
        // Le logo n'est lisible que sur fond blanc, même en thème sombre.
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Image.asset(
          'assets/marque/logo.png',
          height: 112,
          semanticLabel: 'Playland, électronique et multimédia',
        ),
      ),
    ),
  );
}
