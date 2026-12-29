# Plan de réalisation - Playland

Source : cahier des charges v1.2 du 28 décembre 2026 (53 fonctionnalités : F01 à F50, F54 à F56).
Statut : validé le 28 décembre 2026.

## Profil du projet

STANDARD : deux rôles, pas de paiement intégré, un seul client. Deux sujets reçoivent en plus une
revue `expert` : la protection du prix d'achat et la synchronisation hors ligne.

## Compréhension du besoin

Le client, en Europe, fait vendre des téléphones et accessoires par des vendeurs en Afrique. Il
perd la trace de la marchandise une fois remise au vendeur. L'application lui montre chaque vente,
le stock exact et le bénéfice réel, sans que le vendeur puisse connaître le prix d'achat.

| Espace | Utilisateur | Support |
|---|---|---|
| Administrateur | le client, en Europe | site web installable, sur ordinateur, Android et iPhone |
| Vendeur | un ou plusieurs, en Afrique | application Android, utilisable sans Internet |

Hors périmètre : achats et import depuis la Chine, caisse fiscale, comptabilité, vente en ligne,
application iPhone pour les vendeurs, caméra de surveillance.

Trois règles commandent la conception :

1. Prix d'achat et bénéfices ne quittent jamais le serveur vers un compte vendeur.
2. Une vente n'est jamais bloquée par le réseau ni par un prix négocié.
3. Rien ne se supprime : on corrige, et la correction reste visible.

## Hypothèses (à contredire si elles sont fausses)

| Sujet | Le cahier des charges dit | Hypothèse retenue |
|---|---|---|
| F12, F43 : devise de vente | prix dans une devise libre, encaissement dans la devise du point de vente | un seul prix par modèle, converti au taux en vigueur ; la vente s'enregistre dans la devise du point de vente |
| F26 : annulation | "un court délai" | 15 minutes (ADR-044), réglable par l'administrateur |
| F01 : déconnexion | "une longue inactivité" | 30 jours ; les ventes en attente d'envoi ne sont jamais effacées |
| F49 : double vente | "la première vente est retenue" | la première arrivée au serveur, car l'heure d'un téléphone se modifie ; l'administrateur peut inverser |
| F32 : bénéfice après retour | "corrigé" | la vente est neutralisée ; en défectueux, le coût du produit devient une perte |
| F55 : décalage d'heure | "anormal" | plus de 10 minutes d'écart au moment de l'envoi |
| F10 : arrivage incomplet | non précisé | les frais restent répartis sur les quantités envoyées ; les manquants déclarés perdus comptent en perte |
| F10 : taux de l'arrivage | "du jour de l'arrivage" | ceux du départ de l'envoi, conservés avec lui |
| Langue | non précisé | français seulement |
| Android minimal | non précisé | Android 8 |

## Architecture cible (résumé)

- Un dépôt, deux applications : `admin/` en Next.js pour le web, Flutter et Riverpod pour Android.
- Serveur : Supabase auto-hébergé en version allégée sur le VPS (Postgres, authentification, API,
  temps réel, fichiers), derrière HTTPS. Studio, analytics et traitement d'images sont retirés.
- Le côté serveur de Next.js fait ce que le navigateur ne doit pas faire : créer les comptes et
  envoyer les notifications web.
- Coûts et bénéfices dans des tables séparées, fermées aux vendeurs par RLS. Les écritures passent
  par des fonctions Postgres qui contrôlent, calculent et journalisent dans une seule transaction.
- Hors ligne : base locale Drift et file d'opérations à identifiant unique, rejouable sans
  doublon.

## Jalons et incréments

Le détail des lots des jalons 2 à 6 se fait quand leur tour approche.

### Jalon 1 - On se connecte, chacun dans son espace

| Inc | Où | On peut maintenant | Exigences |
|---|---|---|---|
| 1 | Web + Android | ouvrir les deux applications, qui lisent une donnée du serveur ; la CI est verte | socle |
| 2 | Web + Android | se connecter par e-mail (ADR-036) et arriver dans le bon espace | F01, F02 |
| 3 | Web | créer un point de vente avec sa devise | F06 |
| 4 | Web + Android | créer un vendeur, le désactiver, réinitialiser son mot de passe | F03, F04, F05 |

### Jalon 2 - La marchandise entre en stock

| Inc | Où | On peut maintenant | Exigences |
|---|---|---|---|
| 5 | Web | créer catégories et modèles, avec leur type de suivi | F07, F08, F09 |
| 6 | Web | fixer prix de vente, devises et taux, avec historique | F11, F12, F13, F14 |
| 7 | Web | préparer un envoi avec ses coûts privés | F10, F15 |
| 8 | Web | imprimer des étiquettes et scanner un envoi au départ | F54, F15 |
| 9 | Android | travailler sans Internet puis synchroniser sans doublon | F48, F55 |
| 10 | Android | réceptionner un envoi par scan, IMEI facultatif | F16, F17, F56 |
| 11 | Web + Android | clôturer avec un rapport d'écarts et signaler un produit inconnu | F18, F19 |

### Jalon 3 - Le vendeur vend

