# SKYFALL ARENA

Battle Royale 3D en ligne sur une île volante, fait avec Godot 4.5 (GDScript). Toutes les formes, les textures et les sons sont fabriqués par le projet.

- Jouer : https://azaldahmani-pixel.github.io/SKYFALL-ARENA/
- Android : `SKYFALL_ARENA.apk`
- Projet Godot : dossier `SKYFALL_ARENA_MOBILE` (ou le zip du même nom), à ouvrir avec Godot 4.5 Standard

## Version 0.3

- Jeu en ligne jusqu'à 10 joueurs : partie rapide, salon privé avec code, navigateur, Android et PC ensemble
- Baleine céleste au début du Battle Royale, 24 combattants
- Île agrandie : 14 lieux, 83 coffres, colonnes de vent vers tous les toits
- Forge céleste : pont, rempart et pilier de lumière
- Vol plané ou piqué, dirigeable
- Dégâts et vitesses réduits, coffres et sons refaits

## Jeu en ligne

Les appareils se connectent entre eux en WebRTC. Celui qui crée la partie en est l'hôte. La mise en relation passe par le service public PeerServer (`0.peerjs.com`), sans garantie de disponibilité. La variable d'environnement `SKYFALL_SIGNAL` permet d'utiliser un autre serveur, par exemple `ws://127.0.0.1:9000/peerjs`.

`addons/webrtc` contient la bibliothèque webrtc-native de Godot (licences dans le dossier).
