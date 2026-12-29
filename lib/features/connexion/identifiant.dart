/// On se connecte avec un e-mail, sans majuscules ni espaces autour.
String? lireEmail(String saisie) {
  final texte = saisie.trim().toLowerCase();
  return texte.contains('@') ? texte : null;
}
