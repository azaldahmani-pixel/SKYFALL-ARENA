SKYFALL ARENA - version 0.5.4
===========================
Battle Royale 3D fait avec Godot 4 (version Standard, 4.5 conseillée).

OUVRIR LE PROJET SUR PC
1. Décompresse SKYFALL_ARENA_MOBILE.zip.
2. Dans Godot : Importer, puis choisis project.godot.
3. Touche F5 pour jouer.

SANS CONNEXION
Tous les modes marchent contre l'ordinateur. Seul "Jouer en ligne" demande internet.

MODES
Battle Royale (24 combattants), 2v2, 3v3, 5v5 (premier à 3 manches).
En ligne jusqu'à 10 joueurs ; les places vides sont prises par l'ordinateur.

COMMANDES CLAVIER
ZQSD bouger - Maj sprinter (10 s, puis 10 s de souffle) - Souris viser
Clic gauche tirer ou se soigner - Clic droit viser
Espace sauter, planer, piquer - A grappin - G dash - F onde de choc
T relique - C pont - V rempart - X pilier
E ouvrir ou ramasser - R recharger - 1 à 5 ou molette changer d'objet
M carte - Échap libérer la souris - F11 plein écran (Mac : Ctrl + Cmd + F)

TÉLÉPHONE
Joystick à gauche (pousse au-delà du cercle, vers le haut, pour sprinter),
glisser à droite pour regarder, boutons pour le reste.
Si ça rame : Réglages, Qualité graphique, FLUIDE. Le jeu ajuste ensuite la
netteté tout seul. IMAGES PAR SECONDE affiche la vitesse pendant la partie.

OÙ MODIFIER QUOI (dossier scripts)
items.gd      armes, soins, raretés
skins.gd      personnages            gliders.gd   planeurs
island.gd, regions.gd, contrees.gd   la carte
fluidite.gd   réglage automatique   ecran.gd     plein écran sur PC
miseajour.gd  annonce d'une nouvelle version
biomes.gd     couleurs, ciel et règle de chaque milieu
reliques.gd   les six reliques
sky.gd        ciel et lumière
fighter.gd    vie, tir, grappin      bot.gd       ordinateur
game.gd       règles et zone         hud.gd       interface en partie
lobby.gd      lobby et boutique      save.gd      pièces, défis, réglages
outils/cuisson.gd refabrique l'île (assets/ile.scn) : à relancer après toute
modification de la carte.
assets/matiere*.gdshader : la matière de tous les modèles (belle et fluide).
outils/images.gd refait les images de l'interface à partir des modèles 3D.

Tout est fabriqué par le code : aucun modèle 3D ni son extérieur.
Police Exo 2 : licence libre SIL OFL (assets/police/LICENCE_EXO2.txt).
