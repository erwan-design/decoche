# GULP · Bureau (exploration Mac, 23/10/2026)

Idée d'Erwan, en parallèle de GULP sur iPhone : sur les Mac à encoche, le monstre est **dans l'encoche** et le jeu se
joue **sur le vrai bureau**. Il mange les pixels du fond d'écran ; toi, tu le combats au laser depuis le bas de
l'écran. Les Mac sans encoche (écran externe, iMac) en reçoivent une fabriquée, au milieu de la barre des menus :
le concept tient sur tous les Mac.

## Jouer

Double-cliquer `build/GULP Bureau.app` (la refaire : `outils/app.sh`). Tes apps sont masquées au lancement (le bureau
est dégagé) et reviennent quand tu quittes (**échap** ou ⌘Q). Si tu cliques ailleurs, le jeu se met en pause.

- **← →** : bouger ton curseur (le pointeur de la souris, devenu vaisseau, au-dessus du Dock)
- **espace** : tirer

Le monstre coule de l'encoche, puis sa langue va chercher des paquets de pixels du fond, n'importe où : ils
s'envolent dans sa gueule et laissent le vide. Sa peau noire est **blindée** (les tirs ricochent) ; il n'est
vulnérable que **gueule ouverte**, quand il mord. **Couper sa langue** pendant qu'il mord lui fait plus mal, et ce
qu'il emportait retombe à sa place. Chaque coup le fait recracher des pixels, qui se reposent où ils étaient. Il te
lance des **notifications** (Messages, Mail, Calendrier…) qui tombent : les esquiver, ou les tirer pour les balayer.
Plus de 60 % du fond mangé ou trois notifications reçues : **Englouti**. Le vider : **Bureau sauvé**, et le fond se
recompose.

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
Le robot joue (il court couper la langue, tire quand la gueule s'ouvre) ; l'image montre le fond et le jeu, la
barre des menus et le Dock en silhouettes. Autres options : `--sans-cacher` (ne masque pas les apps), `--demo` (le
robot joue en vrai).

Mesures (robot, écran 3440 × 1440) : sans tirer, perdu vers 40 s ; en tirant, gagné vers 3 min 30, le fond descendu
à 55 % en chemin.
