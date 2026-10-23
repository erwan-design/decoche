# GULP · Bureau (exploration Mac, 23/10/2026)

Idée d'Erwan, en parallèle de GULP sur iPhone : sur les Mac à encoche, le monstre est **dans l'encoche** et le jeu se
joue **sur le vrai bureau**. Il mange les pixels du fond d'écran ; toi, tu le combats au laser depuis le bas de
l'écran. Les Mac sans encoche (écran externe, iMac) en reçoivent une fabriquée, au milieu de la barre des menus :
le concept tient sur tous les Mac.

## Jouer

Double-cliquer `build/GULP Bureau.app` (la refaire : `outils/app.sh`). Tes apps sont masquées au lancement (le bureau
est dégagé) et reviennent quand tu quittes (**échap** ou ⌘Q). Si tu cliques ailleurs, le jeu se met en pause.

- **← →** : marcher sur le Dock (ta base) · **↑** : sauter · **↓** : se baisser · **espace** : tirer

## Le jeu (brief d'Erwan du 23/10, après quatre essais refusés)

« Un jeu simple et ludique qui utilise l'environnement macOS ; derrière l'encoche, un monstre qui a fusionné avec
elle ; il se défend, nous on doit le détruire ; flèches et espace ; le personnage se construit avec la tête de l'app
Finder. » Choix de lead : par le bas (le plus simple), et tout ce qui fait le personnage vient de ton Mac.

- **Ton héros** (`Heros.swift`) : la tête Finder, le corps fait des premières apps de ton Dock (torse, bras,
  jambes). Au lancement, les icônes jaillissent de leur place dans le Dock et s'assemblent. Chaque Mac a son héros.
- **Le Dock est ta base** : tu ne te déplaces que dessus (sa largeur, à peu près).
- **Tes vies se voient sur lui** : chaque coup lui fait perdre un membre ; sans membres, le coup suivant emporte la
  tête (« Avalé »).
- **Ton canon chauffe** : la tête Finder rougit, puis surchauffe (plus de tir 1,3 s). Retour d'Erwan : rester dessous
  en tirant sans arrêt faussait tout.
- **Tes tirs cassent ses apps** (retour d'Erwan) : les grosses en deux coups. Chaque tir dépensé sur une app n'est pas
  sur lui.
- **Le monstre** fait corps avec l'encoche (taille fixe). Il sort pour attaquer, puis se cache ; caché, il ne laisse
  qu'un liseré noir sous l'encoche, avec ses yeux (l'encoche d'un MacBook n'a pas de pixels). Trop touché, il rentre
  plus tôt. Trois colères selon sa vie.
- **Il te balance tes apps d'en haut** : en cloche, elles retombent où tu es (décale-toi, ou casse-les) ; une pluie
  d'icônes ; furieux, le rayon de ses yeux balaie le Dock (à sauter).
- **Ton Dock se retourne contre toi** (idée d'Erwan, à la place des courbes jugées « hard ») : une app du Dock
  tremble, noircit et ouvre ses yeux à lui ; elle sort du Dock et glisse vers toi, sa route en pointillé : au ras du
  Dock, **saute** (ou retombe-lui dessus : elle est écrasée) ; à hauteur de tête, **baisse-toi**. Elle part d'une
  place loin de toi ; jamais deux à la fois, sauf le doublé (même côté, une basse puis une haute).
- **Les armes du Dock** (retour d'Erwan : « avoir une arme différente ») : une app de ton Dock rebondit parfois avec
  une pastille rouge, comme une notification ; la pastille dit ce qu'elle donne ; passe dessus. Une arme à la fois,
  une jauge sous tes pieds ; la même arme ramassée deux fois monte d'un niveau.
  - **Éventail** (12 s) : le laser en 3, 5 puis 7 tirs.
  - **Curseurs chercheurs** (10 s) : des pointeurs du Mac qui vont le chercher ; caché, ils chassent ses apps.
  - **Projecteur** (6 s) : un rayon continu tant qu'espace est enfoncé, qui casse tout ce qu'il traverse.
  - **Roue multicolore** (3 roues) : s'il en prend une, **il rame** 3 s, figé dehors, sans rien lancer.
  - **Membre de rechange**, s'il t'en manque un.
- **Gagné** : « Encoche libérée », il recrache tes apps en feu d'artifice.

## Comment ça tient sur le vrai bureau

- Deux fenêtres sans bord : le **fond en gros pixels**, posé juste au-dessus du vrai fond d'écran (niveau du bureau
  + 1) — les icônes du bureau, le Dock, la barre des menus restent les vrais, par-dessus ; et le **jeu**, transparent,
  au-dessus de tout (même de la barre des menus, pour sortir de l'encoche), que la souris traverse.
- Le fond d'écran exact de l'écran (`Bureau.swift`) : le choix du système dans
  `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` pour cet écran (une image, ou un **Aerial** :
  une image tirée de sa vidéo), sinon NSWorkspace ; cadré comme « Remplir l'écran ». Aucune autorisation demandée.
- L'encoche : `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` de NSScreen ; sans elles, une encoche de 196 pt de la
  hauteur de la barre des menus. Le monstre est à l'échelle de l'écran (×1 sur un MacBook, jusqu'à ×2,2).

## Pour vérifier sans rien afficher

```
swift build -c release
.build/release/GulpBureau --capture image.png --secondes 30
```
Le robot joue (il saute ce qui glisse bas, se baisse sous ce qui glisse haut, se décale, ramasse les armes, tire
sans surchauffer) ; la console donne l'état (arme en main, apps du Dock en route, bonus). Mesures (écran
3440 × 1440) : 4 à 5 membres à la première colère ; un combat de 2 min à 2 min 30 ; le robot gagne deux fois sur
trois, souvent avec 0 ou 1 membre.
