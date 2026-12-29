// Panneau « Sans connexion » : garder le jeu, le mettre à jour, l'effacer.
{
const V = self.SKYFALL, JEU = "skyfall-jeu-", NOM = JEU + V.version, base = new URL("./", location).href;
const $ = id => document.getElementById(id), poids = Object.values(V.jeu).reduce((a, f) => a + f[0], 0), Mo = Math.round(poids / 1e6);
const possible = "serviceWorker" in navigator && "caches" in self && !!self.crypto?.subtle;
let reseau = navigator.onLine, occupe = false;

const complet = async k => !!(await (await caches.open(k)).match(base + "complet"));
const gardes = async () => { const l = []; for (const k of await caches.keys()) if (k.startsWith(JEU) && await complet(k)) l.push(k.slice(JEU.length)); return l; };
const joignable = async () => { try { const s = new AbortController(); setTimeout(() => s.abort(), 5000); return (await fetch("version.json?" + Date.now(), {cache: "no-store", signal: s.signal})).ok; } catch { return false; } };
const avis = t => { $("avis").textContent = t; $("avis").hidden = !t; };

async function montrer(message = "") {
  const b = $("garder"), e = $("etat");
  if (!possible) { b.hidden = true; e.textContent = "Ton navigateur ne permet pas de garder le jeu ici. Essaie avec Chrome ou Safari, hors navigation privée."; return; }
  const l = await gardes(), ajour = l.includes(V.version), vieux = l.find(v => v !== V.version);
  $("effacer").hidden = !l.length;
  b.hidden = ajour || !reseau;
  b.textContent = vieux ? "Mettre à jour le jeu" : "Garder le jeu ici";
  e.textContent = message || (ajour ? `Le jeu est gardé sur cet appareil, version ${V.version}. ` + (reseau ? "Tu as la dernière." : "Il faut du réseau pour savoir s'il existe une mise à jour.")
    : vieux ? (reseau ? `Tu as gardé la version ${vieux}. La ${V.version} est sortie (${Mo} Mo).` : `Version ${vieux} gardée. La mise à jour attendra le retour du réseau.`)
    : reseau ? `${Mo} Mo à télécharger une seule fois, de préférence en Wi-Fi.` : "Le jeu n'est pas encore gardé sur cet appareil. Reviens ici avec du réseau pour le télécharger.");
  avis(!reseau ? (l.length ? "Pas de connexion : tu peux jouer contre l'ordinateur." : "Pas de connexion. Le jeu n'est pas encore gardé ici.") : vieux && !ajour ? `Mise à jour ${V.version} disponible, section « Pas de réseau ? ».` : "");
}

const empreinte = async b => [...new Uint8Array(await crypto.subtle.digest("SHA-256", await b.arrayBuffer()))].map(x => x.toString(16).padStart(2, "0")).join("").slice(0, 16);

async function garder() {
  occupe = true;
  $("garder").disabled = true; $("barre").hidden = false;
  let fait = 0;
  const avance = () => { $("barre").value = fait / poids; $("etat").textContent = `Téléchargement : ${Math.round(fait / 1e6)} Mo sur ${Mo}. Laisse cette page ouverte.`; };
  try {
    await navigator.storage?.persist?.().catch(() => 0);
    const c = await caches.open(NOM);
    for (const [f, [taille, somme]] of Object.entries(V.jeu)) {
      if (await c.match(base + f)) { fait += taille; avance(); continue; }
      const r = await fetch(`${f}?neuf=${V.version}`, {cache: "no-store"});
      if (!r.ok) throw new Error("reseau");
      const lu = r.body.getReader(), bouts = [], avant = fait;
      for (;;) { const {done, value} = await lu.read(); if (done) break; bouts.push(value); fait += value.length; avance(); }
      fait = avant + taille;
      const b = new Blob(bouts, {type: r.headers.get("content-type")});
      // Un fichier abîmé ou d'une autre version n'est jamais gardé
      if (b.size !== taille || await empreinte(b) !== somme) throw new Error("fichier");
      await c.put(base + f, new Response(b, {headers: {"content-type": b.type, "content-length": taille}}));
    }
    await c.put(base + "complet", new Response(V.version));
    for (const k of await caches.keys()) if (k.startsWith(JEU) && k !== NOM) await caches.delete(k);
    await montrer("C'est bon. Le jeu s'ouvre maintenant sans connexion, avec le bouton Jouer.");
  } catch (err) {
    reseau = await joignable();
    await montrer(err.name === "QuotaExceededError" ? "Il n'y a plus assez de place sur l'appareil. Libère environ 100 Mo puis réessaie."
      : err.message === "fichier" ? "Une nouvelle version vient de sortir. Recharge la page puis réessaie."
      : "Téléchargement coupé. Ce qui est déjà reçu est gardé : relance quand le réseau revient.");
    $("garder").hidden = false;
  }
  $("barre").hidden = true; $("garder").disabled = false; occupe = false;
}

$("garder").onclick = garder;
$("effacer").onclick = async () => { for (const k of await caches.keys()) if (k.startsWith(JEU)) await caches.delete(k); montrer(`Effacé. ${Mo} Mo libérés.`); };
addEventListener("click", async e => {
  const a = e.target.closest?.("a[download],a[href='jouer/']");
  if (!a || reseau) return;
  if (!a.hasAttribute("download")) { if (possible && !(await gardes()).length) avis("Pas de connexion. Le jeu n'est pas encore gardé ici."); return; }
  e.preventDefault(); avis("Pas de connexion : ce téléchargement attendra le retour du réseau.");
});
const verifier = async () => { reseau = await joignable(); if (!occupe) montrer(); };
addEventListener("online", verifier); addEventListener("offline", verifier);
const iphone = /iPhone|iPad/.test(navigator.userAgent) || navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1;
$("ios").hidden = !iphone || matchMedia("(display-mode: standalone)").matches;
if (possible) navigator.serviceWorker.register("sw.js", {updateViaCache: "none"}).catch(() => {});
montrer(); verifier();
}
