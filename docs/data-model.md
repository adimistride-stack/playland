# Modèle de données

Une ligne par table, ajoutée par l'incrément qui la crée. Le détail est dans `supabase/migrations/`.

| Table | Contenu | Lecture | Écriture |
|---|---|---|---|
| `devise` | les cinq devises et leur nombre de décimales | compte actif | migration seulement |
| `profil` | rôle, nom, état, point de vente et mot de passe provisoire d'un compte de `auth.users` | son propre profil ; tous pour l'administrateur | fonctions de la base |
| `point_de_vente` | nom unique, ville, pays, devise locale | administrateur ; le sien pour un vendeur | administrateur, création seulement |
| `categorie` | nom et catégorie principale, deux niveaux au plus (F07) | administrateur | administrateur, création seulement |
| `modele` | marque, nom, catégorie, type de suivi, description, photo (F08, F09) | administrateur | `enregistrer_modele` |
| `code_barres` | codes de boîte d'un modèle, chacun unique | administrateur | `enregistrer_modele` |
| `prix_vente` | prix d'un modèle, devise, date de début, auteur (F11, F13) ; le dernier est en vigueur | administrateur | `fixer_prix`, ajout seulement |
| `taux_change` | ce que vaut 1 euro dans une devise, date de début, auteur (F14) | administrateur | `fixer_taux`, ajout seulement |
| `reglage` | une seule ligne : la devise de référence des bénéfices | administrateur | `choisir_devise_reference` |
| `historique` | qui a fait quoi, sur quoi, quand, et la fiche d'avant une modification (F47) | administrateur | fonctions et déclencheurs de la base, ajout seulement |

Fonctions réservées à l'administrateur : `lister_vendeurs`, `creer_vendeur`, `activer_vendeur`,
`imposer_changement_mot_de_passe`, `enregistrer_modele`, `fixer_prix`, `fixer_taux`,
`choisir_devise_reference`, `prix_convertis`. Chaque écriture ajoute une ligne à `historique`,
création d'un point de vente ou d'une catégorie comprise.

Vues `prix_actuel` et `taux_en_vigueur` : la dernière ligne de chaque modèle et de chaque devise.

Dépôt de fichiers `modeles` : photos JPEG de 1 Mo au plus, privé, réservé à l'administrateur. Une
photo encore utilisée par un modèle ne peut pas être effacée.
