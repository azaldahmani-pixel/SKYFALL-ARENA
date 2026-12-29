// Garde le site et le jeu sur l'appareil pour les ouvrir sans connexion.
importScripts("version.js");
const V = self.SKYFALL, SITE = "skyfall-site-" + V.version, JEU = "skyfall-jeu-", FINI = "complet";
const base = new URL("./", self.location).href;

self.addEventListener("install", e => e.waitUntil((async () => {
  const c = await caches.open(SITE);
  await c.addAll(V.site.map(u => new Request(u, {cache: "reload"})));
  await self.skipWaiting();
})()));

self.addEventListener("activate", e => e.waitUntil((async () => {
  // L'ancien jeu reste jouable tant que le nouveau n'est pas entièrement téléchargé
  for (const k of await caches.keys()) if (k.startsWith("skyfall-site-") && k !== SITE) await caches.delete(k);
  await self.clients.claim();
})()));

const complet = async nom => (await caches.has(nom)) && !!(await (await caches.open(nom)).match(base + FINI));

const chercher = async (requete, delai) => {
  if (!delai) return fetch(requete);
  const stop = new AbortController(), t = setTimeout(() => stop.abort(), delai);
  try { return await fetch(requete.url, {signal: stop.signal, cache: "no-cache"}); } finally { clearTimeout(t); }
};

async function jeu(chemin, requete) {
  const cle = base + chemin;
  if (await complet(JEU + V.version)) {
    const r = await (await caches.open(JEU + V.version)).match(cle);
    if (r) return r;
  }
  try {
    const r = await fetch(requete);
    if (r.ok) return r;
    throw new Error(r.status);
  } catch (err) {
    for (const k of (await caches.keys()).reverse()) if (k.startsWith(JEU) && await complet(k)) {
      const r = await (await caches.open(k)).match(cle);
      if (r) return r;
    }
    throw err;
  }
}

async function site(chemin, requete, page) {
  const c = await caches.open(SITE), cle = base + chemin;
  if (!page) { const r = await c.match(cle); if (r) return r; return fetch(requete); }
  // Les pages : d'abord le réseau pour avoir la dernière version, sinon la copie (réseau trop faible compris)
  const copie = await c.match(cle);
  try {
    const r = await chercher(requete, copie ? 4000 : 0);
    if (r.ok || !copie) return r;
  } catch (err) { if (!copie) { const a = await c.match(base + "index.html"); if (a) return a; throw err; } }
  return copie;
}

self.addEventListener("fetch", e => {
  const u = new URL(e.request.url);
  if (e.request.method !== "GET" || !u.href.startsWith(base)) return;
  let chemin = u.href.slice(base.length).split(/[?#]/)[0];
  if (/\.(apk|zip|mp4)$/.test(chemin) || /^(sw\.js|version\.js(on)?)$/.test(chemin)) return;
  if (chemin === "" || chemin.endsWith("/")) chemin += "index.html";
  if (chemin === "jouer") chemin = "jouer/index.html";
  // Le téléchargement volontaire doit toujours passer par le réseau
  if (u.searchParams.has("neuf")) return;
  e.respondWith(chemin.startsWith("jouer/") ? jeu(chemin, e.request) : site(chemin, e.request, e.request.mode === "navigate"));
});
