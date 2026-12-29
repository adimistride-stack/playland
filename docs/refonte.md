# Refonte selon la maquette

Référence unique du visuel et des parcours : `docs/maquette/p01.png` à `p14.png` (sur la machine seulement, hors du dépôt)
(maquette v1.2 fournie par le client le 2026-12-29). Elle remplace les choix d'ADR-025, 030, 039 et 042
pour les couleurs, la disposition et le menu.

## Couleurs relevées dans le fichier

| Usage | Valeur |
|---|---|
| Vert principal | `#008460` (texte sur fond clair `#007e59`, fond doux `#e3f7ef`) |
| Texte | `#162636`, texte secondaire `#657384` |
| Fonds | page `#f6f8fa`, cartes `#ffffff`, zones grisées `#f2f5f7` |
| Traits | `#e4e9ed`, champs `#d9e2e7` |
| Bleu | `#286bce` sur `#eaf3ff` |
| Orange | `#bc590b` sur `#ffefdf` |

Police : celle de la maquette est Segoe UI. Le site la prend si l'appareil l'a, Manrope sinon ;
l'application Android garde Manrope (Segoe UI ne peut pas y être distribuée).

## Lots

| Lot | Planches | Site | Application | État |
|---|---|---|---|---|
| R1 socle et accueil | 01, 02 | couleurs, menu, en-tête, tableau de bord | couleurs, barre du bas, accueil, onglet Plus | fait, application non essayée sur appareil |
| R2 vente | 06, 07 | détail d'une vente, prix à confirmer | scan, panier, confirmation | fait, application non essayée sur appareil |
| R3 catalogue et stock | 02, 03, 04 | liste et fiche côte à côte | stock | à faire |
| R4 envois et réception | 05 | préparer un envoi | réception | à faire |
| R5 cas | 08, 09, 10 | inventaire, retour, versements | les trois saisies | à faire |
| R6 hors ligne et historique | 11 | historique des opérations | synchronisation | à faire |
| R7 rapports, équipe, réglages | 12, 13, 14 | les trois pages, export PDF et Excel | | à faire |

## Fonctions montrées par la maquette et pas encore construites

Transfert entre boutiques (F35), stock de départ (F20), notifications (F46), écran d'historique
(F47), exports PDF et Excel (F42), « Nouvelle vente » depuis le site, choix de la boutique dans
l'en-tête, numéros lisibles (`V-2841`, `R-0124`, `VR-0183`, `INV-0042`), page Paramètres
(délai d'annulation, destinataire des paiements mobiles, fréquence des alertes, sauvegardes).
Un bouton ou une cloche n'apparaît que lorsque sa fonction existe.

## Écarts du lot R2 avec les planches 06 et 07

- Pas de numéro de vente : les titres disent « Vente ».
- Pas de bouton « Exporter », de cloche ni de menu à trois points : ces fonctions n'existent pas.
- Fil d'Ariane sous l'en-tête du site, et non dedans.
- Panier : un accessoire s'ouvre au toucher pour changer son prix (la planche ne montre pas ce geste).
- Ajouts hors planche, pour ne rien perdre : IMEI et fiche du téléphone, choix de la quantité,
  « Réponse au vendeur » sur le site.
- La liste des ventes du site et « Mes ventes » de l'application n'ont pas de planche : gardées.

## Points à trancher avec le client

1. Tranché : connexion par e-mail seul, pas de téléphone (ADR-044).
2. Tranché : annulation d'une vente en 15 minutes, fait (ADR-044).
3. Hors maquette mais demandé par l'utilisateur : ajout direct et import Excel, batterie, état et
   remarque d'un téléphone d'occasion, produits défectueux. Conservés : l'ajout sous « Stock de
   départ » (planche 04).
4. Pages absentes du menu de la maquette : Points de vente (rejoint « Équipe et boutiques »),
   Devises (rejoint « Paramètres »), Étiquettes (bouton de « Stock »), Pertes (rejoint « Rapports »).
   Elles restent au menu jusqu'à leur fusion.
