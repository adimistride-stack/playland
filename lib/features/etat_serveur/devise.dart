class Devise {
  const Devise({
    required this.code,
    required this.libelle,
    required this.decimales,
  });

  factory Devise.depuisLigne(Map<String, dynamic> ligne) => Devise(
    code: ligne['code'] as String,
    libelle: ligne['libelle'] as String,
    decimales: ligne['decimales'] as int,
  );

  final String code;
  final String libelle;
  final int decimales;
}
