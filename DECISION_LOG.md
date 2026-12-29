# Journal de décisions

Le plus récent en haut. Une ligne par champ, deux au plus.

## ADR-035 - Pertes et valeur du stock

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-22
- **Décision** : un téléphone défectueux ou perdu est une perte tant qu'il garde ce statut, au coût de son arrivage ; les accessoires, à leur coût moyen du moment. Bénéfice net : bénéfice des ventes moins ces pertes, à leur date. Les ventes sous le coût sont listées à part, déjà comprises dans le bénéfice. Stock valorisé par boutique, au coût et au prix de vente.
- **Limite** : un coût inconnu est signalé, pas compté ; les accessoires manquants d'une réception ne comptent pas en perte.
- **Impact** : métier et financier.

## ADR-034 - Inventaire

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-21
- **Décision** : comptage sans les quantités attendues, gardé sur le téléphone jusqu'à l'envoi ; le serveur compare à son stock quand l'inventaire arrive. Manque : perte, vol, ou erreur de comptage (rien ne change). Surplus : le stock suit le comptage (téléphone déclaré perdu, ou accessoires) ou erreur. Un nouvel inventaire remplace les écarts non traités du précédent.
- **Alternatives écartées** : montrer l'attendu pendant le comptage (le vendeur recopierait) ; corriger le stock sans validation (contraire à F34).
- **Impact** : métier.

## ADR-033 - Retours et produits défectueux

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-20
- **Décision** : un retour porte sur un téléphone ; la vente reste lisible mais sort des analyses et ne s'annule plus. Le remboursement, de zéro au prix payé, sort de l'encaissé seulement s'il vient de l'argent des ventes, dès la déclaration. L'administrateur remet en stock ou passe en défectueux. Un produit déclaré défectueux (photo et commentaire) sort du stock sans validation.
- **Limite** : pas de retour d'accessoire (F32 ne parle que de scanner un téléphone).
- **Impact** : métier et financier.

## ADR-032 - Versements et solde dû

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-19
- **Décision** : le vendeur déclare par la file d'opérations (donc sans Internet), photo facultative ; seul un versement confirmé réduit le dû ; le dû est tenu dans la devise de sa boutique, depuis le début ; un versement en autre devise est converti au taux de sa date, à la confirmation, puis figé ; un refus demande un motif et rien ne s'efface.
- **Limite** : les remboursements (F43) sont déduits depuis l'Inc-20 (ADR-033). Les ventes d'un vendeur passé dans une boutique d'une autre devise sortent de son solde.
- **Impact** : métier et financier.

## ADR-031 - Tableau de bord et analyses

- **Date** : 2026-12-29
- **Statut** : Décidé pendant les Inc-17 et 18
- **Décision** : montants en devise de référence au taux du jour de chaque vente, jours comptés à l'heure de Paris, semaine du lundi ; valeur du stock au coût d'achat frais compris ; une barre par jour, par mois au-delà de deux mois ; pages relues toutes les 30 secondes ; graphiques sans bibliothèque.
- **Limite** : un total dont un taux ou un coût manque est annoncé incomplet.
- **Impact** : métier.

## ADR-030 - Aucun vide entre les blocs d'une page

- **Date** : 2026-12-29
- **Statut** : Accepté, demandé par l'utilisateur ; remplace ADR-025 sur la colonne de droite
- **Décision** : le formulaire de création passe au-dessus de sa liste, sur toute la largeur ; des
  blocs côte à côte finissent à la même hauteur et le dernier de chaque colonne prend la place qui
  reste ; un bloc renvoyé à la ligne occupe toute la largeur (`Colonnes`, `Colonne`, `Rangee`) ;
  le titre d'une page reste seul sur la première ligne, ses réglages dessous.
- **Alternatives écartées** : colonne de formulaire à droite et grilles alignées en haut (trous sous
  les blocs courts) ; mise en colonnes automatique du CSS (bas toujours inégaux).
- **Impact** : interface du site.

