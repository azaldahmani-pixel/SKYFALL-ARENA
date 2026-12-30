# SKYFALL ARENA

Battle Royale 3D en ligne sur une île volante, fait avec Godot 4.5 (GDScript). Toutes les formes, les textures et les sons sont fabriqués par le projet.

- Jouer : https://skyfallarena.github.io/
- Android : https://skyfallarena.github.io/SKYFALL_ARENA.apk
- Windows : https://skyfallarena.github.io/SKYFALL_ARENA_PC.zip (tout extraire, puis ouvrir `SKYFALL_ARENA.exe`)
- Mac (Apple Silicon et Intel) : https://skyfallarena.github.io/SKYFALL_ARENA_MAC.zip
- Linux (64 bits) : https://skyfallarena.github.io/SKYFALL_ARENA_LINUX.tar.gz
- Projet Godot : dossier `SKYFALL_ARENA_MOBILE` (ou le zip du même nom), à ouvrir avec Godot 4.5 Standard

## Version 0.5.4

Qualité Fluide, pour les téléphones modestes :

- Le jeu calcule 30 fois par seconde et glisse entre deux positions à l'image (`fighter.gd`, `present`)
- Décor fondu par secteur, et deux horizons simplifiés par quartier (`outils/cuisson.gd` écrit `ile.scn`, `decor.scn` et `decor_leger.scn`)
- Interface dessinée depuis une seule planche (`outils/planche.gd`)
- Palier de 40 ou 45 images par seconde avant celui de 30, si l'écran est à 120 ou 90 Hz

## Version 0.5.3

- Versions Mac et Linux. `.github/workflows/essai_mac.yml` ouvre la version Mac publiée sur un vrai Mac et y joue une partie
- Nouvelle adresse : le site publié est dans le dépôt `SkyfallArena/SkyfallArena.github.io`, le projet Godot reste ici
- Les pages de ce dépôt renvoient vers la nouvelle adresse. `version.json` prévient les applis 0.5.2 : ne pas l'enlever

## Version 0.5.2

- Site et jeu utilisables sans connexion : bouton « Garder le jeu ici », reprise après une coupure, mise à jour annoncée
- Appli et version Windows : annonce d'une nouvelle version dans le lobby

Après chaque export dans le dossier `jouer` du site : `python3 SKYFALL_ARENA_MOBILE/outils/version_site.py ../skyfallarena.github.io` (la version vient de `project.godot`).

## Version 0.5.1

- Bien plus fluide : moteur physique Jolt, adversaires lointains calculés moins souvent, un seul dessin par objet, ciel et sol allégés sur téléphone
- Réglage automatique : la netteté de la 3D, puis le rythme, s'adaptent à l'appareil
- Effets préparés pendant le chargement, pour éviter les saccades au premier tir
- Version Windows : plein écran (F11), bouton pour quitter
- Réglages : affichage des images par seconde

## Version 0.4

- Île bien plus grande : 21 lieux, 13 milieux qui changent le ciel, le sol, les sons et les règles
- Six reliques : Ailes d'Icare, Égide miroir, Cœur de comète, Voile du Néant, Sablier d'Éon, Étoile noire
- Sprint : 10 secondes de course, 10 secondes de récupération
- Nouvelles animations de marche, de course et de sortie d'arme
- Interface refaite, icônes dessinées pour le jeu, écran des reliques
- Décor lointain simplifié pour les petits téléphones

## Jeu en ligne

Les appareils se connectent entre eux en WebRTC. Celui qui crée la partie en est l'hôte. La mise en relation passe par le service public PeerServer (`0.peerjs.com`), sans garantie de disponibilité. La variable d'environnement `SKYFALL_SIGNAL` permet d'utiliser un autre serveur, par exemple `ws://127.0.0.1:9000/peerjs`.

`addons/webrtc` contient la bibliothèque webrtc-native de Godot (licences dans le dossier).
