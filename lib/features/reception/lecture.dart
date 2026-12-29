import 'envoi.dart';

/// Ce que désigne un code lu pendant la réception d'un envoi.
sealed class Lecture {
  const Lecture();
}

/// `modele` n'est renseigné que pour une étiquette préparée à l'avance.
class TelephoneAttendu extends Lecture {
  const TelephoneAttendu(this.code, this.ligne, {this.modele});
  final String code;
  final Ligne ligne;
  final String? modele;
}

class TelephoneDejaRecu extends Lecture {
  const TelephoneDejaRecu(this.code);
  final String code;
}

class EtiquetteSansModele extends Lecture {
  const EtiquetteSansModele(this.code);
  final String code;
}

class BoiteDeTelephone extends Lecture {
  const BoiteDeTelephone(this.ligne);
  final Ligne ligne;
}

class Accessoire extends Lecture {
  const Accessoire(this.ligne);
  final Ligne ligne;
}

class NumeroImei extends Lecture {
  const NumeroImei();
}

class CodeInconnu extends Lecture {
  const CodeInconnu(this.code);
  final String code;
}

/// Un même code-barres se lit sur 12 chiffres (UPC) ou sur 13 avec un zéro devant (EAN).
bool memeBoite(String a, String b) => _sansZero(a) == _sansZero(b);

String _sansZero(String code) =>
    code.length == 13 && code.startsWith('0') ? code.substring(1) : code;

final _etiquette = RegExp(r'^(PL[0-9A-HJKMNP-TV-Z]{8}|ST-[0-9]{4,8})$');

/// Une étiquette absente de l'envoi passe pour préparée à l'avance : sans Internet, seul le serveur
/// saura si elle appartient à un autre envoi. `modele` est celui choisi pour ces étiquettes.
Lecture interpreter(String saisie, Envoi envoi, {String? modele}) {
  final code = saisie.trim().toUpperCase();
  if (envoi.telephones[code] case final telephone?) {
    final ligne = envoi.ligneDe(telephone.modele);
    if (telephone.recu) return TelephoneDejaRecu(code);
    if (ligne != null) return TelephoneAttendu(code, ligne);
  }
  for (final ligne in envoi.lignes) {
    if (ligne.codes.any((boite) => memeBoite(boite, code))) {
      return ligne.parUnite ? BoiteDeTelephone(ligne) : Accessoire(ligne);
    }
  }
  if (_etiquette.hasMatch(code)) {
    final ligne = envoi.ligneDe(modele);
    return ligne == null
        ? EtiquetteSansModele(code)
        : TelephoneAttendu(code, ligne, modele: modele);
  }
  return imeiValide(code) ? const NumeroImei() : CodeInconnu(code);
}

/// Quinze chiffres, dont le dernier contrôle les autres (clé de Luhn).
bool imeiValide(String numero) {
  if (!RegExp(r'^\d{15}$').hasMatch(numero)) return false;
  var somme = 0;
  for (var i = 0; i < 15; i++) {
    final chiffre = int.parse(numero[i]) * (i.isOdd ? 2 : 1);
    somme += chiffre ~/ 10 + chiffre % 10;
  }
  return somme % 10 == 0;
}
