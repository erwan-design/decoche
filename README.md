# GULP · Bureau (exploration Mac, 23/10/2026)

Idée d'Erwan, en parallèle de GULP sur iPhone : sur les Mac à encoche, le monstre est **dans l'encoche** et le jeu se
joue **sur le vrai bureau**. Il mange les pixels du fond d'écran ; toi, tu le combats au laser depuis le bas de
l'écran. Les Mac sans encoche (écran externe, iMac) en reçoivent une fabriquée, au milieu de la barre des menus :
le concept tient sur tous les Mac.

## Jouer

Double-cliquer `build/GULP Bureau.app` (la refaire : `outils/app.sh`). Tes apps sont masquées au lancement (le bureau
est dégagé) et reviennent quand tu quittes (**échap** ou ⌘Q). Si tu cliques ailleurs, le jeu se met en pause.

- **← →** : bouger ton curseur (le pointeur de la souris, devenu vaisseau, au-dessus du Dock)
- **espace** : tirer (deux tirs à l'écran au plus)

## Game design (après les retours d'Erwan du 23/10)

Retours : « il faudrait que le monstre balance des trucs qu'on doit éviter », « à la Space Invaders », « pas un
copié-collé de la version mobile : son propre gameplay ; l'idée de base, c'est se servir de l'encoche », « ne pas
faire grossir le monstre ». Donc :

- **L'encoche est l'adversaire** : pas de visage ni de langue (c'était GULP iPhone), un trou noir qui ne change
  jamais de taille.
- **Elle s'ouvre et relâche des vagues** d'envahisseurs en pixel art (`Formation.swift`) : ils se rangent, avancent de
  gauche à droite, descendent d'un cran à chaque bord, accélèrent quand il en reste peu, et larguent des bombes
  droit dessous (le plus bas de chaque colonne).
- **Entre deux vagues, elle bâille** : elle s'ouvre (on la voit venir) et crache une petite rafale sous elle. Un tir
  dans le gouffre ouvert la referme net et coupe la rafale (+50) : le risque payant, rester au centre.
- **Vies** : une bombe reçue ou une vague qui atteint le Dock en coûte une ; une offerte toutes les trois vagues.
  Plus de vies : elle **aspire ton fond d'écran**, rangée après rangée, dans l'encoche.
- **Les bombes ratées brûlent le fond d'écran** : il garde les cicatrices de la bataille.
- **Sans fin** : vagues de plus en plus larges et rapides, score, record (UserDefaults).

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
.build/release/GulpBureau --capture image.png --secondes 30 [--sans-tir]
```
Le robot joue (il vise en avance la colonne libre la plus proche, freine devant les bombes) ; l'image montre le fond
et le jeu, la barre des menus et le Dock en silhouettes ; la console donne l'état de la partie. Autres options : `--sans-cacher` (ne masque pas les apps), `--demo` (le
robot joue en vrai).

Mesures (robot, écran 3440 × 1440) : il nettoie la vague 1 en 10 s et tient jusqu'aux vagues 2 à 4 (1 à 2 min) ;
il perd ses vies sur les bombes, jamais au Dock. Un joueur devrait aller plus loin : à régler en jouant.
