# Direction visuelle

Aucun violet dans l'interface, en clair comme en sombre (choix de l'utilisateur). Le noir, le blanc
et les gris portent tout ; les couleurs du logo restent dans le logo.

| Élément | Choix |
|---|---|
| Action principale | clair : noir `#1F1F1F`, blanc dessus ; sombre : `#EDEDED`, noir dessus |
| Neutres | gris purs, fond `#FFFFFF` ou `#141414` |
| Erreur | rouge `#B3261E`, toujours avec un texte |
| Police | Manrope (400, 600, 700), embarquée : chiffres nets pour prix et quantités |
| Rayons | 8 px |
| Zones tactiles | 48 px au moins |

Les valeurs vivent dans `admin/src/app/globals.css` et `lib/core/theme.dart`, en clair et en
sombre, à garder identiques. Le logo se pose toujours sur
fond blanc : ses couleurs foncées disparaissent sur un fond sombre.

L'espace administrateur suit la barre latérale de la règle 17 dès la connexion (incrément 2).
L'application vendeur vise une seule main, en boutique : une action principale par écran, en bas.
