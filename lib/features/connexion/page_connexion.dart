import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import 'depot_comptes.dart';
import 'identifiant.dart';

class PageConnexion extends ConsumerStatefulWidget {
  const PageConnexion({super.key});

  @override
  ConsumerState<PageConnexion> createState() => _PageConnexionState();
}

class _PageConnexionState extends ConsumerState<PageConnexion> {
  final _identifiant = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _masque = true;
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
    final identifiant = lireIdentifiant(_identifiant.text);
    if (identifiant == null || _motDePasse.text.isEmpty) {
      setState(
        () => _erreur = identifiant == null
            ? 'Entrez un numéro avec l\'indicatif du pays, par exemple +237 6 00 00 00 00, ou un e-mail.'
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
        .seConnecter(identifiant, _motDePasse.text);
    if (!mounted) return;
    if (echec == null) TextInput.finishAutofillContext();
    setState(() {
      _enCours = false;
      _erreur = switch (echec) {
        null => null,
        EchecConnexion.refus => 'Identifiant ou mot de passe incorrect.',
        EchecConnexion.tropDeTentatives =>
          'Trop de tentatives. Réessayez dans quelques minutes.',
        EchecConnexion.panne => messagePanne,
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
                    const _Logo(),
                    const SizedBox(height: 32),
                    Text(
                      'Espace vendeur',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _identifiant,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Téléphone ou e-mail',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _motDePasse,
                      obscureText: _masque,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _seConnecter(),
                      decoration: InputDecoration(
                        labelText: 'Mot de passe',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _masque = !_masque),
                          tooltip: _masque
                              ? 'Afficher le mot de passe'
                              : 'Masquer le mot de passe',
                          icon: Icon(
                            _masque ? Icons.visibility : Icons.visibility_off,
                          ),
                        ),
                      ),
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
                      onPressed: _enCours ? null : _seConnecter,
                      child: Text(
                        _enCours ? 'Connexion en cours' : 'Se connecter',
                      ),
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
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      // Le violet du logo n'est lisible que sur fond blanc, même en thème sombre.
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Image.asset(
        'assets/marque/logo.png',
        height: 128,
        semanticLabel: 'Playland, électronique et multimédia',
      ),
    ),
  );
}
