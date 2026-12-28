enum RoleCompte { administrateur, vendeur }

class Compte {
  const Compte({required this.nom, required this.role, required this.actif});

  factory Compte.depuisLigne(Map<String, dynamic> ligne) => Compte(
    nom: ligne['nom'] as String,
    role: RoleCompte.values.byName(ligne['role'] as String),
    actif: ligne['actif'] as bool,
  );

  final String nom;
  final RoleCompte role;
  final bool actif;
}
