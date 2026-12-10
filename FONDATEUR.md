# Guide du fondateur — vestiges du Gardien

Les vestiges du Gardien sont livrés avec l'addon. Ils évitent que les premiers joueurs trouvent une carte vide. Ils sont signés « Gardien des Vestiges » et ont une teinte bleu pâle.

- Ils ne passent jamais par le réseau.
- Chaque joueur peut les réprouver : ils disparaissent alors pour lui seul.
- Ils se retirent d'eux-mêmes dès que 3 vrais vestiges sont gravés à moins de 60 m. Les joueurs prennent ainsi le relais naturellement.

## Le pack de départ (déjà fait)
`tools/gen_seeds.py` génère `Vestiges/Seeds.lua` à partir de données publiques croisées : 66 vestiges dans 20 zones (au plus 3 rares par zone). Chaque ligne du fichier indique sa source et son niveau de confiance :
- **V (vérifié)** : coordonnées du client Forever (metabot.gg) confirmées par une seconde source, ou un lieu que deux guides placent au même endroit. 19 vestiges : 7 autour de Stormwind, 5 entrées de donjons, les 3 étapes vérifiées du sac de couchage et 4 clins d'œil.
- **P (probable)** : une seule source, précise à environ 50 yards. Les phrases utilisent « ? » ou « Probablement » pour rester honnêtes.

Ces vestiges n'ont que des coordonnées de carte : l'addon les place lui-même, personne n'a besoin d'aller sur place. Pour corriger ou compléter le pack, modifie la liste `DATA` du générateur puis relance `python3 tools/gen_seeds.py`, ou passe par l'Atelier (qui importe le pack existant). **Les corrections faites en jeu ne sont jamais perdues** : le générateur relit `tools/corrections.txt` (déplacements, retraits, ajouts, par identifiant) à chaque exécution. Il refuse une correction visant un identifiant inconnu.

**Recul automatique des rares et élites** : le générateur ne pose pas ces vestiges sur le lieu d'apparition du monstre. Il les avance de 35 m sur le chemin d'arrivée le plus probable, avec une direction pondérée qui mélange trois indices :
- **Villages et relais de quêtes** (liste `HUBS`, jamais les portes des capitales) : ils attirent tous, les plus proches beaucoup plus fort.
- **Routes probables** : faute de tracé disponible, le générateur relie chaque village à ses voisins les plus proches. La route ainsi approximée la plus proche (à moins de 400 m) attire le point.
- **Bords de carte**, souvent montagnes ou côtes : à moins de 250 m, ils repoussent le point.

On lit ainsi « Gare à l'ennemi rare » vers 45 m du monstre, avant qu'il n'attaque. Le commentaire de chaque ligne de `Seeds.lua` indique les indices utilisés. Un `/vga move` fait en jeu remplace toujours ce recul : tu n'as qu'à corriger les cas qui tombent mal (eau, falaise, autre camp).

**Identifiants figés** : chaque entrée du générateur porte son identifiant (`s00001`…). Ne jamais renuméroter ni réutiliser un identifiant (liste `RETIRED`), sinon les votes et découvertes des joueurs se retrouvent sur le mauvais vestige. Une nouvelle entrée prend un nouvel identifiant.

Exclus volontairement : les rares à plusieurs points d'apparition, et les lieux sans coordonnées fiables pour Forever (Hogger, Mor'Ladim).

## Installation (toi seul)
Copie `Vestiges` **et** `Vestiges_Atelier` dans `Interface/AddOns`. L'Atelier n'est jamais publié : le fichier `.pkgmeta` l'exclut du paquet CurseForge.

