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
// (nuit du 13/11, essai 3) des parties rejouées À NEUF, chacune dans un autre passage du testeur : voir l'étape 7
const scenario = process.env.TESTER_SCENARIO || "";
// Sécurité : « vm » n'est PAS une prison (la page, écrite par un modèle, peut remonter à « process » par setTimeout.constructor(…)
// et écrire des fichiers ou lancer des commandes). Le vrai test tourne donc dans un Node isolé par le modèle de permissions
// (lecture de ces deux fichiers seulement : ni écriture, ni commande, ni thread). Ce processus-ci ne fait que le lancer.
// Sans modèle de permissions (vieux Node), le test tourne sur place comme avant.
const FLAG_PERM = process.allowedNodeEnvironmentFlags.has("--permission") ? "--permission" : (process.allowedNodeEnvironmentFlags.has("--experimental-permission") ? "--experimental-permission" : "");
if (FLAG_PERM && !process.env.OOTA_TESTEUR_ISOLE) {
  const { spawnSync } = require("child_process"), path = require("path");
  const iso = s => {
    const p = spawnSync(process.execPath, [FLAG_PERM, "--allow-fs-read=" + __filename, "--allow-fs-read=" + path.resolve(chemin), __filename, chemin],
      { env: Object.assign({}, process.env, { OOTA_TESTEUR_ISOLE: "1", TESTER_SCENARIO: s }), encoding: "utf8", timeout: 20000 });
    return String(p.stdout || "").trim().split("\n").pop();
  };
  let r;
  try { r = JSON.parse(iso(scenario)); } catch (e) { r = { statut: "erreur", resume: "test de la page impossible (processus isolé) : " + e.message, details: [] }; }
  if (r.rejouer) {   // parties rejouées à neuf (pause, mur) : chacune dans son propre processus isolé
    const extra = [];
    for (const s of ["pause", "mur"]) {
      try { for (const g of JSON.parse(iso(s)).graves || []) extra.push(g); } catch (e) { r._details.push("partie rejouée « " + s + " » impossible : " + e.message); }
    }
    if (extra.length) {
      const g = r._graves.concat(extra);
      r = { statut: "echec", resume: g.length + " problème(s) dans la page : " + g[0], details: g.slice(0, 6).concat(r._details) };
    } else { delete r.rejouer; delete r._graves; delete r._details; }
  }
  process.stdout.write(JSON.stringify(r) + "\n");
  process.exit(0);
}
const texte = fs.readFileSync(chemin, "utf8");
const estHtml = /<html|<body|<script|<canvas|<div/i.test(texte);
const details = [];
const graves = [];

