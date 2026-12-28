# Direction visuelle

Source : le logo Playland Electronique&Multimedia. Le violet foncé du nom porte les actions, le
magenta reste un accent. Le dégradé appartient au logo, il ne s'emploie pas dans l'interface.

| Élément | Choix |
|---|---|
| Action principale | violet `#561990`, blanc dessus |
| Accent | magenta assombri `#A3238F`, lisible sur blanc |
| Neutres | gris légèrement violets, fond blanc |
| Erreur | rouge `#B3261E`, toujours avec un texte |
| Police | Manrope (400, 600, 700), embarquée : chiffres nets pour prix et quantités |
| Rayons | 8 px |
| Zones tactiles | 48 px au moins |

Les valeurs vivent dans `admin/src/app/globals.css` et `lib/core/theme.dart`, en clair et en
sombre, à garder identiques. Le logo se pose toujours sur
fond blanc : son violet disparaît sur un fond sombre.

L'espace administrateur suit la barre latérale de la règle 17 dès la connexion (incrément 2).
L'application vendeur vise une seule main, en boutique : une action principale par écran, en bas.
