# Modèle de données

Une ligne par table, ajoutée par l'incrément qui la crée. Le détail est dans `supabase/migrations/`.

| Table | Contenu | Lecture | Écriture |
|---|---|---|---|
| `devise` | les cinq devises et leur nombre de décimales | compte actif | migration seulement |
| `profil` | rôle, nom, état, point de vente et mot de passe provisoire d'un compte de `auth.users` | son propre profil ; tous pour l'administrateur | fonctions de la base |
| `point_de_vente` | nom unique, ville, pays, devise locale | administrateur ; le sien pour un vendeur | administrateur, création seulement |
| `historique` | qui a fait quoi, sur quel compte, quand (F47) | administrateur | fonctions de la base, ajout seulement |

Fonctions réservées à l'administrateur : `lister_vendeurs`, `creer_vendeur`, `activer_vendeur`,
`imposer_changement_mot_de_passe`. Chaque écriture ajoute une ligne à `historique`.
