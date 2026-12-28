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
| `envoi` | référence, point de vente, date, statut (F15) | administrateur ; pour un vendeur, ceux partis vers sa boutique | `enregistrer_envoi`, `faire_partir` |
| `ligne_envoi` | un modèle, sa quantité, et les accessoires reçus, une fois par envoi | comme `envoi` | `enregistrer_envoi` |
| `cout_ligne` | prix d'achat unitaire et devise d'une ligne (F10) | administrateur | `enregistrer_envoi`, `corriger_couts` |
| `cout_frais` | transport, douane et autres frais d'un envoi | administrateur | `enregistrer_envoi`, `corriger_couts` |
| `cout_taux` | taux conservés au départ d'un envoi | administrateur | `faire_partir`, `corriger_couts` |
| `planche` | étiquettes préparées ensemble, pour un envoi ou à l'avance (F54) | administrateur | `preparer_etiquettes`, `preparer_etiquettes_libres` |
| `etiquette` | code unique d'un téléphone ; sans modèle si préparée à l'avance | administrateur | comme `planche` |
| `unite` | un téléphone réel, créé à son premier scan, et son statut | administrateur | `scanner_depart`, `retirer_du_depart`, `synchroniser` |
| `imei` | un IMEI et son téléphone, deux au plus par téléphone (F56) | administrateur | `synchroniser` |
| `stock_accessoire` | quantité d'un accessoire dans un point de vente | administrateur | `synchroniser` |
| `operation` | geste d'un vendeur : heure du téléphone, heure d'arrivée, décalage, refus (F55) | administrateur | `synchroniser`, ajout seulement |
| `historique` | qui a fait quoi, sur quoi, quand, et la fiche d'avant une modification (F47) | administrateur | fonctions et déclencheurs de la base, ajout seulement |

Fonctions réservées à l'administrateur : `lister_vendeurs`, `creer_vendeur`, `activer_vendeur`,
`imposer_changement_mot_de_passe`, `enregistrer_modele`, `fixer_prix`, `fixer_taux`,
`choisir_devise_reference`, `prix_convertis`, `enregistrer_envoi`, `faire_partir`, `corriger_couts`,
`couts_envoi`, `preparer_etiquettes`, `preparer_etiquettes_libres`, `code_accessoire`,
`scanner_depart`, `retirer_du_depart`. Chaque écriture ajoute une ligne à `historique`,
création d'un point de vente ou d'une catégorie comprise.

Fonction réservée au vendeur : `synchroniser`. Elle applique ses opérations dans l'ordre et rend les
envois attendus dans sa boutique, sans aucun coût.

Vues `prix_actuel` et `taux_en_vigueur` : la dernière ligne de chaque modèle et de chaque devise.
Vue `etiquette_imprimable` : le code d'une étiquette et le nom à imprimer.

`couts_envoi` répartit les frais selon la valeur d'achat, dans la devise de référence. Elle ne rend
aucun montant si un taux manque.

Dépôt de fichiers `modeles` : photos JPEG de 1 Mo au plus, privé, réservé à l'administrateur. Une
photo encore utilisée par un modèle ne peut pas être effacée.
