// Testeur de pages web (HTML + JavaScript) pour oOTA — 12/11/2026
// Pourquoi : le jeu du serpent du 11/11 ne marchait pas (guillemets écrits \" , serpent bloqué, Game Over immédiat)
// et oOTA le « testait » avec des tests Python sans rapport. Ce testeur lance VRAIMENT le JavaScript de la page
// dans un faux navigateur (sans réseau, sans fichiers) et cherche les pannes classiques.
// Usage : node tester_web.js <page.html | script.js>
// Affiche une seule ligne JSON : {"statut":"ok|echec","resume":"...","details":[...]}
"use strict";
const fs = require("fs");
const vm = require("vm");

const chemin = process.argv[2];
const texte = fs.readFileSync(chemin, "utf8");
const estHtml = /<html|<body|<script|<canvas|<div/i.test(texte);
const details = [];
const graves = [];

// 1. Guillemets échappés hors d'une chaîne (cause n°1 de la panne du 11/11) : <div id=\"score\">
if (estHtml && /<[a-zA-Z][^<>]*=\s*\\["']/.test(texte)) graves.push('guillemets écrits \\" dans les balises HTML (ex. id=\\"x\\") : écrire des guillemets normaux "');

// 2. Récupérer le JavaScript
let scripts = [];
if (estHtml) {
  const re = /<script(\s[^>]*)?>([\s\S]*?)<\/script>/gi;
  let m;
  while ((m = re.exec(texte))) { if (!/\bsrc\s*=/.test(m[1] || "")) scripts.push(m[2]); }
} else scripts = [texte];
const ids = new Set();
if (estHtml) { const r = /\bid\s*=\s*["']([^"'\\]+)["']/g; let m; while ((m = r.exec(texte))) ids.add(m[1]); }

// 3. Vérifier la syntaxe
const code = scripts.join("\n;\n");
let syntaxeOk = true;
try { new vm.Script(code, { filename: "page.js" }); }
catch (e) { syntaxeOk = false; graves.push("erreur de syntaxe JavaScript : " + e.message); }

// 4. Faux navigateur
const alertes = [], erreurs = [], ecouteurs = {}, minuteries = [];
let rechargements = 0, idMin = 1;
const objetMuet = () => new Proxy(function () {}, {
  get: (c, p) => (p === Symbol.toPrimitive ? () => 0 : p in c ? c[p] : (c[p] = objetMuet())),
  set: (c, p, v) => { c[p] = v; return true; },
  apply: () => objetMuet()
});
function element(id) {
  const largeur = (texte.match(new RegExp('id=["\']' + id + '["\'][^>]*width=["\']?(\\d+)')) || [])[1];
  const hauteur = (texte.match(new RegExp('id=["\']' + id + '["\'][^>]*height=["\']?(\\d+)')) || [])[1];
  return {
    id, textContent: "", innerHTML: "", innerText: "", value: "", style: {}, dataset: {},
    width: +(largeur || 400), height: +(hauteur || 400),
    classList: { add() {}, remove() {}, toggle() {}, contains: () => false },
    getContext: () => objetMuet(), addEventListener: (t, f) => (ecouteurs[t] = ecouteurs[t] || []).push(f),
    removeEventListener() {}, appendChild() {}, removeChild() {}, setAttribute() {}, getAttribute: () => null,
    focus() {}, blur() {}, getBoundingClientRect: () => ({ left: 0, top: 0, width: 400, height: 400 })
  };
}
const elements = {};
const documentFaux = {
  getElementById: id => { if (!ids.has(id)) { erreurs.push('getElementById("' + id + '") : aucun élément avec cet id dans la page'); return null; } return (elements[id] = elements[id] || element(id)); },
  querySelector: () => element("x"), querySelectorAll: () => [], createElement: () => element("nouveau"),
  addEventListener: (t, f) => (ecouteurs[t] = ecouteurs[t] || []).push(f), removeEventListener() {},
  body: element("body"), documentElement: element("html"),
  location: { reload: () => { rechargements++; } }
};
const stockage = {};
const fenetre = {
  document: documentFaux, console: { log() {}, warn() {}, error: (...a) => erreurs.push("console.error : " + a.join(" ")), info() {} },
  alert: m => alertes.push(String(m)), confirm: () => false, prompt: () => null,
  setInterval: (f, d) => { minuteries.push({ f, d, rep: true, id: idMin }); return idMin++; },
  setTimeout: (f, d) => { minuteries.push({ f, d, rep: false, id: idMin }); return idMin++; },
  clearInterval: id => { const i = minuteries.findIndex(t => t.id === id); if (i >= 0) minuteries.splice(i, 1); },
  clearTimeout: id => { const i = minuteries.findIndex(t => t.id === id); if (i >= 0) minuteries.splice(i, 1); },
  requestAnimationFrame: f => { minuteries.push({ f, d: 16, rep: false, id: idMin, raf: true }); return idMin++; },
  cancelAnimationFrame() {}, performance: { now: () => Date.now() },
  localStorage: { getItem: k => (k in stockage ? stockage[k] : null), setItem: (k, v) => { stockage[k] = String(v); }, removeItem: k => delete stockage[k] },
  addEventListener: (t, f) => (ecouteurs[t] = ecouteurs[t] || []).push(f), removeEventListener() {},
  innerWidth: 1280, innerHeight: 800, Math, Date, JSON, Array, Object, String, Number, Promise
};
fenetre.window = fenetre; fenetre.self = fenetre; documentFaux.defaultView = fenetre;
fenetre.location = documentFaux.location;
const contexte = vm.createContext(fenetre);

function executer(f, quoi) {
  try { f(); } catch (e) { erreurs.push(quoi + " : " + (e && e.message ? e.message : e)); }
}
function faireTourner(n) {
  for (let i = 0; i < n; i++) {
    const enCours = minuteries.slice();
    for (const t of enCours) {
      if (!t.rep) { const k = minuteries.indexOf(t); if (k >= 0) minuteries.splice(k, 1); }
      executer(() => t.f(Date.now()), "pendant le jeu (minuterie)");
      if (erreurs.length > 5) return;
    }
  }
}
function touche(cle) {
  const ev = { key: cle, code: cle, keyCode: 0, preventDefault() {}, stopPropagation() {} };
  for (const t of ["keydown", "keypress", "keyup"]) for (const f of ecouteurs[t] || []) executer(() => f(ev), "touche " + cle);
}

let phase = "";
if (syntaxeOk) {
  executer(() => vm.runInContext(code, contexte, { timeout: 3000 }), "au chargement de la page");
  for (const t of ["DOMContentLoaded", "load"]) for (const f of ecouteurs[t] || []) executer(() => f({}), "au chargement (" + t + ")");
  const erreursChargement = erreurs.length;
  // 5. Sans rien toucher : la page ne doit ni planter ni afficher « perdu » toute seule
  faireTourner(40);
  if (alertes.length || rechargements) graves.push("sans aucune action du joueur, la page affiche déjà une alerte ou se recharge (" + (alertes[0] || "reload") + ") : la partie se termine toute seule");
  if (erreurs.length > erreursChargement) phase = "sans action";
  // 6. Avec des touches : la page doit réagir sans planter
  const avantTouches = erreurs.length;
  const aDesTouches = (ecouteurs.keydown || ecouteurs.keyup || ecouteurs.keypress);
  if (aDesTouches) {
    for (const k of ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft", " ", "Enter"]) { touche(k); faireTourner(3); }
  }
  if (erreurs.length > avantTouches) phase = phase || "avec les touches";
  details.push("minuteries actives : " + minuteries.length + ", écouteurs : " + Object.keys(ecouteurs).join(", ") || "aucun");
}
for (const e of erreurs.slice(0, 5)) graves.push(e);

const r = graves.length
  ? { statut: "echec", resume: graves.length + " problème(s) dans la page : " + graves[0], details: graves.slice(0, 6).concat(details) }
  : { statut: "ok", resume: "page testée dans un faux navigateur : syntaxe correcte, chargement sans erreur, pas de fin de partie toute seule, touches sans erreur" + (scripts.length ? "" : " (aucun script)"), details };
process.stdout.write(JSON.stringify(r) + "\n");