| Inc | Où | On peut maintenant | Exigences |
|---|---|---|---|
| 12 | Android | vendre par scan, bénéfice figé côté serveur | F21, F22, F25, F37 |
| 13 | Android | vendre plusieurs articles, choisir le paiement, annuler | F23, F24, F26 |
| 14 | Web + Android | vendre à un prix négocié, confirmé ou contesté ensuite | F27 |
| 15 | Web + Android | utiliser une douchette et traiter une double vente | F28, F49 |

### Jalon 4 - L'administrateur pilote

| Inc | Où | On peut maintenant | Exigences |
|---|---|---|---|
| 16 | Web + Android | consulter le stock et recevoir une alerte de stock faible | F29, F30, F31 |
| 17 | Web | suivre ventes et bénéfices en temps réel | F36 |
| 18 | Web | analyser par produit, vendeur, point de vente et période | F38, F40 |
| 19 | Web + Android | déclarer un versement, le confirmer, voir le solde dû | F43, F44, F45 |

### Jalon 5 - Les cas particuliers

| Inc | Où | On peut maintenant | Exigences |
|---|---|---|---|
| 20 | Web + Android | traiter un retour client et un produit défectueux | F32, F33 |
| 21 | Web + Android | faire un inventaire et valider les écarts | F34 |
| 22 | Web | suivre les pertes et la valeur du stock | F39, F41 |
| 23 | Web + Android | transférer entre points de vente | F35 |
| 24 | Web + Android | saisir le stock de départ | F20 |
| 25 | Web | être prévenu par notification web | F46 |
| 26 | Web + Android | consulter l'historique et exporter en PDF et Excel | F47, F42 |

### Jalon 6 - En production

| Inc | Où | On peut maintenant | Exigences |
|---|---|---|---|
| 27 | Serveur | utiliser le vrai serveur, sauvegardé chaque jour hors site, restauration testée | F50 |
| 28 | Android | installer l'application depuis le Play Store | publication |
| 29 | Web + Android | former l'administrateur et les vendeurs avec un guide court | prise en main |

L'historique (F47) s'enregistre dès l'incrément 2 ; l'incrément 26 n'ajoute que son écran. Les
statuts (F29) existent dès l'incrément 7.

## Lots du premier incrément

| Lot | Périmètre | Confié à | Modèle | Dépend de |
|---|---|---|---|---|
| 1.1 | dépôt, site Next.js, projet Flutter, lints | session principale | - | rien |
| 1.2 | `supabase/` : première migration, RLS et test qui la prouve | executant | sonnet | 1.1 |
| 1.3 | thème, navigation et écran d'accueil des deux espaces | executant | sonnet | 1.1 |
| 1.4 | `.github/workflows/` : analyse, tests, builds web et Android | executant | sonnet | 1.1 |
| 1.5 | essai de charge du serveur allégé, limité à 1 processeur et 4 Go | expert | opus | 1.2 |
| 1.6 | contrôle de l'incrément | verificateur | sonnet | 1.2 à 1.4 |

## Risques et parades

| Risque | Niveau | Parade |
|---|---|---|
| Serveur trop petit : Supabase complet demande au moins 2 processeurs et 4 Go, le KVM 1 n'a qu'un processeur | élevé | version allégée, essai de charge dès l'incrément 1, passage au KVM 2 si l'essai échoue |
| Fuite du prix d'achat | élevé | tables séparées, RLS, tests automatiques avec un compte vendeur, revue `expert` |
| Vente perdue ou comptée deux fois hors ligne | élevé | identifiant unique, file persistante, tests de coupure à chaque étape |
| Test Play Store de 14 jours avec 12 personnes si le compte est personnel et créé après le 13 novembre 2023 | moyen | vérifier le compte tout de suite, recruter les testeurs avant le jalon 6 |
| Notifications iPhone seulement si le site est ajouté à l'écran d'accueil | moyen | écran d'aide, alertes toujours visibles dans le tableau de bord |
| Scan lent sur un téléphone modeste | moyen | essai sur le vrai téléphone d'un vendeur au jalon 2 |

## Séquence

Phase 0 cadrage, puis 1 et 2 (exigences et plan) en une passe, 3 (architecture, données, design),
4 (implémentation par incréments), 5 (qualité), 6 (publication), 7 (documentation d'usage), 8
(maintenance). On commence par l'incrément 1, on finit par la prise en main.

## Tâches manuelles

Voir `docs/manual-tasks.md`.

## Réponses du 28 décembre 2026

- Serveur : KVM 1 avec Supabase allégé, essai local favorable, à confirmer sur le vrai serveur.
- Prix : un seul prix par modèle, converti dans la devise de chaque boutique.
- Nom : Playland, d'après le logo fourni, identifiant Android prévu `com.kelenix.playland`,
  définitif à la publication. Dépôt : `adimistride-stack/playland`.
- Espace administrateur : Next.js, choix de l'utilisateur du 2026-12-28 (ADR-010).
- Essai de charge : en local, dans Docker. Aucun accès au vrai serveur.
- Mise en production : seulement quand l'utilisateur le décide.

## Question ouverte

Compte Google Play de Kelenix Tech : personnel ou organisation, et créé quand ? À vérifier avant le
jalon 3 ; ne bloque pas le démarrage.