// 1. Guillemets échappés hors d'une chaîne (cause n°1 de la panne du 11/11) : <div id=\"score\">
if (estHtml && /<[a-zA-Z][^<>]*=\s*\\["']/.test(texte)) graves.push('guillemets écrits \\" dans les balises HTML (ex. id=\\"x\\") : écrire des guillemets normaux "');

// 1 bis. Touches inversées (Serpent.html de Goose, 12/11/2026 à 11 h 31) : « case 'ArrowUp': if (direction.y !== 0) »
// -> le serpent ne peut JAMAIS tourner (et « bas » = demi-tour). Le bon test est « === 0 » (on ne tourne que
// perpendiculairement). On regarde chaque « case 'Arrow…' » jusqu'au « break » suivant.
{
  const re = /case\s*['"](ArrowUp|ArrowDown|ArrowLeft|ArrowRight)['"]\s*:([\s\S]*?)break/g;
  let m;
  const inverses = [];
  while ((m = re.exec(texte))) {
    const axe = /Up|Down/.test(m[1]) ? "y" : "x";
    if (new RegExp("\\.\\s*" + axe + "\\s*!==?\\s*0").test(m[2])) inverses.push(m[1]);
  }
  // 20/11/2026 (oota_jeu_serpent_v2) : la même erreur écrite avec des if (« e.key === 'ArrowUp' && direction.y !== 0 »), sur UNE
  // seule flèche : le serpent qui va à droite ne pouvait plus monter. Tester la direction sur son propre axe avec « !== 0 » est
  // toujours faux (on ne tourne que perpendiculairement), même pour une seule touche.
  const reIf = /['"](ArrowUp|ArrowDown|ArrowLeft|ArrowRight)['"]\s*\)?\s*&&\s*\(?\s*[\w.$]*\.([xy])\s*!==?\s*0\b/g;
  while ((m = reIf.exec(texte))) {
    const axe = /Up|Down/.test(m[1]) ? "y" : "x";
    if (m[2] === axe && !inverses.includes(m[1])) inverses.push(m[1]);
  }
  if (inverses.length >= 1) graves.push("touches inversées (" + inverses.join(", ") + ") : le code teste « direction." + "y !== 0 » au lieu de « === 0 », donc le serpent ne peut jamais tourner. Écrire : case 'ArrowUp': if (direction.y === 0) …");
}

// 1 ter. Plateau en cases (div créées en boucle) sans mise en grille : les cases s'empilent en une seule colonne
if (/createElement\(\s*['"]div['"]\s*\)/.test(texte) && /\bfor\s*\(/.test(texte) && /cell|case|tile/i.test(texte)
    && !/display\s*:\s*(inline-)?grid|grid-template|gridTemplate|display\s*:\s*(inline-)?flex[\s\S]{0,200}flex-wrap|flexWrap|inline-block|float\s*:/i.test(texte))
  graves.push("le plateau est fait de cases <div> mais rien ne les range en grille (pas de « display: grid ») : elles s'empilent en une seule colonne. Ajouter : #grid { display: grid; grid-template-columns: repeat(20, 20px); }");

// 1 quater. Page coupée (12/11, 12 h 24 : la réponse de phi4 s'arrêtait au milieu du script, faute de longueur ;
// le testeur ne trouvait alors « aucun script » et disait ok)
if (estHtml) {
  const ouverts = (texte.match(/<script\b/gi) || []).length, fermes = (texte.match(/<\/script>/gi) || []).length;
  if (ouverts > fermes) graves.push("la page est COUPÉE : il y a " + ouverts + " <script> mais " + fermes + " </script>, le code s'arrête au milieu (réponse trop longue ?). Renvoyer la page COMPLÈTE, jusqu'à </html>, en plus court");
  else if (/<html/i.test(texte) && !/<\/html>/i.test(texte)) graves.push("la page est COUPÉE : pas de </html> à la fin. Renvoyer la page complète");
}

// 1 quinquies. Jeu trop rapide (12/11, 15 h 37 : boucle requestAnimationFrame sans mesure du temps,
// le serpent avançait d'une case à chaque image, environ 60 fois par seconde, injouable)
{
  const raf = /requestAnimationFrame\s*\(\s*(\w+)\s*\)/.exec(texte);
  if (raf && !/setInterval|setTimeout|performance\.now|Date\.now/.test(texte)
      && new RegExp("function\\s+" + raf[1] + "\\s*\\(\\s*\\)").test(texte))
    graves.push("le jeu va BEAUCOUP trop vite : la boucle « " + raf[1] + " » est relancée par requestAnimationFrame à chaque image de l'écran (environ 60 fois par seconde) et rien ne mesure le temps qui passe. Un humain ne peut pas jouer à cette vitesse");
}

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
catch (e) {
  syntaxeOk = false;
  // (13/11, essai de l'équipe) « Unexpected token '}' » sans dire OÙ : 3 corrections perdues. On montre la ligne fautive
  // et ses voisines (le texte exact, pour que le modèle la retrouve), et le nombre d'accolades { } s'il ne tombe pas juste.
  let ou = "";
  const m = /page\.js:(\d+)/.exec(String(e.stack || ""));
  if (m) {
    const n = +m[1], lignes = code.split("\n");
    ou = " — vers la ligne : « " + (lignes[n - 1] || "").trim() + " » (avant : « " + (lignes[n - 2] || "").trim() + " », après : « " + (lignes[n] || "").trim() + " »)";
  }
  const sans = code.replace(/\/\/[^\n]*|\/\*[\s\S]*?\*\//g, "").replace(/`(?:\\.|[^`\\])*`|'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*"/g, '""');
  const ouv = (sans.match(/\{/g) || []).length, fer = (sans.match(/\}/g) || []).length;
  const acc = ouv !== fer ? ". Il y a " + ouv + " « { » pour " + fer + " « } » : " + (fer > ouv ? "une accolade fermante EN TROP (souvent un bloc remplacé qui a gardé la fin d'une fonction)" : "une accolade fermante MANQUANTE") : "";
  graves.push("erreur de syntaxe JavaScript : " + e.message + ou + acc);
}
// 3 bis. (nuit du 13/11, essai 2 d'oOTA) une fonction APPELÉE mais jamais écrite (checkBestScore()) : le test ne la voit
// qu'au moment où elle sert (ici : quand le serpent mange), donc souvent jamais. On la cherche dans le texte du code.
// Pas pour une page qui charge d'autres scripts (<script src=…>) : la fonction peut y être écrite.
if (syntaxeOk && !(estHtml && /<script[^>]*\bsrc\s*=/i.test(texte))) {
  const connus = new Set("if for while switch catch throw function return typeof new do else with super import await yield async void delete in of instanceof alert confirm prompt setInterval setTimeout clearInterval clearTimeout requestAnimationFrame cancelAnimationFrame parseInt parseFloat isNaN isFinite Number String Boolean Array Object Date Error Symbol Map Set WeakMap Promise RegExp encodeURIComponent decodeURIComponent fetch eval structuredClone BigInt Image Audio Event KeyboardEvent CustomEvent queueMicrotask require".split(" "));
  const sansTextes = code.replace(/\/\/[^\n]*|\/\*[\s\S]*?\*\//g, " ").replace(/`(?:\\.|[^`\\])*`|'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*"/g, '""');
  const noms = new Set([...sansTextes.matchAll(/(?<![.\w$])([A-Za-z_$][\w$]*)\s*\(/g)].map(m => m[1]).filter(n => !connus.has(n)));
  const manquantes = [...noms].filter(n => {
    const e = n.replace(/\$/g, "\\$");
    if (new RegExp("\\bfunction\\s*\\*?\\s*" + e + "\\b|\\b(?:const|let|var|class)\\s+" + e + "\\b|(?<![.\\w$])" + e + "\\s*\\([^()]*\\)\\s*\\{").test(sansTextes)) return false;
    // le nom apparaît ailleurs que devant « ( » (paramètre, variable, propriété…) : on ne sait pas, on ne dit rien
    return !new RegExp("(?<![\\w$])" + e + "(?![\\w$])(?!\\s*\\()").test(sansTextes);
  });
  // (essai 4) qwen3:14b a écrit « foodCell.style.gridRow起点 » : des caractères chinois dans un nom, la pomme se plaçait mal
  const bizarres = [...new Set((sansTextes.match(/[\w$]*[぀-ヿ㐀-鿿가-힯＀-￯][\w$぀-ヿ㐀-鿿가-힯]*/g) || []))];
  if (bizarres.length) graves.push("caractères chinois ou japonais dans le code : « " + bizarres.slice(0, 3).join(" », « ") + " » (faute de frappe du modèle). Écris le nom en lettres normales (ex. gridRowStart)");
  // (essai 6) « const bestScore = localStorage.getItem(…) » jamais mis à jour : après un record, une partie plus faible l'écrasait
  for (const m of sansTextes.matchAll(/\bconst\s+([\w$]+)\s*=[^;\n]*localStorage\.getItem\(\s*""/g)) {
    const nomVar = m[1];
    if (/localStorage\.setItem\(/.test(sansTextes) && new RegExp(">\\s*" + nomVar.replace(/\$/g, "\\$") + "\\b").test(sansTextes))
      graves.push("le meilleur score est lu UNE seule fois au chargement (« const " + nomVar + " ») et n'est jamais mis à jour : après un record, une partie plus faible l'écrase et le record BAISSE. Écris « let " + nomVar + " », et quand tu enregistres un record, fais aussi « " + nomVar + " = score; »");
  }
  if (manquantes.length) graves.push("fonction(s) APPELÉE(S) mais jamais écrite(s) : " + manquantes.slice(0, 4).map(n => n + "()").join(", ") + ". Le jeu plantera au moment où elle sert. Écris-la, ou retire l'appel");
}

// 4. Faux navigateur
// horloge simulée : avance de 150 ms à chaque tour de faireTourner, pour Date.now(), performance.now() et requestAnimationFrame
let horloge = Date.now();
class FauxDate extends Date { constructor(...a) { a.length ? super(...a) : super(horloge); } static now() { return horloge; } }
const alertes = [], erreurs = [], ecouteurs = {}, minuteries = [];
let rechargements = 0, idMin = 1, toursJoues = 0;
// (nuit du 13/11, essai 2) addEventListener rappelé à CHAQUE touche (initGame() relancé par chaque flèche) : les écouteurs
// doublaient à chaque touche et le test restait bloqué 30 s. Au-delà de 40 écouteurs du même type, on arrête et on le dit.
let tropEcouteurs = "";
function ajouterEcouteur(t, f) {
  const l = (ecouteurs[t] = ecouteurs[t] || []);
  if (l.length >= 40) { tropEcouteurs = tropEcouteurs || t; return; }
  l.push(f);
}
const objetMuet = () => new Proxy(function () {}, {
  get: (c, p) => (p === Symbol.toPrimitive ? () => 0 : p in c ? c[p] : (c[p] = objetMuet())),
  set: (c, p, v) => { c[p] = v; return true; },
  apply: (c, t, args) => { changements++; noterTexte(args && args[0]); return objetMuet(); }   // dessin sur un canvas (fillText compris)
});
// textes affichés (fillText, textContent, innerHTML…) : sert à voir « Game Over » écrit sans alert() (12/11, 15 h 45)
const textesAffiches = [];
const FIN_PARTIE = /game\s*over|perdu|fin de (la )?partie|you lose|partie termin/i;
// compteur de vies affiché (« Vies : 4 ») : sert à voir une vie perdue sans « Game Over » (nuit du 12/11)
const viesVues = [];
function noterTexte(v) {
  if (typeof v !== "string") return;
  if (FIN_PARTIE.test(v)) textesAffiches.push(v.slice(0, 60));
  const mv = /\b(?:vies?|lives?)\b\s*[:=]?\s*(\d+)/i.exec(v); if (mv) viesVues.push(+mv[1]);
}
function element(id) {
  const largeur = (texte.match(new RegExp('id=["\']' + id + '["\'][^>]*width=["\']?(\\d+)')) || [])[1];
  const hauteur = (texte.match(new RegExp('id=["\']' + id + '["\'][^>]*height=["\']?(\\d+)')) || [])[1];
  const o = {
    textContent: "", innerHTML: "", innerText: "", value: "", style: {}, dataset: {}, className: "",
    width: +(largeur || 400), height: +(hauteur || 400),
    // 01/12/2026 : les classes sont retenues (pour comparer l'état affiché d'un clic à l'autre) ; contains reste « false » comme avant
    _classes: new Set(),
    classList: { add(...c) { c.forEach(x => o._classes.add(x)); }, remove(...c) { c.forEach(x => o._classes.delete(x)); }, toggle(x) { if (o._classes.has(x)) o._classes.delete(x); else o._classes.add(x); }, contains: () => false },
    getContext: () => objetMuet(), addEventListener: ajouterEcouteur,
    removeEventListener() {}, appendChild() {}, removeChild() {}, setAttribute() {}, getAttribute: () => null,
    focus() {}, blur() {}, getBoundingClientRect: () => ({ left: 0, top: 0, width: 400, height: 400 })
  };
  // un id donné par le code (cell.id = "3-4" sur un élément créé) est retrouvable ensuite par getElementById
  let monId = id;
  Object.defineProperty(o, "id", { get: () => monId, set: v => { monId = String(v); elements[monId] = o; idsCrees.add(monId); }, enumerable: true });
  // chaque changement visible (classe, texte, style) est compté : sert à voir si le jeu BOUGE encore (12/11, 11 h 40)
  o.style = new Proxy({}, { set: (c, p, v) => { changements++; c[p] = v; return true; } });
  // 20/11/2026 (banc v9) : « Vies : <span id="lives-display">5</span> » : le code n'écrit que « 4 » dans l'élément. Le testeur ne
  // voyait jamais les vies (il cherchait « Vies : 4 » dans le texte) : tous ses contrôles des vies passaient à tort. Un nombre écrit
  // dans un élément dont l'id parle de vies compte aussi.
  return new Proxy(o, { set: (c, p, v) => { if (p !== "id") changements++; if (compterChiffres && /text|html|value/i.test(String(p)) && /\d/.test(String(v))) chiffresEcritsApresClic++; if (/text|html/i.test(String(p))) { noterTexte(v); if (/vie|live/i.test(String(monId)) && /^\s*-?\d+\s*$/.test(String(v))) viesVues.push(+v); } c[p] = v; return true; } });
}
const idsCrees = new Set();
let changements = 0;
// 23/11/2026 (test en vrai, oOTA) : « rajoute un texte qui compte les clics » -> phi4 a ajouté <div id="clics">Clics : 0</div> SANS code
// qui compte, et a écrit « il s'incrémente à chaque clic » ; le test disait « aucun défaut ». Un compteur affiché doit CHANGER quand on clique.
let compterChiffres = false, chiffresEcritsApresClic = 0;
const elements = {};
const documentFaux = {
  getElementById: id => { if (idsCrees.has(String(id))) return elements[id]; if (!ids.has(id)) { erreurs.push('getElementById("' + id + '") : aucun élément avec cet id dans la page'); return null; } return (elements[id] = elements[id] || element(id)); },
  querySelector: () => element("x"), querySelectorAll: () => [], createElement: () => element("nouveau"),
  addEventListener: ajouterEcouteur, removeEventListener() {},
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
  cancelAnimationFrame() {}, performance: { now: () => horloge },
  localStorage: { getItem: k => (k in stockage ? stockage[k] : null), setItem: (k, v) => { stockage[k] = String(v); }, removeItem: k => delete stockage[k] },
  addEventListener: ajouterEcouteur, removeEventListener() {},
  innerWidth: 1280, innerHeight: 800, Math, Date: FauxDate, JSON, Array, Object, String, Number, Promise
};
fenetre.window = fenetre; fenetre.self = fenetre; documentFaux.defaultView = fenetre;
fenetre.location = documentFaux.location;
const contexte = vm.createContext(fenetre);

function executer(f, quoi) {
  try { f(); } catch (e) { erreurs.push(quoi + " : " + (e && e.message ? e.message : e)); }
}
function faireTourner(n) {
  for (let i = 0; i < n; i++) {
    horloge += 150;   // horloge simulée : 1 tour = 150 ms (12/11, 16 h 35 : un jeu qui mesure le temps ne bougeait presque pas dans le test)
    const enCours = minuteries.slice();
    for (const t of enCours) {
      if (!t.rep) { const k = minuteries.indexOf(t); if (k >= 0) minuteries.splice(k, 1); }
      toursJoues++; executer(() => t.f(horloge), "pendant le jeu (minuterie)");
      if (erreurs.length > 5) return;
    }
  }
}
function touche(cle) {
  const ev = { key: cle, code: cle, keyCode: 0, preventDefault() {}, stopPropagation() {} };
  for (const t of ["keydown", "keypress", "keyup"]) for (const f of (ecouteurs[t] || []).slice()) executer(() => f(ev), "touche " + cle);
}

let phase = "";
let aDemarrerTest = 0;
if (syntaxeOk) {
  executer(() => vm.runInContext(code, contexte, { timeout: 3000 }), "au chargement de la page");
  for (const t of ["DOMContentLoaded", "load"]) for (const f of ecouteurs[t] || []) executer(() => f({}), "au chargement (" + t + ")");
  const erreursChargement = erreurs.length;
  // 5. Sans rien toucher : la page ne doit ni planter ni afficher « perdu » toute seule
  let tourAlerte = 0, bougeSeul = false;
  for (let i = 1; i <= 40 && !tourAlerte; i++) {
    const avant = changements;
    faireTourner(1);
    if (i > 1 && changements > avant && !alertes.length) bougeSeul = true;
    if (alertes.length || rechargements) tourAlerte = i;
    else if (textesAffiches.length) { tourAlerte = i; alertes.push("texte affiché : « " + textesAffiches[0] + " »"); }
  }
  if (tourAlerte) graves.push("sans aucune action du joueur, la page affiche déjà une alerte ou se recharge (" + (alertes[0] || "reload") + ") au tour " + tourAlerte + " de la boucle de jeu : la partie se termine toute seule"
    + (bougeSeul ? ". Entre-temps, l'écran changeait à chaque tour alors qu'aucune touche n'était appuyée : le jeu avance tout seul dès l'ouverture de la page, au lieu d'attendre le joueur" : ""));
  // 02/12/2026 (nuit, essai en vrai) : « un chronomètre avec un bouton démarrer » -> startTimer() appelé au chargement : le chrono
  // tournait avant tout clic, et le test disait « ok ». Une page qui a un bouton pour démarrer ne doit rien faire avancer avant lui.
  const boutonDepart = (texte.match(/<button[^>]*>\s*([^<]{0,30}?\b(d[ée]marrer|commencer|lancer|jouer|start|go)\b[^<]{0,20})<\/button>/i) || [])[1];
  if (boutonDepart && bougeSeul && !tourAlerte)
    graves.push("la page a un bouton « " + boutonDepart.trim() + " », mais elle avance déjà toute seule dès l'ouverture, avant tout clic (l'affichage change à chaque seconde) : la fonction de départ est appelée au chargement. Ne lance la minuterie (setInterval) que dans la fonction appelée par le bouton.");
  if (erreurs.length > erreursChargement) phase = "sans action";
  // 5 bis. On appuie sur les boutons (« Commencer »…) comme un joueur, puis on laisse tourner le jeu sans toucher :
  // la partie ne doit pas se terminer toute seule juste après le début (Serpent.html : départ en (1,1) vers le haut
  // -> mur au bout de 2 tours). Avant, le testeur ne cliquait jamais et ne voyait donc jamais le jeu tourner.
  const clics = [];
  { const r = /\bonclick\s*=\s*"([^"]*)"|\bonclick\s*=\s*'([^']*)'/gi; let m; while ((m = r.exec(texte))) clics.push(m[1] || m[2]); }
  const aDemarrer = clics.length || (ecouteurs.click || []).length;
  aDemarrerTest = aDemarrer;
  if (aDemarrer) {
    const avantClic = alertes.length + rechargements, textesAvant = textesAffiches.length;
    compterChiffres = true;
    for (const c of clics) executer(() => vm.runInContext(c, contexte, { timeout: 2000 }), "clic sur un bouton (" + c.slice(0, 40) + ")");
    for (const f of ecouteurs.click || []) executer(() => f({ preventDefault() {}, target: element("bouton") }), "clic sur la page");
    faireTourner(6);
    compterChiffres = false;
    // un compteur de clics affiché (id / classe ou texte « clics », « compteur », « count ») que les clics ne changent jamais
    const compteurAffiche = /(id|class)\s*=\s*["'][^"']*(clic|click|compt|count)[^"']*["']/i.test(texte) || />[^<]{0,40}\b(clics?|clicks?|compteur|count(er)?)\b[^<]{0,20}\d/i.test(texte);
    if (compteurAffiche && chiffresEcritsApresClic === 0)
      graves.push("la page affiche un compteur de clics, mais cliquer sur le bouton ne change jamais ce nombre : il manque le code qui compte et met l'affichage à jour (ex. let n = 0; au clic : n++; document.getElementById('clics').textContent = 'Clics : ' + n;)");
    // 01/12/2026 (essai en vrai) : « un bouton qui change le fond de couleur à chaque clic » -> la fonction remettait toujours la MÊME
    // couleur (ou un index remis à 0 dans la fonction) : 1er clic visible, puis plus rien, et le test disait « aucun défaut ». Quand la
    // demande (TESTER_DEMANDE) exige un changement à CHAQUE clic, on reclique et on compare ce qui est affiché.
    const demande = process.env.TESTER_DEMANDE || "";
    if (/(à|a) chaque (clic|fois|appui)|chaque fois qu|alterne|altern(er|ance)|bascul|tour (à|a) tour|(l'une|l.un) apr(è|e)s l.autre|cycle|au hasard|al(é|e)atoire/i.test(demande)) {
      const etat = () => JSON.stringify([documentFaux.body, documentFaux.documentElement, ...Object.keys(elements).sort().map(k => elements[k])].map(e => e ? [e.textContent, e.innerHTML, e.value, e.className, Object.assign({}, e.style), [...(e._classes || [])].sort()] : null));
      const cliquer = () => { for (const c of clics) executer(() => vm.runInContext(c, contexte, { timeout: 2000 }), "clic sur un bouton (" + c.slice(0, 40) + ")"); for (const f of ecouteurs.click || []) executer(() => f({ preventDefault() {}, target: element("bouton") }), "clic sur la page"); faireTourner(1); };
      const e1 = etat(); cliquer(); const e2 = etat(); cliquer(); const e3 = etat();
      if (e1 === e2 && e2 === e3)
        graves.push("la demande dit « " + (demande.match(/(à|a) chaque (clic|fois|appui)|chaque fois qu\w*|altern\w*|bascul\w*|tour (à|a) tour|cycle|au hasard|al(é|e)atoire/i) || ["à chaque clic"])[0] + " », mais après le 1er clic, les clics suivants ne changent plus rien à l'écran (même couleur, même texte) : le code remet toujours la même valeur, ou repart de zéro à chaque clic (variable déclarée DANS la fonction). Garde l'état EN DEHORS de la fonction, ex. let i = 0; au clic : i = (i + 1) % couleurs.length; document.body.style.backgroundColor = couleurs[i];");
    }
    if (alertes.length + rechargements === avantClic && textesAffiches.length > textesAvant) alertes.push("texte affiché : « " + textesAffiches[textesAffiches.length - 1] + " »");
    // 20/11/2026 (serpent v3, 4 corrections sans progrès) : le message ne parlait que des murs ; la vraie cause était un serpent immobile
    // (direction 0,0) dont la tête « suivante » est à la même place que la tête : « se mord » au 1er tour. On donne les DEUX causes.
    if (alertes.length + rechargements > avantClic) graves.push("juste après « Commencer », sans toucher aux flèches, la partie se termine en quelques tours (" + (alertes[alertes.length - 1] || "rechargement").slice(0, 60) + "). Deux causes possibles : 1) le serpent est immobile (direction 0,0) : sa nouvelle tête est à la MÊME place que l'ancienne, et le test « se mord-il ? » la trouve dans le corps → la boucle ne doit rien faire (ni bouger, ni tester les collisions) tant que la direction vaut 0,0 ; 2) il part déjà vers un mur trop proche");
    // 02/12/2026 (nuit, essai en vrai) : un minuteur « 5 min » avec un bouton « Démarrer » arrivait à 00:00, puis recliquer ne
    // repartait pas (ex. « if (tid) return » alors que tid garde l'id d'une minuterie déjà finie). Le testeur ne rejouait jamais un
    // minuteur, faute de clavier : les parties rejouées (étape 7) n'ont lieu que pour un jeu aux flèches. Pour une page à bouton de
    // départ, avec une minuterie et un affichage de temps (MM:SS), SANS clavier : on la laisse aller jusqu'au bout, puis on reclique.
    const aDesTouchesClic = !!(ecouteurs.keydown || ecouteurs.keyup || ecouteurs.keypress);
    const estMinuteur = !aDesTouchesClic && /\b\d{1,2}\s*:\s*\d{2}\b/.test(texte) && /\b(setInterval|setTimeout|requestAnimationFrame)\s*\(/.test(code);
    if (estMinuteur) {
      const debut = changements;
      let fini = false;   // le compte à rebours s'arrête tout seul = l'écran ne change plus (un chrono qui monte sans fin n'est pas concerné)
      for (let i = 0; i < 60 && !fini; i++) { const av = changements; faireTourner(20); if (changements === av) fini = true; }
      if (fini && changements > debut) {   // il a bien tourné puis s'est arrêté : on reclique « Démarrer »
        const apresFin = changements;
        for (const c of clics) executer(() => vm.runInContext(c, contexte, { timeout: 2000 }), "2e clic sur « Démarrer »");
        for (const f of ecouteurs.click || []) executer(() => f({ preventDefault() {}, target: element("bouton") }), "2e clic sur « Démarrer »");
        faireTourner(20);
        if (changements === apresFin)
          graves.push("après la fin du compte à rebours, recliquer sur « Démarrer » ne relance rien (l'affichage ne bouge plus) : le bouton doit remettre le temps de départ et redémarrer. Souvent « if (minuterie) return » bloque, car la variable garde l'id d'une minuterie déjà terminée (clearInterval ne la remet pas à null). Remets-la à null à la fin, et au clic repars du temps de départ.");
      }
    }
  }
  // 7. Parties rejouées à neuf (nuit du 13/11, essai 3 d'oOTA : la page passait le test, mais les vies ne baissaient jamais,
  // la flèche après « Game Over » relançait le serpent contre le même mur, et Espace deux fois avant de jouer = Game Over)
  if (scenario) {
    const fins = () => alertes.length + rechargements + textesAffiches.length;
    const nbs = [...texte.matchAll(/\b(?:vies?|lives?)\b\s*[:=]?\s*(\d+)/gi)].map(m => +m[1]).concat(viesVues);
    const viesDepart = nbs.length ? Math.max(...nbs) : null;
    const res = [];
    if (scenario === "pause") {
      const f0 = fins(), v0 = viesVues.length;
      for (const k of [" ", " ", "p", "p", "Escape", "Escape"]) { touche(k); faireTourner(3); }
      const viePerdue = viesDepart !== null && viesVues.slice(v0).some(n => n < viesDepart);
      if (fins() > f0 || viePerdue) res.push("AVANT de jouer, mettre en pause puis reprendre (Espace, Espace) " + (viePerdue ? "fait perdre une vie" : "termine la partie")
        + " : la reprise relance la boucle alors que le jeu n'avait pas commencé (serpent immobile, direction 0,0, qui se mord). La pause ne doit rien relancer si la partie n'a pas commencé");
    }
    if (scenario === "mur") {
      const f0 = fins(), r0 = rechargements, v0 = viesVues.length, ecoutAvant = (ecouteurs.keydown || []).length;
      touche("ArrowUp");
      let mort = 0;
      for (let i = 1; i <= 60 && !mort; i++) { faireTourner(1); if (fins() > f0 || (viesDepart !== null && viesVues.slice(v0).some(n => n < viesDepart))) mort = i; }
      if (mort) {
        const vies = viesVues.slice(v0);
        if (viesDepart !== null && viesDepart > 1 && !vies.some(n => n < viesDepart) && fins() > f0)
          res.push("le serpent meurt contre le mur, mais les vies ne baissent pas (« Vies : " + viesDepart + " » ne change jamais) : chaque mort doit enlever une vie, et la partie ne se termine qu'à 0 vie");
        // 20/11/2026 (banc v9, Goose) : handleDeath() faisait « lives-- » deux fois : 5, 3, 1, Game Over. Une mort = UNE vie.
        if (viesDepart !== null && vies.length && Math.min(...vies) < viesDepart - 1 && Math.min(...vies) > 0)
          res.push("une seule mort enlève " + (viesDepart - Math.min(...vies)) + " vies (« Vies : " + viesDepart + " » devient « " + Math.min(...vies) + " ») : chaque mort doit enlever UNE seule vie ; cherche les endroits qui font lives-- (il en faut un seul par mort)");
        if (rechargements === r0) {
          const f1 = fins(), v1 = viesVues.length;
          faireTourner(2); touche("ArrowUp");
          let reMort = 0;
          for (let i = 1; i <= 3 && !reMort; i++) { faireTourner(1); const vv = viesVues.slice(v1); if (fins() > f1 || (vv.length >= 2 && vv[vv.length - 1] < vv[0])) reMort = i; }
          // (essai 5) « après une mort » était compris « après Game Over » : 3 corrections dans la branche « 0 vie » seulement
          const viesRestantes = vies.length ? vies[vies.length - 1] : null;
          if (reMort) res.push("à CHAQUE mort" + (viesRestantes > 0 ? " (ici il restait " + viesRestantes + " vie(s), ce n'était PAS la fin de la partie)" : "") + ", la flèche relance le serpent là où il est mort : il meurt tout de suite (au tour " + reMort + ") contre le même mur. Dans le code qui gère une mort, remets le serpent au centre et la direction à 0,0 AUSSI quand il reste des vies, pas seulement à 0 vie");
          if (viesRestantes > 0 && viesRestantes < viesDepart && textesAffiches.slice(-3).some(t => /game\s*over|partie (perdue|termin)|fin de (la )?partie|you lose/i.test(t) && !/vie perdue/i.test(t))) res.push("« Game Over » s'affiche alors qu'il reste " + viesRestantes + " vie(s) : écris plutôt « Vie perdue » ; « Game Over » seulement à 0 vie");
          if (reMort) { /* déjà dit */ }
          // (essai 4) endGame() rappelait initGame(), qui remettait lives = 5 et rajoutait les écouteurs : on ne perdait jamais
          else if (viesDepart !== null && viesDepart > 1) {
            let morts = 1;
            for (let k = 0; k < viesDepart + 1; k++) {
              const f2 = fins(), v2 = viesVues.length;
              faireTourner(2); touche("ArrowUp");
              let m = 0;
              for (let i = 1; i <= 40 && !m; i++) { faireTourner(1); if (fins() > f2 || viesVues.length > v2) m = i; }
              if (!m) break;
              morts++;
            }
            const minVies = viesVues.length ? Math.min(...viesVues) : viesDepart;
            if (morts > viesDepart && minVies > 0) res.push("après " + morts + " morts, les vies ne tombent jamais à 0 (le plus bas : " + minVies + ") : quelque chose remet les vies à " + viesDepart + " après chaque mort (ex. : endGame() qui rappelle initGame(), où lives = " + viesDepart + "). Garde les vies d'une mort à l'autre ; Game Over seulement à 0");
            // (essai 6) après « Game Over », la nouvelle partie affichait encore « Vies : 0 » jusqu'à la mort suivante
            const i0 = viesVues.indexOf(0);
            if (i0 >= 0 && i0 + 1 < viesVues.length && viesVues[i0 + 1] < viesDepart) res.push("après « Game Over », la nouvelle partie affiche encore « Vies : 0 » (on voit ensuite directement « Vies : " + viesVues[i0 + 1] + " ») : quand la nouvelle partie commence, affiche tout de suite « Vies : " + viesDepart + " » (et le score à 0)");
            if (minVies < 0) res.push("les vies deviennent négatives (« Vies : " + minVies + " ») : après « Game Over » à 0 vie, la nouvelle partie doit remettre les vies à " + viesDepart + " (et le score à 0)");
            const n = (ecouteurs.keydown || []).length;
            if (n > ecoutAvant || tropEcouteurs) res.push("à chaque mort, de nouveaux écouteurs de touches sont ajoutés (" + ecoutAvant + " au début, " + (tropEcouteurs ? "plus de 40" : n) + " après " + morts + " morts) : addEventListener se met UNE seule fois, au chargement, jamais dans la fonction qui relance la partie");
          }
        }
      }
    }
    process.stdout.write(JSON.stringify({ scenario, graves: res.concat(erreurs.slice(0, 2)) }) + "\n");
    process.exit(0);
  }
  // 6. Avec des touches : la page doit réagir sans planter
  const avantTouches = erreurs.length;
  const aDesTouches = (ecouteurs.keydown || ecouteurs.keyup || ecouteurs.keypress);
  if (aDesTouches) {
    // 6 a. (nuit du 12/11, oota_jeu_serpent_20261113_0044) : une touche qui n'est PAS une flèche lançait la partie avec
    // un serpent immobile (direction 0,0) qui « se mordait » : une vie perdue sans que le joueur fasse rien.
    {
      const nbs = [...texte.matchAll(/\b(?:vies?|lives?)\b\s*[:=]?\s*(\d+)/gi)].map(m => +m[1]).concat(viesVues);
      const viesDepart = nbs.length ? Math.max(...nbs) : null;
      const finAvantAutre = alertes.length + rechargements + textesAffiches.length, viesAvant = viesVues.length;
      touche("Shift"); faireTourner(4);
      const viesPerdues = viesDepart !== null && viesVues.slice(viesAvant).some(n => n < viesDepart);
      if (viesPerdues || alertes.length + rechargements + textesAffiches.length > finAvantAutre)
        graves.push("une touche qui n'est PAS une flèche (Maj, Espace…) lance la partie avec un serpent immobile qui se mord : "
          + (viesPerdues ? "une vie est perdue" : "la partie se termine") + " sans que le joueur ait rien fait. Ignorer les touches qui ne sont pas des flèches (ne démarrer qu'avec une flèche, et ne jamais bouger tant que la direction vaut 0,0)");
    }
    // le jeu doit encore BOUGER après les flèches (Jeu du Serpent.html, 11 h 35 : partie finie en silence au
    // 1er tour, car la tête immobile « se mordait » elle-même ; plus rien ne bougeait, sans aucun message)
    const avantFleches = changements;
    // la partie ne doit pas se terminer dès la 1re flèche (12/11, 16 h 22 : départ à x=200 sur un terrain de 20 cases
    // -> « Game Over » au 1er tour après la flèche ; le testeur ne regardait que les alertes, pas les textes, à ce moment)
    const finAvant = alertes.length + rechargements + textesAffiches.length;
    const toursAvantFleches = toursJoues;
    touche("ArrowUp");
    for (let i = 1; i <= 4; i++) {
      faireTourner(1);
      if (alertes.length + rechargements + textesAffiches.length > finAvant) {
        const quoi = textesAffiches.length ? textesAffiches[textesAffiches.length - 1] : (alertes[alertes.length - 1] || "rechargement");
        graves.push("dès la PREMIÈRE flèche (haut), la partie se termine au tour " + i + " (« " + String(quoi).slice(0, 60) + " ») alors que le serpent devrait avoir de la place : vérifie la position de départ du serpent et les limites du terrain, avec les vrais nombres");
        break;
      }
    }
    for (const k of ["ArrowRight", "ArrowDown", "ArrowLeft"]) { touche(k); faireTourner(4); }
    // (nuit du 13/11, essai 2) « if (!gameInterval) return; » au début de la fonction des flèches, et rien d'autre ne lançait
    // la minuterie : le jeu ne démarrait JAMAIS. Si la page a une boucle de jeu, elle doit tourner après les flèches.
    // 20/11/2026 (oota_jeu_serpent_v2, 14 h 48) : en « corrigeant » la pause, Goose a supprimé le seul code qui lançait setInterval ;
    // la page n'avait plus aucune minuterie, donc ce contrôle était sauté et le jeu mort passait « ok ». Un jeu aux flèches dont
    // l'écran ne change JAMAIS après les flèches est mort, qu'il contienne setInterval ou non.
    if ((/\b(setInterval|setTimeout|requestAnimationFrame)\s*\(/.test(code) || (/Arrow(Up|Down|Left|Right)/.test(code) && changements === avantFleches)) && toursJoues === toursAvantFleches && alertes.length + rechargements + textesAffiches.length === finAvant)
      graves.push("après les flèches, la boucle du jeu ne tourne JAMAIS : la partie ne démarre pas. Vérifie ce qui lance setInterval / requestAnimationFrame quand le joueur appuie sur une flèche (ex. : la fonction des flèches sort tout de suite avec « if (!gameInterval) return; » alors que rien d'autre ne lance la minuterie)");
    if (aDemarrer && minuteries.length && changements === avantFleches) graves.push("après « Commencer » puis les flèches, plus rien ne change à l'écran : la partie s'est sans doute arrêtée toute seule, sans message (ex. : tête immobile qui « se mord » au 1er tour → ne pas bouger tant que direction vaut 0,0)");
    // 20/11/2026 (oota_jeu_serpent_v2) : deux écouteurs inversaient chacun « paused » (Espace = rien), et la boucle ne lisait
    // jamais « paused ». Une page qui parle de pause doit vraiment figer l'écran pendant la pause.
    if (/paus/i.test(texte) && minuteries.length && changements > avantFleches) {
      const fin0 = alertes.length + rechargements + textesAffiches.length;
      touche(" "); const c0 = changements; faireTourner(4);
      if (changements > c0 && alertes.length + rechargements + textesAffiches.length === fin0)
        graves.push("la page parle de pause, mais après Espace le jeu continue (l'écran change encore) : la pause doit arrêter le serpent jusqu'au prochain Espace (une seule fonction gère Espace, et la boucle regarde si le jeu est en pause)");
      touche(" "); faireTourner(1);
    }
    for (const k of [" ", "Enter"]) { touche(k); faireTourner(3); }
  }
  if (erreurs.length > avantTouches) phase = phase || "avec les touches";
  details.push("minuteries actives : " + minuteries.length + ", écouteurs : " + Object.keys(ecouteurs).join(", ") || "aucun");
}
// 7 (suite) : les parties rejouées à neuf, si la page tourne sans planter (essai 4 : on donne TOUS les défauts à l'expert d'un coup,
// sinon chaque correction en fait apparaître un nouveau et les 2 corrections ne suffisent pas)
let rejouer = false;
if (!scenario && syntaxeOk && !erreurs.length && !tropEcouteurs && (ecouteurs.keydown || ecouteurs.keyup) && process.env.OOTA_TESTEUR_ISOLE) rejouer = true;   // le processus de lancement rejoue les parties
else if (!scenario && syntaxeOk && !erreurs.length && !tropEcouteurs && (ecouteurs.keydown || ecouteurs.keyup)) {
  for (const s of ["pause", "mur"]) {
    try {
      const p = require("child_process").spawnSync(process.execPath, [__filename, chemin], { env: Object.assign({}, process.env, { TESTER_SCENARIO: s }), encoding: "utf8", timeout: 8000 });
      const l = String(p.stdout || "").trim().split("\n").pop();
      if (l) for (const g of JSON.parse(l).graves || []) graves.push(g);
    } catch (e) { details.push("partie rejouée « " + s + " » impossible : " + e.message); }
  }
}
if (tropEcouteurs) graves.unshift("addEventListener(\"" + tropEcouteurs + "\") est rappelé encore et encore (plus de 40 écouteurs) : chaque touche AJOUTE de nouveaux écouteurs, le jeu ralentit puis se bloque. Ajoute les écouteurs UNE seule fois, au chargement de la page, jamais dans la fonction qui lance ou relance la partie");
for (const e of erreurs.slice(0, 5)) graves.push(e);

const r = graves.length
  ? { statut: "echec", resume: graves.length + " problème(s) dans la page : " + graves[0], details: graves.slice(0, 6).concat(details) }
  : { statut: "ok", resume: "page testée dans un faux navigateur : syntaxe correcte, chargement sans erreur, pas de fin de partie toute seule" + (aDemarrerTest ? " (même après « Commencer »)" : "") + ", touches sans erreur ni inversion" + (scripts.length ? "" : " (aucun script)"), details };
if (rejouer) Object.assign(r, { rejouer: true, _graves: graves, _details: details });
process.stdout.write(JSON.stringify(r) + "\n");
