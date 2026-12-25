# Vestiges — pour World of Warcraft: Forever

*Les voyageurs passent. Leurs mots restent.*

Gravez de courts messages dans le monde, à l'endroit exact où vous vous tenez :
« Murloc en vue mais gare à l'embuscade », « Cherchez un passage caché »,
« Ah… le bon vieux temps ». Les autres joueurs qui ont Vestiges les découvrent
en passant au même endroit, les approuvent ou les réprouvent, et les meilleurs
restent gravés plus longtemps.

## Fonctionnalités
- **Graver** (`/vg` ou le menu des addons de la minicarte) : 15 formules, 10 liaisons, 127 mots classés par catégorie, avec aperçu en direct.
- **Découvrir** : à moins de 200 m, une petite flèche dorée et sa distance mènent au vestige non découvert le plus proche. Une fenêtre s'ouvre quand vous marchez dessus.
- **Approuver / réprouver** : les vestiges bien notés durent 60 jours au lieu de 21. Ceux qui sont trop réprouvés disparaissent. Un vote par personnage, modifiable, qui parvient aussi aux joueurs absents au moment du vote.
- **Tombes** : votre mort laisse un crâne aux couleurs de votre classe sur la carte. Si plusieurs aventuriers sont tombés au même endroit, une alerte de **fosse commune** vous prévient.
- **Vestiges du Gardien** : 67 vestiges sont livrés avec l'addon (rares, élites, trésors, livres de bibliothèque, entrées de donjons, secrets à deviner, une route dangereuse et quelques clins d'œil), pour que le monde ne soit jamais vide. Ils ont une teinte bleu pâle et s'effacent d'eux-mêmes quand les joueurs ont gravé les leurs à côté.
- **Comme un trésor** : un vestige est invisible sur la carte tant que vous ne l'avez pas trouvé. À 200 m, vous sentez sa présence et la distance s'affiche ; sur place, « Nouveau vestige découvert » et votre total grimpe. Ensuite seulement, il apparaît sur votre carte du monde.
- **Multilingue sans traduction** : seuls des numéros circulent sur le réseau, et chaque client affiche la phrase dans sa langue. Toutes les langues du client Forever sont prises en charge : anglais, français, allemand, espagnol (Europe et Amérique latine), italien, portugais du Brésil, russe, coréen et chinois traditionnel, chacune avec sa grammaire (articles, genre, cas, particules).

## Respect des règles de Blizzard
- Aucun texte libre : pas d'insultes possibles, rien à modérer.
- Rien n'est envoyé en instance ni pendant le verrouillage du chat. Les valeurs secrètes reçues sont ignorées.
- Aucune information de combat utilisée, aucune automatisation.
- Le serveur garantit ce qu'un auteur envoie lui-même. Une copie relayée par un autre joueur n'est pas vérifiable, mais elle ne remplace jamais celle de l'auteur.
- Maximum 12 vestiges actifs par joueur : le plus ancien s'efface quand vous en gravez un nouveau.
- Les comptes d'essai peuvent lire les vestiges, mais pas en graver (Blizzard leur interdit les messages d'addon).

## Commandes
| Commande | Effet |
|---|---|
| `/vg` | Ouvrir la fenêtre de gravure |
| `/vg stats` | Nombre de vestiges et de tombes connus, état du réseau |
| `/vg sync` | Demander aux autres joueurs les vestiges de la zone |
| `/vg detector` · `/vg deaths` · `/vg popups` | Activer ou désactiver la boussole (flèche et distance), les tombes, les fenêtres de découverte |
| `/vg minimap` | Masquer ou afficher l'icône de la minicarte |
| `/vg mine` · `/vg delete N` | Lister vos vestiges, en effacer un pour tous (`/vg delete` seul : le plus proche) |
| `/vg hidden` · `/vg unhide` | Lister les vestiges masqués, les réafficher (`/vg unhide all`) |
| `/vg purge` | Effacer toutes les données locales |

## Comment ça marche (pour les curieux)
Les messages passent par un canal d'addon caché (`VestigesNet`), rejoint quelques secondes après la connexion pour ne jamais prendre le numéro des canaux Général ou Commerce. Quand vous entrez dans une zone, Vestiges envoie une empreinte de ce qu'il connaît déjà. Les joueurs qui en savent plus répondent après un délai aléatoire, et ceux qui voient quelqu'un répondre avant eux se taisent. Résultat : un nouveau venu récupère la zone en une dizaine de messages, quel que soit le nombre de joueurs présents.

---

# Vestiges (English)
Engrave short template messages in the world where you stand. Other Vestiges users discover them on the spot (distance detector + popup), appraise or disparage them, and see them on the world map. Deaths leave class-colored skulls, and mass graves trigger a warning. Only indices travel on the network, so every client reads messages in its own language. Open world only, no free text, no combat data. `/vg` to start.
