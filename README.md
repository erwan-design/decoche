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
  en tirant sans arrêt faussait tout ; et tes tirs n'arrêtent plus ce qu'il lance : il faut esquiver.
- **Le monstre** fait corps avec l'encoche (taille fixe). Il sort pour attaquer, puis se cache ; caché, il ne laisse
  qu'un liseré noir sous l'encoche, avec ses yeux (l'encoche d'un MacBook n'a pas de pixels). Trop touché, il rentre
  plus tôt. Trois colères selon sa vie.
- **Il lance tes apps en courbe** (retour d'Erwan) : par le côté, elles reviennent en rasant le Dock (**saute**) ou à
  hauteur de tête (**baisse-toi**) ; en cloche, elles retombent où tu es (**décale-toi**) ; puis deux courbes de
  suite, une pluie d'icônes ; furieux, le rayon de ses yeux balaie le Dock (à sauter).
- **Les bonus du Dock** : une app de ton Dock rebondit parfois (comme quand elle réclame ton attention) ; passe
  dessus : tir triple, tir rapide sans surchauffe, méga-tirs, ou, s'il te manque un membre, elle le remplace.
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
Le robot joue (il saute ce qui rase, se baisse sous ce qui vole haut, se décale, ramasse les bonus, tire sans
surchauffer) ; la console donne l'état. Mesures (écran 3440 × 1440) : un combat de 1 min 30 à 2 min 30 ; le robot
gagne parfois au bord de la défaite, perd souvent.
