# Décoche (ex-GULP · Bureau, né d'une exploration Mac, 23/10/2026)

Idée d'Erwan, en parallèle de GULP sur iPhone : sur les Mac à encoche, le monstre fait corps avec **l'encoche** et le
jeu se joue **sur le vrai bureau**. Il se défend ; toi, depuis le Dock, tu le combats à coups de curseurs. Les Mac
sans encoche (écran externe, iMac) en reçoivent une fabriquée, au milieu de la barre des menus : le concept tient sur
tous les Mac.

**Le nom**, choisi par Erwan le 24/10 : « Décoche », c'est décocher une flèche (tes curseurs, les flèches du Mac) et
l'encoche, où vit le monstre. Le jeu s'appelait « GULP · Bureau » ; il n'a plus rien à voir avec GULP sur iPhone
(`~/claude-projects/gulp`, un autre jeu).

![L'icône](Ressources/icone-1024.png)

## Jouer

Double-cliquer `build/Décoche.app` (la refaire : `outils/app.sh`), ou `open ~/claude-projects/decoche/build/Décoche.app`.
Tes apps sont masquées au lancement (le bureau est dégagé) et reviennent quand tu quittes.

- **← → ou Q D** : marcher sur le Dock (ta base) · **↑ ou Z** : sauter · **espace** : lancer un curseur · **échap** :
  le menu. Z Q S D comme dans les jeux (retour d'Erwan), pris par leur place sur le clavier : W A S D sur un QWERTY.
- **Le mini menu** (retours d'Erwan : « un menu plus clair pour échap le jeu », « quand je clique sur l'icône, un
  mini menu avec un bouton Jouer, et pareil quand la partie est perdue ») : un panneau de verre avec l'icône, à trois
  moments. Au lancement : **Jouer** (le monstre guette déjà ; le héros ne sort du Dock qu'après). Sur échap :
  Reprendre, Recommencer. À la fin, un instant après (le temps de voir la tête filer à la corbeille, ou le feu
  d'artifice) : le résultat et le temps, **Rejouer**. **Fermer** (⌘W) partout : le jeu s'efface mais Décoche reste
  dans le Dock (« quitter ne devrait pas enlever l'app du Dock, juste fermer ») ; un clic sur son icône le rouvre sur
  l'accueil. ⌘Q quitte vraiment. Dans le menu : ↑ ↓ (ou Z S) et espace, ou la souris.
- **La difficulté** (Erwan : « un segment control pour la difficulté ») : le contrôle segmenté du Mac dans le menu, à
  l'accueil et à la fin (← → ou la souris), retenu d'une partie à l'autre (`Difficulte.swift`). Facile : 30 coups,
  attaques plus espacées, laser chargé 1,2 s, bonus plus souvent ; Normal : 40 coups ; Difficile : 44 coups, attaques
  plus serrées, laser chargé 0,6 s, bonus plus rares (vie baissée le 24/10 quand le monstre a grandi, pour garder la
  durée : robot, 15 parties, facile 1 min 07, normal 15/15 en 1 min 54, difficile 12/15 en 2 min 47).
- **Le record** (Erwan, 24/10 : « un système de score, dans le sens un record, quelque chose qui représente un
  objectif » ; `Record.swift`) : l'objectif, c'est le chrono. Ton meilleur temps pour libérer l'encoche, gardé pour
  chaque difficulté ; avant ta première victoire, ta meilleure tentative (la plus grosse part de sa vie retirée). Le
  chrono court dans la vraie barre des menus, juste à droite de l'encoche où vit le monstre, et passe au rouge quand tu
  dépasses ton record (son menu le rappelle) ; « Record à battre : 1 min 46 » au début du combat ; l'accueil dit
  l'objectif de la difficulté choisie, la fin dit l'écart (« Nouveau record : 1 min 40, 6 s de mieux », « Il lui
  restait 28 % : ta meilleure tentative »). Pourquoi le temps : un combat de boss se mesure au temps qu'on met à le
  gagner (oser rester dessous, rattraper au vol, prendre les bons bonus), et le chrono est un objet du Mac.
- **Les bonus** ont leur bulle, dessinée par Erwan (24/10, Figma 129:293) : un disque de verre sombre dont le bord
  s'éclaire, une piste grise et une barre en bleu système qui se vide depuis midi, le temps qu'il reste avant qu'il
  s'en aille (9 s : « le côté éphémère du bonus »). Avant : un halo doré et flou, puis un anneau bleu (Erwan :
  « blury », « je testerais bien en bleu couleur OS »). Le membre perdu, qui est aussi « à reprendre », a la même. Les halos rouge (ses
  apps) et vert (tes membres perdus), essayés pour mieux les distinguer, ont été retirés : « j'aime pas du tout, c'était
  mieux avant ».
- **Le jeu ne bloque jamais le Mac** (Erwan s'est retrouvé coincé le 24/10) : si tu cliques ailleurs, il s'efface,
  se met en pause sur son menu et te rend tes apps ; un clic sur Décoche dans le Dock le ramène. Et la sortie ne dépend
  plus de la fin d'un fondu (qui n'arrive jamais quand l'app est en arrière-plan : la cause du blocage).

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
  deux coups). Sous tes pieds, tes curseurs : pleins en main, pâles quand ils sont partis. Ils ont rapetissé d'un
  quart le 24/10 (Erwan : « diminuer un peu la taille des curseurs ») ; la touche se juge à la pointe, avec une portée
  fixe, donc l'équilibre n'a pas bougé (15/15 en 1 min 53) ; les bonus gardent l'ancienne taille, pour se lire de loin.
- **Le monstre** fait corps avec l'encoche, dessiné par Erwan (24/10, Figma 124:214, en rouge le masque de
  l'encoche), à la taille de l'encoche : caché, une goutte qui perle sous l'encoche (des épaules concaves, comme un
  liquide), les yeux rapprochés ; sorti, un cou qui descend, des flancs à peine bombés, le fond rond un peu à gauche, les
  yeux cerclés de noir à cheval sur ses flancs ; une bouche rouge à deux crocs. Le jeu passe d'un dessin à l'autre selon
  sa sortie (les deux contours échantillonnés en 96 points). Il sort pour attaquer, puis se cache. Trop touché, il rentre
  plus tôt. Trois colères selon sa vie (40 coups de curseur en normal). Il est vivant (Erwan : « plus organique dans ses gestes, son
  comportement et sa mort ») : une chair à ressorts par-dessus la logique du jeu. Il sort en dépassant un peu sa course
  et se rattrape, se laisse aspirer en rentrant, respire (deux souffles mêlés, à volume constant), se penche vers toi avec
  retard, se ramasse avant de cracher puis se jette en avant ; touché, il se recroqueville, pâlit, plisse les yeux et
  ouvre la bouche ; il cligne des yeux, te suit du regard avec retard et jette des coups d'œil ailleurs. Vaincu : des
  convulsions qui ralentissent, il s'étire comme une goutte, se détache, tombe en gélatine, s'écrase, puis devient une
  flaque de gélatine posée à plat sur le Dock (Erwan, 24/10 : « là on dirait une brique ») : elle garde son volume,
  s'étale au choc, remonte, ondule, se tasse d'un côté et fond en s'étalant, avec deux derniers soubresauts ; un
  reflet sur son dos. Pour juger un mouvement : `--vitrine f.png --fond … --film 40 0.08` (une suite
  d'images de la même partie).
- **Il te balance tes apps d'en haut** : en cloche sur toi (la première là où tu vas), ou sur ce que tu as laissé sur
  le Dock (tes curseurs, un membre perdu : aller les chercher est un risque) ; une pluie d'icônes, en colonnes avec un
  trou pour passer, leurs ombres sur le Dock pour le voir venir, et rien d'autre pendant ce temps (retour d'Erwan :
  « on a le sentiment que c'est impossible à éviter ») ; elles s'écrasent sur le Dock ; furieux, le rayon de
  ses yeux balaie le Dock, à sauter (Erwan : « dommage qu'il soit inéluctable ») : pendant la charge, une ligne
  pointillée et des chevrons sur le Dock disent d'où il partira, toujours du bord le plus loin de toi ; il passe assez
  lentement pour être sauté ; et un curseur dans sa tête pendant qu'il charge l'aveugle et l'annule (« Aveuglé ! »). Les apps qui sortaient du Dock sont retirées (Erwan n'en était pas sûr).
- **Tes vies se voient sur toi** : chaque coup te fait perdre un membre, projeté loin sur le Dock. Pour qu'on voie
  qu'il se récupère (« on ne distingue pas que l'on peut récupérer un membre ») : posé, il se redresse et rebondit
  comme une app du Dock qui réclame ton attention, et ton héros garde sa place vide, une silhouette en pointillés qui
  pulse. Et parce qu'« on distingue mal que l'on peut récupérer un membre » (Erwan) : dès qu'il est projeté, il a le
  bulle des bonus, sa barre qui se vide (3,2 s pour le reprendre), et un fil en pointillés, fin et pâle (Erwan :
  « plus transparent, discret »), le relie à sa place vide sur le héros ; les deux premières fois, une bulle le dit : « Reprends ton bras ! ». Passe dessus pour le remettre, vite
  (il clignote, puis disparaît). **Sans jambes, tu te tasses sur le Dock**
  (plus lent, tu sautes moins haut) ; sans torse, la tête seule roule sur le Dock.
- **Les boosts de tes curseurs** (Erwan : « les bonus, je parle de boosts de notre arme, des curseurs ») : un bonus
  rebondit parfois sur ton Dock, dans sa bulle ; c'est le curseur lui-même, avec le dessin de son pouvoir (Erwan :
  « au lieu de ressembler à des apps, ça devrait être directement les curseurs ») : un grand curseur, un curseur dans
  une mire, la roue multicolore qui tourne, le curseur en feu, un curseur « +1 ». Ses apps à lui sont des
  projectiles : on ne les confond plus. Le membre de rechange est la place vide en pointillés, comme sur le héros quand
  il vient de perdre un membre, avec un « + » et le même battement (Erwan : « qu'on comprenne bien »). Passe dessus. Tu lances toujours tes curseurs, et tu vas toujours les reprendre, mais ils changent :
  - **Curseur géant** (10 s), comme quand on secoue la souris sur Mac : deux fois plus gros, frappe 3 fois plus fort,
    casse n'importe quelle app d'un coup.
  - **Viseur** (8 s) : tes curseurs vont le chercher, et te reviennent seuls dans la main. Erwan le préfère : il a
    remplacé le copier-coller (chaque lancer partait en trois), retiré du jeu le 24/10.
  - **Roue multicolore** (3 lancers) : ton curseur devient la roue d'attente, qui ondule en tournant comme un frisbee,
    mais lancée droit : à toi de viser (Erwan : la roue et le viseur se ressemblaient, tous deux allaient le chercher ;
    le viseur vise pour toi, la roue est le coup d'adresse) ; s'il la prend, il rame 3 s, figé dehors ; elle retombe en
    curseur normal.
  - **Curseur bazooka**, le bonus ++ (retour d'Erwan), plus rare : le curseur en feu dessiné par Erwan (bordé d'un
    dégradé rouge, or, orange, ses flammes derrière lui ; plus de pastille « ++ »), lancé tel quel : 2 roquettes ; il part lentement,
    accélère, explose au premier contact : 5 coups d'un coup, et toutes ses apps alentour cassées.
  - **+1** (une pastille ronde et rouge, dessinée par Erwan) : un curseur de plus pour 15 s (Erwan : « le 4e curseur devrait être temporaire »), doré sous tes pieds, qui
    clignote ses 3 dernières secondes ; à la fin, un curseur en main s'efface (ou un planté, ou le prochain qui revient).
    Et le **membre de rechange**, s'il t'en manque un.

  Le même boost ramassé deux fois dure plus longtemps.
- **Perdu : « À la corbeille »** (Erwan : la fin, ce n'est pas « avalé » ; puis « il devrait y avoir une
  animation ») : la Corbeille du Dock se soulève, la tête Finder vole en tournoyant et plonge dedans, la Corbeille
  tremble et se remplit, des boules de papier volent, avec le son du Mac « mettre à la corbeille » ; le monstre plisse
  les yeux, content de lui. **Gagné : « Encoche libérée »** (« le monstre tombe du notch ») : les yeux en croix, il se
  détache de l'encoche (qui redevient nette), tombe sur le Dock, rebondit en s'aplatissant, recrache tes apps et reste
  là, KO, en flaque (Erwan : « il devrait rester dead sur le Dock »). Pour les voir sans jouer : `--capture f.png --fin 1.3` (`--passif` pour la défaite).

## Comment ça tient sur le vrai bureau

- Une fenêtre sans bord, transparente, au-dessus de tout (même de la barre des menus, pour sortir de l'encoche), que
  la souris traverse (sauf menu ouvert). Dessous, ton vrai bureau, Aerial animé compris ; l'ancienne copie du fond en
  gros pixels (du temps où il le mangeait) est retirée.
- Le fond d'écran exact de l'écran (`Bureau.swift`) ne sert plus qu'aux captures : le choix du système dans
  `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` pour cet écran (une image, ou un **Aerial** :
  une image tirée de sa vidéo), sinon NSWorkspace ; cadré comme « Remplir l'écran ». Aucune autorisation demandée.
- L'encoche : `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` de NSScreen ; sans elles, une encoche de 196 pt de la
  hauteur de la barre des menus. Le monstre est à l'échelle de l'écran (×1 sur un MacBook, jusqu'à ×2,2).
- Propositions d'icône avec la vraie tête du Finder (Erwan veut la garder) : `swift outils/icone.swift Ressources toutes`
  → `Ressources/propositions/` (duel, finder, mascotte, et les variantes finder-* et duel-*) ; en choisir une :
  `swift outils/icone.swift Ressources gros-plan-furieux`. Erwan penche pour le gros plan, « trop gentil » : versions
  gros-plan-menace, gros-plan-furieux, gros-plan-ombre. Attention : le visage du Finder est une marque d'Apple (risque
  de refus à la publication sur l'App Store).
- L'icône, choisie par Erwan (24/10) : **le gros plan du duel**, passé ensuite sur le fond neutre du bureau clair
  (`duel-gros-plan-neutre`, par défaut de `swift outils/icone.swift Ressources`) : le monstre de l'encoche, au-dessus du
  héros (la vraie tête du Finder, le corps en tuiles d'apps) qui lui lance un curseur ; le gros plan d'origine, sur son
  ciel de fin de jour, reste dans les propositions. Les versions plus méchantes
  (gros-plan-menace, -furieux, -ombre) restent dans `Ressources/propositions/`.

## Pour vérifier sans rien afficher

```
swift build -c release
.build/release/Decoche --capture image.png --secondes 30
```
Le robot joue, avec un temps de réaction humain (0,3 s) : il esquive, saute le rayon, va rechercher ses membres et
ses curseurs, ramasse les bonus, lance sous le monstre. La console donne l'état (curseurs en main, coups reçus, membres
rattrapés, boost, bonus, apps en l'air) ; `--menu` ajoute le menu d'échap à l'image. Pour l'équilibre, mesurer des
parties entières (`--fin 0.05` donne la durée du combat). Mesures (écran 3440 × 1440, 20 parties, 24/10) : il gagne 19
fois sur 20, en 1 min 18 à 2 min 33 (médiane 1 min 45) ; puis, laser évitable et difficulté (15 parties chacune) :
facile 15/15 (médiane 1 min 12), normal 15/15 (1 min 50), difficile 12/15 (2 min 31). `--difficulte` impose un niveau.
Puis, roue sans guidage et « +1 » temporaire (vie baissée : 38 / 50 / 55) : normal 15/15 (1 min 46), difficile 12/15
(2 min 16). Sans le copier-coller, le combat raccourcissait de 12 % (le
viseur, plus souvent tiré, ramène les curseurs) : le monstre est passé de 52 à 58 coups. Le levier qui a le plus compté :
une zone de touche juste (une app qui frôle ne touche pas).

## La marque et les visuels du store (24/10)

Tout est dans le Figma « Décoche » (https://www.figma.com/design/zhNy021c6lq2pn3J9xXVLR) : pages Projet (le game
design), Branding, Mac App Store (les visuels à valider et les textes de la fiche), Couverture.

La direction (deuxième version, après « trop coloré, ça ne met pas en avant l'environnement de l'OS, le perso et
l'encoche ») : **le Mac est le décor et c'est lui qui raconte le jeu**. Des bureaux neutres comme ceux du Mac, la palette du
système (le noir de l'encoche, les graphites, le gris, le bleu de sélection) ; la couleur ne vient que des apps, donc du
héros et du Dock. Les textes sont portés par des éléments de macOS en SF Pro (notification, fenêtre d'informations,
Spotlight, alerte, fenêtre du Finder).

- **Le logotype** (`swift outils/marque.swift Ressources/marque` → SVG et PNG, couleur, noir, blanc) : Rubik Black
  (licence OFL, `Ressources/polices`), les lettres noires bordées de blanc comme le curseur du Mac ; le O, au centre du
  mot, est le monstre (deux yeux, le nez rouge) ; l'accent du É est un curseur qu'on décoche.
- **Les fonds d'écran de Décoche** (`swift outils/fonds.swift build/vitrine/fonds` : clair et graphite, en
  5760 × 3600) : neutres ; sur une image publique, pas d'Aerial ni de fond d'Apple.
- **La vitrine** (`Vitrine.swift`) : la partie jouée par le robot sur un MacBook à encoche de 1440 × 900 pt, rendue par
  Metal à ×2 (2880 × 1800, le format du Mac App Store) ou ×4 pour les gros plans, avec un Dock fait des apps d'Apple
  (pas d'apps tierces sur un visuel public), la barre des menus et l'encoche dessinées :
  ```
  .build/release/Decoche --vitrine f.png --fond build/vitrine/fonds/crepuscule.png --echelle 4 --secondes 40
  ```
  `--fin 1.3 [--passif]` pour une fin, `--boost geant|copie|viseur|roue|bazooka [--avant 1.25]` pour un boost ramassé
  juste avant (sa bulle dure 1,5 s). Sur un fond clair, la barre des menus écrit en noir et le Dock s'éclaircit.
  Le robot joue au hasard : on lance des séries, on choisit les instants (l'assemblage du héros, lui, est toujours le
  même).
- **Les visuels** (`swift outils/store.swift build/vitrine store/mac/fr` → `store/mac/fr/*.png`, 2880 × 1800) : le
  bureau avec le logotype et une notification ; le héros et sa fenêtre « Infos sur Héros » ; ses curseurs et Spotlight ;
  la pluie et l'alerte « Le monstre veut te lancer 12 apps » ; une fenêtre du Finder avec quatre boosts (le viseur à la
  place du copier-coller, retiré du jeu) ; les deux fins (une alerte, une notification). Les sources choisies sont
  écrites dans le script. Les bulles dorées du jeu se lisent mal sur le fond clair : le viseur est pris sur le graphite.
