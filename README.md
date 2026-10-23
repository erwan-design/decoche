# GULP · Bureau (exploration Mac, 23/10/2026)

Idée d'Erwan, en parallèle de GULP sur iPhone : sur les Mac à encoche, le monstre est **dans l'encoche** et le jeu se
joue **sur le vrai bureau**. Il mange les pixels du fond d'écran ; toi, tu le combats au laser depuis le bas de
l'écran. Les Mac sans encoche (écran externe, iMac) en reçoivent une fabriquée, au milieu de la barre des menus :
le concept tient sur tous les Mac.

## Jouer

Double-cliquer `build/GULP Bureau.app` (la refaire : `outils/app.sh`). Tes apps sont masquées au lancement (le bureau
est dégagé) et reviennent quand tu quittes (**échap** ou ⌘Q). Si tu cliques ailleurs, le jeu se met en pause.

- **← →** : marcher sur le Dock (ta base) · **↑** : sauter · **espace** : lancer un curseur

## Le jeu (brief d'Erwan du 23/10, après quatre essais refusés)

« Un jeu simple et ludique qui utilise l'environnement macOS ; derrière l'encoche, un monstre qui a fusionné avec
elle ; il se défend, nous on doit le détruire ; flèches et espace ; le personnage se construit avec la tête de l'app
Finder. » Choix de lead : par le bas (le plus simple), et tout ce qui fait le personnage vient de ton Mac.

- **Ton héros** (`Heros.swift`) : la tête Finder, le corps fait des premières apps de ton Dock (torse, bras,
  jambes). Au lancement, les icônes jaillissent de leur place dans le Dock et s'assemblent. Chaque Mac a son héros.
- **Le Dock est ta base** : tu ne te déplaces que dessus (sa largeur, à peu près).
- **Tes curseurs** (retour d'Erwan : « remplacer les lasers par des souris », puis « je parlais du curseur de la
  souris ») : tu as 3 flèches du Mac, tu les lances vers le haut, pointe devant. Un curseur qui le touche, il te le
  renvoie **loin de toi** : il se plante dans le Dock par la pointe ; rattrape-le au vol ou va le reprendre. Les
  mains vides, tu ne lances plus rien. C'est la réponse au « si on spam au milieu, même problème » : impossible de
  rester dessous à tirer sans arrêt, il faut courir après ses curseurs. Ils cassent aussi ses apps (les grosses en
  deux coups). Sous tes pieds, tes curseurs : pleins en main, pâles quand ils sont partis.
- **Le monstre** fait corps avec l'encoche (taille fixe). Il sort pour attaquer, puis se cache ; caché, il ne laisse
  qu'un liseré noir sous l'encoche, avec ses yeux (l'encoche d'un MacBook n'a pas de pixels). Trop touché, il rentre
  plus tôt. Trois colères selon sa vie (40 coups de curseur).
- **Il te balance tes apps d'en haut** : en cloche sur toi (la première là où tu vas), ou sur ce que tu as laissé sur
  le Dock (tes curseurs, un membre perdu : aller les chercher est un risque) ; une pluie d'icônes ; furieux, le rayon de
  ses yeux balaie le Dock (à sauter). Les apps qui sortaient du Dock sont retirées (Erwan n'en était pas sûr).
- **Tes vies se voient sur toi** : chaque coup te fait perdre un membre, projeté loin sur le Dock ; il t'y attend un
  court instant : passe dessus pour le remettre (« trouver un moyen de récupérer des membres »). **Sans jambes, tu te
  tasses sur le Dock** (plus lent, tu sautes moins haut) ; sans torse, la tête seule roule sur le Dock.
- **Les boosts de tes curseurs** (Erwan : « les bonus, je parle de boosts de notre arme, des curseurs ») : une app de
  ton Dock rebondit parfois avec une pastille rouge, comme une notification ; la pastille dit ce qu'elle donne ; passe
  dessus. Tu lances toujours tes curseurs, et tu vas toujours les reprendre, mais ils changent :
  - **Curseur géant** (10 s), comme quand on secoue la souris sur Mac : deux fois plus gros, frappe 3 fois plus fort,
    casse n'importe quelle app d'un coup.
  - **Copier-coller** (10 s, ⌘C ⌘V) : chaque lancer part en trois ; seul l'original est à reprendre, les copies
    s'effacent après leur coup.
  - **Viseur** (8 s) : tes curseurs vont le chercher, et te reviennent seuls dans la main.
  - **Roue multicolore** (3 lancers) : ton curseur devient la roue d'attente ; s'il la prend, il rame 3 s, figé dehors ;
    elle retombe en curseur normal.
  - **+1** : un curseur de plus (jusqu'à 5). Et le **membre de rechange**, s'il t'en manque un.

  Le même boost ramassé deux fois dure plus longtemps.
- **Perdu : « À la corbeille »** (Erwan : la fin, ce n'est pas « avalé ») : la tête Finder file dans la Corbeille
  du Dock. **Gagné : « Encoche libérée »**, il recrache tes apps en feu d'artifice.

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
Le robot joue, avec un temps de réaction humain (0,3 s) : il esquive, saute le rayon, va rechercher ses membres et
ses curseurs, ramasse les bonus, lance sous le monstre. La console donne l'état (curseurs en main, coups reçus, membres
rattrapés, boost, bonus). Mesures (écran 3440 × 1440, 16 parties) : il gagne 13 fois sur 16, en 1 min 30 à 2 min 30 ;
les défaites arrivent à la toute fin (le monstre à 1-8 PV). Le levier qui a le plus compté : une zone de touche juste
(une app qui frôle ne touche pas).
