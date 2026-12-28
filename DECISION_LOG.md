# Journal de décisions

Le plus récent en haut. Une ligne par champ, deux au plus.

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
- **Statut** : Accepté par l'utilisateur le 2026-12-28, sous réserve de l'essai de charge
- **Contexte** : le cahier des charges impose un VPS KVM 1 (1 processeur, 4 Go) ; Supabase complet demande au moins 2 processeurs et 4 Go.
- **Décision** : Supabase auto-hébergé réduit aux services utiles, confirmé par un essai de charge à l'incrément 1.
- **Alternatives écartées** : Supabase hébergé (contraire au cahier des charges), serveur écrit sur mesure (droits, temps réel et fichiers à refaire).
- **Conséquences** : si l'essai échoue, passage au KVM 2 et budget à revoir avec le client.

## ADR-002 - Espace administrateur en Flutter web

- **Date** : 2026-12-28
- **Statut** : Accepté, plan validé
- **Contexte** : l'administrateur utilise un navigateur, le vendeur une application Android.
- **Décision** : une base de code Flutter, deux points d'entrée séparés.
- **Alternatives écartées** : site Next.js (deux langages, règles et modèles écrits deux fois).
- **Conséquences** : premier chargement web plus lourd ; notifications web à relier par un service worker écrit à la main.

## ADR-001 - Gestion d'état : Riverpod

- **Date** : 2026-12-28
- **Statut** : Accepté
- **Décision** : Riverpod, choix par défaut du skill.
- **Alternatives écartées** : Bloc (plus verbeux), Provider seul (moins sûr), GetX (couplage).
- **Impact** : technique.
