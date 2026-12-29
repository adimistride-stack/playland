# Modèle de données

Une ligne par table, ajoutée par l'incrément qui la crée. Le détail est dans `supabase/migrations/`.

| Table | Contenu | Lecture | Écriture |
|---|---|---|---|
| `devise` | les cinq devises et leur nombre de décimales | compte actif | migration seulement |
| `profil` | rôle, nom, état, point de vente et mot de passe provisoire d'un compte de `auth.users` | son propre profil ; tous pour l'administrateur | fonctions de la base |
| `point_de_vente` | nom unique, ville, pays, devise locale | administrateur ; le sien pour un vendeur | administrateur, création seulement |
| `categorie` | nom et catégorie principale, deux niveaux au plus (F07) | administrateur | administrateur, création seulement |
| `modele` | marque, nom, catégorie, type de suivi, description, photo (F08, F09), seuil d'alerte (F31) | administrateur | `enregistrer_modele`, `choisir_seuil` |
| `code_barres` | codes de boîte d'un modèle, chacun unique | administrateur | `enregistrer_modele` |
| `prix_vente` | prix d'un modèle, devise, date de début, auteur (F11, F13) ; le dernier est en vigueur | administrateur | `fixer_prix`, ajout seulement |
| `taux_change` | ce que vaut 1 euro dans une devise, date de début, auteur (F14) | administrateur | `fixer_taux`, ajout seulement |
| `reglage` | une seule ligne : la devise de référence des bénéfices | administrateur | `choisir_devise_reference` |
| `envoi` | référence, point de vente, date, statut, heure de clôture (F15, F19) | administrateur ; pour un vendeur, ceux partis vers sa boutique | `enregistrer_envoi`, `faire_partir`, `synchroniser`, `rouvrir_reception` |
| `ligne_envoi` | un modèle, sa quantité, et les accessoires reçus, une fois par envoi | comme `envoi` | `enregistrer_envoi`, `synchroniser`, `traiter_signalement` |
| `cout_ligne` | prix d'achat unitaire et devise d'une ligne (F10) | administrateur | `enregistrer_envoi`, `corriger_couts` |
| `cout_frais` | transport, douane et autres frais d'un envoi | administrateur | `enregistrer_envoi`, `corriger_couts` |
| `cout_taux` | taux conservés au départ d'un envoi | administrateur | `faire_partir`, `corriger_couts` |
| `planche` | étiquettes préparées ensemble, pour un envoi ou à l'avance (F54) | administrateur | `preparer_etiquettes`, `preparer_etiquettes_libres` |
| `etiquette` | code unique d'un téléphone ; sans modèle si préparée à l'avance | administrateur | comme `planche` |
| `unite` | un téléphone réel, créé à son premier scan, son statut et sa date de réception | administrateur | `scanner_depart`, `retirer_du_depart`, `synchroniser`, `declarer_manquant`, `ajouter_appareils` |
| `fiche_telephone` | batterie, état et remarque d'un téléphone d'occasion ; le vendeur reçoit batterie et état par son stock | administrateur | administrateur |
| `statut_telephone` | chaque statut pris par un téléphone et sa date (F29) | administrateur | déclencheur de la base, ajout seulement |
| `imei` | un IMEI et son téléphone, deux au plus par téléphone (F56) | administrateur | `synchroniser` |
| `stock_accessoire` | quantité d'un accessoire dans un point de vente | administrateur | `synchroniser` |
| `signalement` | code inconnu, commentaire et réponse de l'administrateur (F18) ; la photo porte son identifiant | administrateur | `synchroniser`, `traiter_signalement` |
| `vente` | point de vente, vendeur, devise, paiement, heure du téléphone et d'arrivée, annulation et motif (F24 à F26) | administrateur ; les siennes récentes pour un vendeur, par `synchroniser` | `synchroniser`, `traiter_vente_refusee` |
| `ligne_vente` | modèle, téléphone ou quantité, prix payé, prix du catalogue ; prix affiché, motif et réponse si négocié (F27) | administrateur ; comme `vente` | `synchroniser`, `repondre_prix` |
| `cout_vente` | coût et bénéfice d'une ligne, figés (F37) ; absents tant qu'un taux manque | administrateur | fonctions et déclencheurs de la base, ajout seulement |
| `versement` | montant, devise, date, moyen, photo ou non ; montant compté dans la devise due, confirmation ou refus motivé (F44, F45) | administrateur ; les siens pour un vendeur, par `synchroniser` | `synchroniser`, `traiter_versement` |
| `retour` | téléphone rapporté : motif, montant remboursé, par le vendeur ou non, décision (F32) | administrateur | `synchroniser`, `traiter_retour` |
| `defaut` | produit défectueux : modèle, téléphone ou quantité, commentaire, coût d'accessoire ; la photo porte son identifiant (F33) | administrateur | `synchroniser` |
| `inventaire` | comptage d'un vendeur : pièces attendues et comptées (F34) | administrateur | `synchroniser` |
| `ligne_inventaire` | un écart et sa décision : perte, vol, erreur, corrigé ou remplacé | administrateur | `synchroniser`, `decider_ecart` |
| `operation` | geste d'un vendeur : heure du téléphone, heure d'arrivée, décalage, refus (F55) | administrateur | `synchroniser`, ajout seulement |
| `historique` | qui a fait quoi, sur quoi, quand, et la fiche d'avant une modification (F47) | administrateur | fonctions et déclencheurs de la base, ajout seulement |

