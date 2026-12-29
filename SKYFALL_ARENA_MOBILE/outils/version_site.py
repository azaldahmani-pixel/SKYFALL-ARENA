# À lancer après chaque export du jeu dans « jouer » : python3 SKYFALL_ARENA_MOBILE/outils/version_site.py
# Écrit version.js et version.json, dont le site hors ligne et l'appli se servent pour connaître la dernière version.
import hashlib, json, pathlib, re

root = pathlib.Path(__file__).resolve().parents[2]
version = re.search(r'config/version="([^"]+)"', (root / "SKYFALL_ARENA_MOBILE/project.godot").read_text()).group(1)
site = ["index.html", "accueil.html", "demo.html", "hors-ligne.js", "app.webmanifest"]
site += sorted(str(p.relative_to(root)) for p in (root / "images").iterdir() if p.suffix in (".webp", ".jpg", ".png", ".woff2"))
jeu = {f"jouer/{p.name}": [p.stat().st_size, hashlib.sha256(p.read_bytes()).hexdigest()[:16]] for p in sorted((root / "jouer").iterdir())}
(root / "version.js").write_text("self.SKYFALL=" + json.dumps({"version": version, "site": site, "jeu": jeu}, indent=0) + ";\n")
(root / "version.json").write_text(json.dumps({"version": version}) + "\n")
page = root / "index.html"
page.write_text(re.sub(r"SKYFALL ARENA, version [\d.]+", f"SKYFALL ARENA, version {version}", page.read_text()))
print(version, len(site), "fichiers du site,", round(sum(v[0] for v in jeu.values()) / 1e6), "Mo de jeu")