## ADR-029 - Stock et alerte de stock faible

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-16
- **Contexte** : F29, F30 et F31.
- **Décision** : un seuil par modèle, appliqué à chaque boutique qui a déjà reçu ce modèle ; l'alerte part quand la quantité est strictement en dessous. L'administrateur la voit sur le tableau de bord et la page « Stock » ; le vendeur voit la sienne dans l'application, calculée sur le téléphone, donc juste sans Internet. Chaque changement de statut d'un téléphone est daté dans `statut_telephone`.
- **Limite** : pas de notification poussée avant l'Inc-25. La marchandise en transit n'est pas déduite de l'alerte.
- **Alternatives écartées** : un seuil par modèle et par boutique (non demandé) ; un seuil sur le total des boutiques (une boutique vide passerait inaperçue).
- **Impact** : métier.

## ADR-028 - Double vente et douchette

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-15
- **Contexte** : F49 et F28.
- **Décision** : la première vente arrivée est retenue ; l'autre attend sur la page « Ventes ». L'administrateur la classe, l'enregistre avec le téléphone réellement remis, ou la retient à la place de la première, qui est alors annulée. Une douchette est lue comme un clavier sur les écrans de scan.
- **Limite** : la première vente ne se remplace pas si elle contient d'autres articles.
- **Alternatives écartées** : annuler un seul article d'une vente (tous les calculs devraient le filtrer) ; un module Bluetooth pour la douchette (le mode clavier suffit).
- **Impact** : métier, financier.

## ADR-027 - Prix négocié

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-14
- **Contexte** : F27.
- **Décision** : la vente garde le prix payé, le prix affiché et le motif. Le serveur ne la refuse jamais pour son prix. L'administrateur répond une fois, confirmé ou contesté, avec un message facultatif que le vendeur lit dans « Mes ventes ». Un prix contesté ne change ni la vente ni ce que le vendeur doit : le montant payé.
- **Motif** : demandé par l'application, jamais exigé par le serveur.
- **Impact** : métier, financier.

## ADR-026 - Panier, paiement et annulation

- **Date** : 2026-12-29
- **Statut** : Décidé pendant l'Inc-13
- **Contexte** : F23, F24 et F26.
- **Décision** : une vente porte plusieurs lignes et un moyen de paiement. Annulée, elle reste en base avec son motif, rend le stock et ne compte plus : tout calcul d'argent ou de bénéfice écarte `annulee_le`. Le délai, 30 minutes, se règle sur la page « Ventes ».
- **Délai** : mesuré entre deux heures du même téléphone, pour qu'une annulation faite sans Internet reste valable.
- **Limite** : un vendeur qui recule l'horloge peut annuler trop tard. L'historique garde l'heure d'arrivée de l'annulation.
- **Alternatives écartées** : juger à l'heure d'arrivée (refuserait les annulations faites sans Internet).
- **Impact** : métier, financier.

## ADR-025 - Éléments compacts sur les grands écrans

- **Date** : 2026-12-29
- **Statut** : Demandé par l'utilisateur
- **Décision** : la page garde toute la largeur (ADR-017), ses éléments non : listes en cases compactes de 20 rem au moins, formulaire de création dans une colonne à droite, fiches sur deux colonnes, champs et boutons de 36 px (40 sur téléphone), boutons à la largeur de leur texte sur ordinateur, écart visible dans le menu.
- **Alternatives écartées** : borner la largeur de la page (zone vide à droite, déjà refusée).
- **Impact** : visuel.

## ADR-024 - Vente et bénéfice figé

- **Date** : 2026-12-29
- **Statut** : Accepté
- **Contexte** : F21, F22, F25, F37 et F55.
- **Décision** : le serveur calcule le bénéfice à l'arrivée de la vente et ne le recalcule jamais, même si les coûts de l'envoi sont corrigés ensuite. Un téléphone garde le coût de son arrivage ; un accessoire prend le coût moyen des arrivages encore en stock, les plus récents étant supposés vendus en dernier. Sans taux, la vente passe et son bénéfice attend le taux.
- **Prix** : celui affiché au vendeur est retenu ; s'il a changé entre-temps, la page « Ventes » montre les deux. Un modèle sans prix ne se vend pas dans l'application.
- **Refus** : une vente hors ligne refusée par le serveur garde son motif et son montant, visibles par l'administrateur.
- **Alternatives écartées** : recalculer le passé après chaque correction (contraire à F37) ; calculer le bénéfice sur le téléphone (le coût y serait visible).
- **Impact** : métier, financier.