Fonctions réservées à l'administrateur : `lister_vendeurs`, `creer_vendeur`, `activer_vendeur`,
`imposer_changement_mot_de_passe`, `enregistrer_modele`, `fixer_prix`, `fixer_taux`,
`choisir_devise_reference`, `prix_convertis`, `enregistrer_envoi`, `faire_partir`, `corriger_couts`,
`couts_envoi`, `preparer_etiquettes`, `preparer_etiquettes_libres`, `code_accessoire`,
`scanner_depart`, `retirer_du_depart`, `rouvrir_reception`, `declarer_manquant`,
`traiter_signalement`, `choisir_seuil`, `consulter_stock` (le stock par modèle et par boutique) et
`chercher_telephone` (par code ou IMEI, avec ses statuts), `analyser` (ventes et invendus d'une
période), `valeur_stock`,
`retours`, `inventaires`, `traiter_retour`, `decider_ecart`, `suivre_pertes` (pertes, ventes à perte
et valeur du stock par boutique), `comptes_vendeurs` (encaissé et confirmé par vendeur) et
`traiter_versement`. Chaque écriture ajoute une ligne à `historique`,
création d'un point de vente ou d'une catégorie comprise.

Suppressions, réservées à l'administrateur : `supprimer_point_de_vente`, `supprimer_modele` et
`supprimer_categorie`. Ce qui n'a jamais servi est effacé ; ce qui a un historique reçoit la date
`retire_le` et quitte les listes. Refus tant qu'il reste du stock, un envoi en cours, un vendeur actif
ou, pour une catégorie, un modèle ou une sous-catégorie.

Fonction réservée au vendeur : `synchroniser`. Elle applique ses opérations dans l'ordre et rend les
envois attendus, le stock de sa boutique, prix de vente compris, et son compte (encaissé, versé,
reste dû), sans aucun coût.

Vues `prix_actuel` et `taux_en_vigueur` : la dernière ligne de chaque modèle et de chaque devise.
Vue `etiquette_imprimable` : le code d'une étiquette et le nom à imprimer.

`couts_envoi` répartit les frais selon la valeur d'achat, dans la devise de référence. Elle ne rend
aucun montant si un taux manque.

Dépôt de fichiers `modeles` : photos JPEG de 1 Mo au plus, privé, lu par tout compte actif, écrit par
l'administrateur. Dépôt `signalements` : mêmes limites, écrit par les vendeurs, lu par
l'administrateur. Dépôts `recus` (photo d'un reçu de versement) et `defauts` (photo d'un défaut) : comme `signalements`. Une photo du catalogue encore utilisée par un modèle ne peut pas être effacée.

## Prix par appareil

`prix_unite` (code, montant, devise) : prix de vente propre à un téléphone, réservé à l'administrateur. Sans ligne, le prix du modèle s'applique. Le vendeur le reçoit dans `prix_telephones` avec son stock.
