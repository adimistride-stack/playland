import 'package:material_ui/material_ui.dart';

class ChampMotDePasse extends StatefulWidget {
  const ChampMotDePasse({
    required this.controleur,
    this.libelle,
    required this.remplissage,
    this.aide,
    this.valider,
    super.key,
  });

  final TextEditingController controleur;

  /// Null quand le libellé est écrit au-dessus du champ.
  final String? libelle;
  final String remplissage;
  final String? aide;
  final VoidCallback? valider;

  @override
  State<ChampMotDePasse> createState() => _ChampMotDePasseState();
}

class _ChampMotDePasseState extends State<ChampMotDePasse> {
  bool _masque = true;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controleur,
    obscureText: _masque,
    autofillHints: [widget.remplissage],
    textInputAction: widget.valider == null
        ? TextInputAction.next
        : TextInputAction.done,
    onSubmitted: (_) => widget.valider?.call(),
    decoration: InputDecoration(
      labelText: widget.libelle,
      helperText: widget.aide,
      border: const OutlineInputBorder(),
      // Sans cela, la touche Suivant du clavier va sur ce bouton et non sur le champ d'après.
      suffixIcon: ExcludeFocusTraversal(
        child: IconButton(
          onPressed: () => setState(() => _masque = !_masque),
          tooltip: _masque
              ? 'Afficher le mot de passe'
              : 'Masquer le mot de passe',
          icon: Icon(
            _masque ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ),
    ),
  );
}
