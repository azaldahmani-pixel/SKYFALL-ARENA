SKYFALL ARENA — Battle Royale 3D (Godot 4)

CONTENU
- Île flottante : ville, forêt, ruines, tour centrale, plateformes et tremplins
- 14 bots, largage en planeur, zone qui rétrécit, dernier survivant
- 4 armes, bouclier, soins, dash et onde de choc
- Lobby avec danse, mini-carte, commandes PC et tactiles
Le multijoueur en ligne n'est pas encore fait : les adversaires sont des bots.

OUVRIR LE PROJET SUR PC
1. Décompresser l'archive.
2. Ouvrir Godot 4.3 ou plus récent, puis « Importer ».
3. Choisir le fichier project.godot.
4. Appuyer sur F5 pour jouer.

COMMANDES PC
ZQSD : bouger        Souris : viser       Clic gauche : tirer
Espace : sauter      Shift : dash         E : onde de choc
Échap : libérer la souris

COMMANDES ANDROID
Côté gauche : joystick     Côté droit : glisser pour regarder
Boutons FEU, SAUT, DASH, ONDE

ARMES (de la plus faible à la plus forte)
Pistolet, Fusil à impulsion, Canon plasma, Rayon stellaire
Les meilleures armes sont en haut de la tour centrale.

FICHIERS
scripts/game.gd     règles de la partie, zone, butin
scripts/island.gd   carte
scripts/fighter.gd  déplacements, armes, pouvoirs
scripts/player.gd   caméra et commandes du joueur
scripts/bot.gd      intelligence des bots
scripts/hud.gd      interface et boutons tactiles
scripts/model.gd    personnage et animations
