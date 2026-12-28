# Modèle de données

Une ligne par table, ajoutée par l'incrément qui la crée. Le détail est dans `supabase/migrations/`.

| Table | Contenu | Lecture | Écriture |
|---|---|---|---|
| `devise` | les cinq devises et leur nombre de décimales | compte actif | migration seulement |
| `profil` | rôle, nom et état d'un compte de `auth.users` | son propre profil ; tous pour l'administrateur | serveur seulement |
| `point_de_vente` | nom unique, ville, pays, devise locale | administrateur | administrateur, création seulement |