## Le circuit
1. **Placer** : rends-toi sur place, tape `/vga`, compose la phrase et grave. Le vestige apparaît aussitôt, comme le verront les joueurs. L'Atelier te prévient si un autre vestige du Gardien est à moins de 40 m.
2. **Vérifier** : `/vga check` signale les vestiges trop proches, les doublons, les zones trop chargées (plus de 12) et les phrases invalides.
3. **Corriger** : un vestige est mal placé (un rare dont le point tombe dans une maison, par exemple) ? Va te mettre à l'endroit logique : sur le chemin d'approche, hors de portée des monstres agressifs. Tape `/vga move N` (ou `/vga move` seul pour le vestige le plus proche) : il vient se poser **sous tes pieds, en une seule étape**, avec son identifiant et sa phrase. La fenêtre de découverte s'ouvre aussitôt, ce qui te confirme la position. Un faux pas ? `/vga undo`. Au-delà de 300 m, l'Atelier refuse (numéro probablement faux). Le rayon de déclenchement reste de 10 m pour tous les vestiges, ceux du Gardien comme ceux des joueurs.
4. **Repasser** : `/vga next` pose un point de navigation sur chaque vestige, l'un après l'autre. Relis-les sur place, à froid. `/vga del N` supprime un vestige. `/vga undo` annule la dernière action (gravure, déplacement ou suppression).
5. **Exporter** : `/vga export` ouvre une fenêtre. Fais Ctrl+A puis Ctrl+C, et remplace tout le contenu de `Vestiges/Seeds.lua` par ce texte. Sans retouche. Ensuite, `/vga corrections` ouvre une seconde fenêtre : colle son contenu dans `tools/corrections.txt` (il remplace l'ancien).
6. **Publier** : ajoute `Seeds.lua` à un commit, monte la version de l'addon, et le packager fait le reste.

Les identifiants (`s00001`, `s00002`…) ne sont jamais réutilisés, même après une suppression. Une mise à jour du pack ne casse donc pas les votes déjà donnés par les joueurs.

## Ce qui fait un bon vestige du Gardien
Un vestige du Gardien doit **apprendre quelque chose** au joueur, ou lui **faire lever les yeux**. Sinon il vaut mieux ne rien mettre.

| Type de lieu | Exemples de phrases |
|---|---|
| Raccourci ou passage peu visible | « Cherchez un passage caché », « Raccourci ! » |
| Élite ou patrouille sur une route de quête | « Gare à la patrouille », « Ennemi élite en vue mais essayez le détour » |
| Chute mortelle, falaise trompeuse | « Gare à la chute mortelle » |
| Point de vue remarquable | « Vue magnifique ! », « Ah… le voyage » |
| Lieu sûr pour se reposer près d'une zone dure | « Lieu sûr ? », « L'heure du repos » |
| Coffre ou trésor bien caché (pas trop près) | « Cherchez : regarder en haut », « Peut-être un trésor ? » |
| Endroit où tout le monde meurt la première fois | « Ici reposait un imbécile », « Si seulement j'avais de la patience… » |
| Clin d'œil nostalgique | « Ah… le bon vieux temps », « Visions de : murloc… » |

### Règles d'or
- **Vérifié sur place, dans la version actuelle.** Forever change le monde : on ne place jamais un vestige de mémoire.
- **20 à 30 vestiges pour les zones de départ**, puis 5 à 8 par zone. Moins, mais mieux.
- **Au moins 40 m entre deux vestiges**, et jamais devant un PNJ de quête ou une boîte aux lettres, là où tout le monde s'arrête.
- **Varie les formules** : jamais deux fois la même phrase, et un mélange d'aide, d'humour et de contemplation.
- **Aucun spoil** de quête ou d'histoire importante : le but est d'aider à découvrir, pas de tout dévoiler.

## Laboratoire des phrases

`python3 tools/phrase_lab.py` rend chaque morceau de phrase (15 formules × chaque mot) dans les 8 langues du client avec le code de l'addon, lance les contrôles automatiques (ponctuation de chaque langue, élision, liaisons, mots en double…), note chaque morceau (Naturel, Acceptable, Bancal) et écrit `tools/phrase_lab.xlsx` : résumé, une feuille par langue, vestiges du Gardien dans toutes les langues, contrôles, mots manquants, méthode. Les règles de notation sont en tête du script. Le relancer après chaque changement de mots ou de formules pour comparer les chiffres. Un mot ajouté sans classe dans le script arrête l'outil : lui donner sa classe.

**Ajouter un mot** : `MORE_WORDS` dans `Locales.lua` (index dans le bloc de sa catégorie), sa traduction dans chaque langue de `Translations.lua`, sa fiche de grammaire dans `Grammar.lua` (anglais : rien pour un nom dénombrable, `m` sans article, `t` toujours avec « the » ; français, espagnol, portugais, allemand : genre et marques, voir l'en-tête de chaque langue), sa classe dans `tools/phrase_lab.py`. Puis relancer les tests et le laboratoire.
