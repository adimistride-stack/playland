enum RoleCompte { administrateur, vendeur }

class Compte {
  const Compte({
    required this.nom,
    required this.role,
    required this.actif,
    this.motDePasseProvisoire = false,
    this.pointDeVente,
  });

  factory Compte.depuisLigne(Map<String, dynamic> ligne) => Compte(
    nom: ligne['nom'] as String,
    role: RoleCompte.values.byName(ligne['role'] as String),
    actif: ligne['actif'] as bool,
    motDePasseProvisoire: ligne['mot_de_passe_provisoire'] as bool,
    pointDeVente:
        (ligne['point_de_vente'] as Map<String, dynamic>?)?['nom'] as String?,
  );

  /// Au format de `depuisLigne`, pour ouvrir l'espace sans Internet.
  Map<String, dynamic> enLigne() => {
    'nom': nom,
    'role': role.name,
    'actif': actif,
    'mot_de_passe_provisoire': motDePasseProvisoire,
    'point_de_vente': pointDeVente == null ? null : {'nom': pointDeVente},
  };

  final String nom;
  final RoleCompte role;
  final bool actif;
  final bool motDePasseProvisoire;
  final String? pointDeVente;
}