## ADR-023 - Écarts de réception et produits signalés

- **Date** : 2026-12-29
- **Statut** : Accepté
- **Contexte** : F18 et F19.
- **Décision** : le vendeur clôture après avoir vu les écarts ; le rapport est gardé dans l'historique. Un téléphone manquant reste en transit jusqu'à ce que l'administrateur le déclare perdu ou rouvre la réception. Un code inconnu se signale avec une photo obligatoire ; l'administrateur le rattache à un modèle, complète l'envoi avec son coût, ou le classe.
- **Dépendance** : `image_picker`, l'appareil photo du téléphone et la réduction de l'image.
- **Alternatives écartées** : passer les manquants en perte à la clôture (la décision revient à l'administrateur) ; bloquer la clôture tant qu'un signalement attend.
- **Impact** : métier.

## ADR-022 - Réception par scan et IMEI

- **Date** : 2026-12-28
- **Statut** : Accepté
- **Contexte** : F16, F17 et F56.
- **Décision** : une étiquette connue suffit ; une étiquette préparée à l'avance prend le modèle choisi ou celui de la boîte scannée. Un surplus d'un modèle de l'envoi est accepté, un modèle absent de l'envoi est refusé jusqu'à Inc-11. L'IMEI a sa table, deux au plus par téléphone, clé de contrôle vérifiée, et n'est jamais demandé.
- **Dépendance** : `mobile_scanner`, lecture sur le téléphone, sans Internet ; ajoute la permission caméra.
- **Alternatives écartées** : IMEI en colonnes de `unite` (unicité difficile entre deux colonnes) ; bloquer le surplus (l'écart serait caché).
- **Impact** : métier.

## ADR-021 - Travail sans Internet

- **Date** : 2026-12-28
- **Statut** : Accepté
- **Contexte** : F48 et F55.
- **Décision** : chaque geste est écrit dans une base SQLite du téléphone avec un identifiant unique, puis envoyé par une seule fonction, `synchroniser`, qui rend aussi l'état à jour. Une opération connue n'est pas rejouée. Un refus est gardé des deux côtés, sans bloquer les suivantes.
- **Dépendances** : `sqflite`, `uuid` ; `sqflite_common_ffi` pour les tests.
- **Alternatives écartées** : Drift (génération de code pour deux tables), `connectivity_plus` (un réseau présent ne dit pas si le serveur répond ; un essai toutes les 15 s suffit), envoi en arrière-plan (inutile tant que l'application s'ouvre chaque jour).
- **Conséquences** : rien ne part quand l'application est fermée ; les gestes attendent la prochaine ouverture par le même vendeur sur ce téléphone.
- **Impact** : technique, fort.

## ADR-020 - Étiquettes et scan au départ

- **Date** : 2026-12-28
- **Statut** : Décidé pendant l'Inc-8
- **Contexte** : F54 et F15, sans connaître encore le papier acheté par le client.
- **Décision** : un code tiré au hasard par téléphone, `PL` et 8 caractères sans I, L, O ni U. Un accessoire garde le code de sa boîte, ou en reçoit un interne. Trois papiers proposés, en QR code ou en code-barres. Une étiquette préparée à l'avance reçoit son modèle au premier scan. Un envoi peut partir sans que tous ses téléphones soient scannés : l'écart se règle à la réception.
- **Dépendances** : `jspdf` (PDF aux mesures exactes), `bwip-js` (dessin des codes), `zxing-wasm` (lecture par la caméra, servie par le site).
- **Alternatives écartées** : numéros qui se suivent (devinables, faciles à confondre) ; impression par le navigateur (marges qui décalent les étiquettes) ; `BarcodeDetector` seul (absent de plusieurs navigateurs).
- **Impact** : fonctionnel.

## ADR-019 - Envois et coûts privés

- **Date** : 2026-12-28
- **Statut** : Décidé pendant l'Inc-7
- **Contexte** : F10 et F15, avec des achats et des frais dans plusieurs devises.
- **Décision** : coûts dans trois tables à part, fermées aux vendeurs. Frais répartis selon la valeur d'achat. Le jour de l'arrivage est celui du départ : les taux y sont conservés, et un taux absent bloque le départ.
- **Après le départ** : les coûts se corrigent, aux taux conservés ; le contenu ne change plus. Chaque correction reste dans l'historique.
- **Alternatives écartées** : répartir les frais par pièce (un câble paierait autant qu'un téléphone) ; convertir au taux du jour de lecture (un coût passé changerait tout seul).
- **Conséquences** : un vendeur peut lire les envois partis vers sa boutique, sans leurs coûts. Le type de suivi d'un modèle ne change plus après son premier envoi.
- **Impact** : métier et sécurité, fort.

## ADR-018 - Prix et taux de change

- **Date** : 2026-12-28
- **Statut** : Accepté
- **Contexte** : F11 à F14, avec cinq devises et une devise de référence modifiable.
- **Décision** : chaque taux dit ce que vaut 1 euro, et une conversion passe par l'euro ; changer la devise de référence ne demande donc aucune ressaisie. Prix et taux s'ajoutent sans se modifier. Un taux absent donne "Taux à saisir", jamais un montant. Les deux francs CFA partent à 655,957, leur parité fixe. Dates affichées à l'heure de Paris.
- **Alternatives écartées** : un taux par paire de devises (dix à tenir à jour) ; des taux pris sur Internet (le cahier des charges demande une saisie).
- **Impact** : métier. Les vendeurs ne lisent pas encore les prix : l'accès s'ouvrira avec la vente (Inc-12).

## ADR-017 - Mise en page du site

- **Date** : 2026-12-28
- **Statut** : Demandé par l'utilisateur
- **Décision** : profil et déconnexion en haut à droite ; pages sur toute la largeur, sans zone vide : cartes qui se partagent la ligne, formulaire de création dessous, sur une ligne. Thème clair par défaut, thème sombre par un bouton, choix gardé dans un cookie.
- **Alternatives écartées** : suivre le thème de Windows (écran noir sans l'avoir choisi).
- **Impact** : visuel.

## ADR-016 - Images du serveur prises sur ghcr.io

- **Date** : 2026-12-28
- **Statut** : Décidé après un échec de la CI
- **Contexte** : le registre `public.ecr.aws` a refusé un téléchargement, « Data limit exceeded », avant tout test.
- **Décision** : images Supabase prises sur `ghcr.io`, mêmes versions et mêmes empreintes vérifiées pour les cinq.
- **Alternatives écartées** : Docker Hub (la version de PostgREST y manque) ; relancer à la main à chaque refus.
- **Impact** : technique, réversible.

## ADR-015 - Catalogue

- **Date** : 2026-12-28
- **Statut** : Décidé pendant l'Inc-5
- **Décision** : deux niveaux de catégories. Un code-barres désigne un seul modèle. Le modèle et ses codes s'enregistrent ensemble ou pas du tout, et l'historique garde la fiche d'avant.
- **Photos** : réduites à 1024 pixels par le navigateur, rangées dans un dépôt privé, servies par le site avec les droits du compte.
- **Alternatives écartées** : photos publiques (visibles par toute personne qui a l'adresse) ; envoi de la photo d'origine (plusieurs Mo pour les vendeurs).
- **Conséquences** : un vendeur ne lit pas encore le catalogue ; ses droits s'ouvriront avec l'incrément qui en a besoin.
- **Impact** : fonctionnel.

## ADR-014 - Comptes vendeurs

- **Date** : 2026-12-28
- **Statut** : Décidé pendant l'Inc-4
- **Décision** : mot de passe provisoire tiré au hasard par le site et affiché une seule fois. Tant qu'il n'est pas changé, la base n'ouvre aucune donnée. Désactiver ferme les sessions et bloque la connexion ; réactiver est possible, pour corriger une erreur.
- **Alternatives écartées** : mot de passe choisi par l'administrateur (souvent faible et réutilisé) ; changement contrôlé par le téléphone seul (contournable).
- **Conséquences** : le site a besoin de `SERVICE_ROLE_KEY`, côté serveur seulement, pour créer un compte et changer un mot de passe. Tout le reste passe par des fonctions de la base qui revérifient l'administrateur.
- **Impact** : sécurité, fort.

## ADR-013 - Tout sur main, commits par l'utilisateur

- **Date** : 2026-12-28
- **Statut** : Décidé par l'utilisateur
- **Décision** : travail directement sur `main`, sans pull request ; l'utilisateur commite et pousse, la CI démarre à chaque push. Le déploiement automatique s'ajoute à l'Inc-27, avec le vrai serveur.
- **Conséquences** : la CI passe après l'arrivée sur `main` ; chaque lot est donc vérifié en local avant d'être remis.
- **Impact** : organisation.

## ADR-012 - Interface sans violet

- **Date** : 2026-12-28
- **Statut** : Décidé par l'utilisateur ; remplace les couleurs de l'ADR-008
- **Décision** : aucun violet, en clair comme en sombre ; noir, blanc et gris, le logo restant seul en couleur.
- **Impact** : visuel.

## ADR-011 - Connexion et sessions

- **Date** : 2026-12-28
- **Statut** : Décidé par Claude après revue de sécurité
- **Décision** : rôle et état du compte dans la table `profil`, relus à chaque page et par chaque règle RLS ; un compte ne se supprime pas, il se désactive. Session fermée après 30 jours sans utilisation. Cookies illisibles en JavaScript sur le web, stockage chiffré sur Android. Numéro exigé avec l'indicatif du pays.
- **Alternatives écartées** : rôle dans le jeton (un compte désactivé garderait ses droits jusqu'à une heure).
- **Conséquences** : 30 essais de connexion d'affilée par adresse IP. Tous les visiteurs du site partagent encore la même adresse vue du serveur : à corriger à l'Inc-27, voir `docs/architecture.md`.
- **Impact** : sécurité, fort.

## ADR-010 - Espace administrateur en Next.js

- **Date** : 2026-12-28
- **Statut** : Décidé par l'utilisateur, habitué à Next.js
- **Décision** : site Next.js 16, TypeScript et Tailwind dans `admin/`, comme son projet précédent. L'application vendeur reste en Flutter, sans version web.
- **Alternatives écartées** : Flutter web (un seul langage, mais premier chargement lourd et outil moins connu de l'utilisateur).
- **Conséquences** : deux langages ; les règles métier et les droits restent dans Postgres pour ne pas être écrits deux fois. Un processus Node de plus sur le serveur, à mesurer.
- **Impact** : visuel et maintenance, mémoire du serveur.

## ADR-009 - Serveur allégé et droits fermés par défaut

- **Date** : 2026-12-28
- **Statut** : Décidé par Claude ; l'offre KVM 1 reste sous réserve de l'essai de charge
- **Décision** : Postgres, GoTrue, PostgREST, Realtime, Storage et Caddy, versions figées, sans les autres services Supabase. Aucun droit par défaut dans `public` : chaque migration ouvre les siens.
- **Conséquences** : une table oubliée reste fermée au lieu d'être exposée.
- **Impact** : sécurité et coût du serveur.

## ADR-008 - Identité Playland

- **Date** : 2026-12-28
- **Statut** : Décidé par l'utilisateur (nom et logo) ; police choisie par Claude
- **Décision** : couleurs tirées du logo, violet pour les actions, magenta en accent ; police Manrope embarquée, licence libre OFL.
- **Conséquences** : le violet, écarté par défaut par la règle 13, est ici la charte du client.
- **Impact** : visuel ; l'identifiant Android devient irréversible à la publication.

## ADR-007 - Dépôt et push

- **Date** : 2026-12-28
- **Statut** : Décidé par l'utilisateur
- **Décision** : dépôt `adimistride-stack/playland` ; Claude commite en local, l'utilisateur pousse, seul.
- **Conséquences** : la CI et les pull requests n'avancent qu'après un push ; tous les contrôles passent d'abord en local.
- **Impact** : organisation.

## ADR-006 - Prix de vente et devises

- **Date** : 2026-12-28
- **Statut** : Accepté par l'utilisateur
- **Contexte** : F11, F12 et F43, avec des boutiques qui peuvent avoir des devises différentes.
- **Décision** : un seul prix par modèle, converti au taux en vigueur dans la devise du point de vente.
- **Alternatives écartées** : un prix par boutique (ajout au cahier des charges).
- **Impact** : métier.

## ADR-005 - Version de Flutter

- **Date** : 2026-12-28
- **Statut** : Accepté, plan validé
- **Contexte** : la machine a Flutter 3.41.7 ; la version stable est 3.50.4. Riverpod 3.5.0 et go_router 18.2.1 demandent Dart 3.12, la machine a Dart 3.11.5.
- **Décision** : installer Flutter 3.50.4 dans un dossier réservé au projet, sans toucher au SDK global.
- **Alternatives écartées** : `flutter upgrade` global (peut casser d'autres projets), anciennes versions des paquets.
- **Impact** : technique, réversible.

## ADR-004 - Protection du prix d'achat

- **Date** : 2026-12-28
- **Statut** : Accepté
- **Contexte** : F10, F37 et l'encadré "Protection du prix d'achat".
- **Décision** : coûts et bénéfices dans des tables séparées, sans aucun droit pour un vendeur ; écritures par fonctions Postgres.
- **Alternatives écartées** : masquer des colonnes à l'écran ou dans l'API (une erreur suffit à les exposer).
- **Impact** : sécurité, fort.

## ADR-003 - Serveur

- **Date** : 2026-12-28
- **Statut** : Accepté par l'utilisateur le 2026-12-28, essai local favorable
- **Contexte** : le cahier des charges impose un VPS KVM 1 (1 processeur, 4 Go) ; Supabase complet demande au moins 2 processeurs et 4 Go.
- **Décision** : Supabase auto-hébergé réduit aux services utiles, confirmé par un essai de charge à l'incrément 1.
- **Alternatives écartées** : Supabase hébergé (contraire au cahier des charges), serveur écrit sur mesure (droits, temps réel et fichiers à refaire).
- **Essai local du 2026-12-28**, 20 vendeurs et 1 administrateur, sans l'espace Next.js : avec 1 processeur et 3 Go, seuils respectés, 899 Mo au plus ; avec un demi-processeur, aucune erreur, 904 Mo, deux seuils dépassés de peu (vente 572 ms pour 500, 21 connexions simultanées 5,01 s pour 5).
- **Conséquences** : le KVM 1 est retenu, à confirmer par le même essai sur le vrai serveur ; sinon KVM 2 et budget à revoir avec le client.

## ADR-002 - Espace administrateur en Flutter web

- **Date** : 2026-12-28
- **Statut** : Remplacé par ADR-010

## ADR-001 - Gestion d'état : Riverpod

- **Date** : 2026-12-28
- **Statut** : Accepté
- **Décision** : Riverpod, choix par défaut du skill.
- **Alternatives écartées** : Bloc (plus verbeux), Provider seul (moins sûr), GetX (couplage).
- **Impact** : technique.

## ADR-036 - Connexion par e-mail seul

- **Contexte** : demande du client du projet le 2026-12-29 ; remplace « téléphone ou e-mail » de F01.
- **Décision** : le site, l'application et la création d'un vendeur ne prennent que l'e-mail, désormais obligatoire.
- **Conséquences** : un compte sans e-mail ne peut plus se connecter. Le serveur accepte encore le numéro, sans écran pour le saisir.

## ADR-037 - Mot de passe de 8 caractères au moins

- **Contexte** : demande du client du projet le 2026-12-29, qui veut des mots de passe plus courts.
- **Décision** : minimum abaissé de 10 à 8, sur le serveur et dans l'application.
- **Conséquences** : mots de passe plus faciles à deviner ; la limite d'essais de connexion par adresse reste la même.

## ADR-038 - Rentabilité en pourcentage

- **Contexte** : demande du client (message audio du 2026-12-29) : un article à 10 000 revendu 15 000 (50 %) est plus rentable qu'un article à 100 000 revendu 120 000 (20 %).
- **Décision** : « Produits les plus rentables » classe par bénéfice divisé par le coût d'achat ; le montant reste affiché.
- **Conséquences** : un produit dont un coût ou un taux manque n'a pas de pourcentage et se range à la fin.

## ADR-039 - Une couleur d'accent bleu pétrole

- **Contexte** : le client aime la disposition et demande un peu plus de couleurs, plus chic, sans remplir (message audio du 2026-12-29).
- **Décision** : bleu pétrole (#0f5e6b, clair en mode sombre) pour les boutons, les titres, les icônes et la page active ; fonds inchangés, toujours aucun violet. Complète la palette noir, blanc et gris.

## ADR-040 - Fiche par téléphone d'occasion

- **Contexte** : le client note batterie, état et remarque pour chaque iPhone dans son Excel.
- **Décision** : table `fiche_telephone`, saisie par l'administrateur depuis la recherche du stock ; le vendeur reçoit la batterie et l'état, jamais la remarque, qui peut parler de prix.

## ADR-041 - Ajouter un appareil qu'on a en main, sans préparer d'envoi

- **Contexte** : demande de l'utilisateur (2026-12-29) : celui qui tient les appareils les met au stock, par scan, à la main ou depuis son Excel ; l'administrateur en Europe, le vendeur au Cameroun. Les envois restent, saisis à la main.
- **Décision** : fonction `ajouter_appareils` qui crée un arrivage « AJOUT » déjà reçu. Le vendeur n'ajoute que dans sa boutique, sans prix d'achat, prix de vente ni remarque. Lecture du .xlsx avec `read-excel-file`, ou collage des cellules.
- **Conséquences** : l'ajout du vendeur demande la connexion ; les prix d'achat d'un Excel ne sont pas lus ; un appareil sans prix d'achat n'a pas de bénéfice.

## ADR-042 - Menu dans l'ordre d'utilisation

- **Contexte** : l'utilisateur ne savait pas par où commencer.
- **Décision** : menu en quatre groupes numérotés (préparer, remplir le stock, vendre, contrôler) et bloc « Par où commencer » sur le tableau de bord tant qu'une étape manque.

## ADR-043 - La maquette du client devient la référence visuelle

- **Contexte** : le 2026-12-29, l'utilisateur fournit 14 planches et demande de les suivre pour le site et l'application (couleurs, graphiques, disposition, parcours).
- **Décision** : refonte par lots R1 à R7 (`docs/refonte.md`). Une fonction absente ne s'affiche pas. Les courbes sont dessinées en SVG sans bibliothèque. La maquette l'emporte sur ADR-025, 030, 039 et 042.
- **Conséquences** : la connexion par e-mail seul (ADR-036) reste tant que l'utilisateur ne tranche pas autrement ; les numéros de vente, de retour et de versement de la maquette n'existent pas encore.
- **Exception** : la carte du jour de l'application garde le dégradé et les anneaux de la planche 02.

## ADR-044 - Deux réponses de l'utilisateur sur la maquette

- **Contexte** : 2026-12-29, écarts entre la maquette et l'existant.
- **Décision** : connexion par e-mail seul confirmée (ADR-036), malgré les planches 02 et 13 ; délai d'annulation d'une vente à 15 minutes au lieu de 30.

## 2026-12-29 : suppression d'une boutique ou d'un article

Accord de l'utilisateur. Jamais utilisé : supprimé. Déjà utilisé : retiré des listes (`retire_le`), l'historique reste juste. Refusé tant qu'il reste du stock, un envoi en cours ou un vendeur actif. Les notifications lues sont retenues par navigateur.

## 2026-12-29 : écran « Ajouter un article » et prix par appareil

- **Contexte** : le prix d'un appareil dépend de son état (demande de l'utilisateur). Le cahier (F11) prévoit un prix de vente par modèle.
- **Décision** : chaque téléphone a son état, son prix d'achat et son prix de vente, prérempli avec celui du modèle ; les accessoires gardent un prix par modèle. Un seul écran (scan ou saisie, prix, stock en boutique ou en envoi) remplace « Nouveau modèle » et « Stock de départ ». Le vendeur ne voit que le prix de vente.
- **Statut** : codé. Table `prix_unite`, `ajouter_appareils` (frais et envoi), écran `/stock/ajouter`. `/catalogue/nouveau` ne sert plus qu'au produit inconnu à ajouter à un envoi.

## 2026-12-29 : en développement, l'application cherche le PC sur le réseau

- Statut : codé, pas encore essayé en partage de connexion.
- L'adresse compilée reste essayée en premier ; si elle ne répond pas, les adresses voisines du téléphone sont sondées sur le port du serveur (`lib/core/reseau_local.dart`).
- Actif seulement pour une adresse privée en HTTP : sans effet en production.
- Le PC écoute sur toutes ses cartes (`serveur/ouvrir-reseau.ps1`, relais vers le port 8431 pour ne pas gêner celui de WSL), donc aussi sur un Wi-Fi public : à réserver au développement.
