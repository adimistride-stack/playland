typedef Identifiant = ({String? email, String? telephone});

/// Le numéro se compare avec l'indicatif du pays : sans lui, deux pays pourraient se confondre.
Identifiant? lireIdentifiant(String saisie) {
  final texte = saisie.trim();
  if (texte.contains('@')) return (email: texte.toLowerCase(), telephone: null);
  final numero = texte
      .replaceFirst('(0)', '')
      .replaceAll(RegExp(r'[\s().-]'), '')
      .replaceFirst(RegExp('^00'), '+');
  return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(numero)
      ? (email: null, telephone: numero.substring(1))
      : null;
}
