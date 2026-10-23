# GULP · Bureau (exploration Mac, 23/10/2026)

Idée d'Erwan, en parallèle de GULP sur iPhone : sur les Mac à encoche, le monstre est **dans l'encoche** et le jeu se
joue **sur le vrai bureau**. Il mange les pixels du fond d'écran ; toi, tu le combats au laser depuis le bas de
l'écran. Les Mac sans encoche (écran externe, iMac) en reçoivent une fabriquée, au milieu de la barre des menus :
le concept tient sur tous les Mac.

## Jouer

Double-cliquer `build/GULP Bureau.app` (la refaire : `outils/app.sh`). Tes apps restent là : ce sont elles, le
terrain. Le panneau en haut à gauche donne le score, « Recommencer », « Quitter » (ou **échap** quand le jeu est au
premier plan).

## « Grimpe à l'encoche » (choix d'Erwan, 23/10)

Après trois essais refusés (monstre à langue : « copié-collé du mobile » ; Space Invaders : « trop copié ») et ses
consignes (« se servir de l'encoche », « ne pas faire grossir le monstre »), le jeu tient sur ce que seul un Mac a :
l'encoche, le Dock, et TES fenêtres.

- **L'encoche fuit** : elle laisse tomber des gouttes de noir. Sur le bureau nu, elles brûlent le fond d'écran ;
  la moitié brûlée, elle aspire le reste (perdu). Elle ne grossit jamais.
- **Bouchon**, un petit bouchon de liège à pattes, part du Dock pour aller la boucher. Il marche tout seul (façon
  Lemmings) : il monte les petites marches, saute sur ce qu'il peut atteindre (le haut d'une fenêtre, jusqu'à ~150 pt
  plus haut), fait demi-tour devant un mur ou un vide trop grand.
- **Tes fenêtres sont le terrain** (`Fenetres.swift`, lu 30 fois par seconde, sans autorisation) : tu les déplaces
  à la souris pour lui bâtir un chemin. Debout sur une fenêtre, il est **emporté** quand tu la déplaces (trop vite,
  il perd l'équilibre). Elles sont aussi tes **parapluies** : une goutte sur Bouchon le fait chuter.
- **Bouché** : la fuite s'arrête, puis le bouchon saute (« pop »), Bouchon repart du Dock (de l'autre côté), et la
  manche suivante fuit plus fort. Score : les bouchons posés, et un record.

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
.build/release/GulpBureau --capture image.png --secondes 20
```
La capture remplace tes fenêtres par un escalier de fenêtres inventées jusqu'à l'encoche (dessinées en gris sur
l'image) ; la console donne l'état. Mesure : Bouchon le gravit et bouche l'encoche en ~17 s ; à la manche 2, parti
de l'autre bord, il ne trouve plus de chemin (c'est à toi de déplacer les fenêtres).
