# À lancer après chaque export du jeu dans le dossier « jouer » du site :
#   python3 SKYFALL_ARENA_MOBILE/outils/version_site.py ../skyfallarena.github.io
# Écrit version.js et version.json, dont le site hors ligne et l'appli se servent pour connaître la dernière version.
import hashlib, json, pathlib, re, sys

projet = pathlib.Path(__file__).resolve().parents[1]
root = pathlib.Path(sys.argv[1]).resolve()
version = re.search(r'config/version="([^"]+)"', (projet / "project.godot").read_text()).group(1)
site = ["index.html", "accueil.html", "demo.html", "hors-ligne.js", "app.webmanifest"]
site += sorted(str(p.relative_to(root)) for p in (root / "images").iterdir() if p.suffix in (".webp", ".jpg", ".png", ".woff2"))
jeu = {f"jouer/{p.name}": [p.stat().st_size, hashlib.sha256(p.read_bytes()).hexdigest()[:16]] for p in sorted((root / "jouer").iterdir())}
(root / "version.js").write_text("self.SKYFALL=" + json.dumps({"version": version, "site": site, "jeu": jeu}, indent=0) + ";\n")
# Les applis 0.5.2 lisent encore version.json à l'ancienne adresse, dans le dépôt du projet
for dossier in (root, projet.parent):
    (dossier / "version.json").write_text(json.dumps({"version": version}) + "\n")
page = root / "index.html"
page.write_text(re.sub(r"SKYFALL ARENA, version [\d.]+", f"SKYFALL ARENA, version {version}", page.read_text()))
print(version, len(site), "fichiers du site,", round(sum(v[0] for v in jeu.values()) / 1e6), "Mo de jeu")
