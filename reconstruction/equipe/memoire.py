# -*- coding: utf-8 -*-
"""Mémoire commune de l'équipe d'oOTA : un fichier SQLite persistant.

Tables : projets, missions, echanges, desaccords, decisions, souvenirs.
Recherche « par le sens » (nomic-embed-text, même méthode que amelioration\\connaissances.py)
dans les souvenirs et les synthèses des missions passées.
Aucun mot de passe ni clé ne doit y être enregistré (filtre de sécurité ci-dessous).
"""
import json, os, re, sqlite3, time, urllib.request
from array import array

ICI = os.path.dirname(os.path.abspath(__file__))
BASE = os.environ.get("OOTA_EQUIPE_DB") or os.path.join(ICI, "memoire", "equipe.db")
OLLAMA = "http://127.0.0.1:11434"
MODELE_VECTEURS = "nomic-embed-text"

SCHEMA = """
CREATE TABLE IF NOT EXISTS projets   (id INTEGER PRIMARY KEY, nom TEXT, description TEXT, etat TEXT DEFAULT 'en cours', date TEXT);
CREATE TABLE IF NOT EXISTS missions  (id INTEGER PRIMARY KEY, date TEXT, demande TEXT, plan TEXT, etat TEXT, synthese TEXT,
                                      duree_s REAL, profil TEXT, journal TEXT, vecteur BLOB);
CREATE TABLE IF NOT EXISTS echanges  (id INTEGER PRIMARY KEY, mission_id INTEGER, date TEXT, etape TEXT, role TEXT, modele TEXT,
                                      consigne TEXT, reponse TEXT, reflexion TEXT, duree_s REAL, tokens_s REAL, mesures TEXT);
CREATE TABLE IF NOT EXISTS desaccords(id INTEGER PRIMARY KEY, mission_id INTEGER, point TEXT, positions TEXT,
                                      justifications TEXT, resolu INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS decisions (id INTEGER PRIMARY KEY, mission_id INTEGER, date TEXT, decision TEXT, pourquoi TEXT);
CREATE TABLE IF NOT EXISTS souvenirs (id INTEGER PRIMARY KEY, date TEXT, texte TEXT, source TEXT, vecteur BLOB);
"""
TABLES = ("projets", "missions", "echanges", "desaccords", "decisions", "souvenirs")
SECRET = re.compile(r"(?i)(mot de passe|password|passwd|\bmdp\b|api[_ -]?key|cl[ée] (api|secr[eè]te|priv[ée]e)|token\s*[:=]|sk-[a-z0-9]{10,})")


def _maintenant():
    return time.strftime("%Y-%m-%d %H:%M:%S")


# Idée n°9 (12/11/2026) : index « mots exacts » (FTS5, sans accents) des souvenirs et des demandes de mission,
# tenu à jour par des déclencheurs. Le sens (nomic-embed-text) rate les noms propres, codes et nombres (« 69003 », « Clio »).
SCHEMA_FTS = """
CREATE VIRTUAL TABLE IF NOT EXISTS souvenirs_fts USING fts5(texte, content='souvenirs', content_rowid='id', tokenize='unicode61 remove_diacritics 2');
CREATE TRIGGER IF NOT EXISTS souvenirs_ai AFTER INSERT ON souvenirs BEGIN INSERT INTO souvenirs_fts(rowid, texte) VALUES (new.id, new.texte); END;
CREATE TRIGGER IF NOT EXISTS souvenirs_ad AFTER DELETE ON souvenirs BEGIN INSERT INTO souvenirs_fts(souvenirs_fts, rowid, texte) VALUES ('delete', old.id, old.texte); END;
CREATE TRIGGER IF NOT EXISTS souvenirs_au AFTER UPDATE OF texte ON souvenirs BEGIN
  INSERT INTO souvenirs_fts(souvenirs_fts, rowid, texte) VALUES ('delete', old.id, old.texte);
  INSERT INTO souvenirs_fts(rowid, texte) VALUES (new.id, new.texte); END;
CREATE VIRTUAL TABLE IF NOT EXISTS missions_fts USING fts5(demande, content='missions', content_rowid='id', tokenize='unicode61 remove_diacritics 2');
CREATE TRIGGER IF NOT EXISTS missions_ai AFTER INSERT ON missions BEGIN INSERT INTO missions_fts(rowid, demande) VALUES (new.id, new.demande); END;
CREATE TRIGGER IF NOT EXISTS missions_ad AFTER DELETE ON missions BEGIN INSERT INTO missions_fts(missions_fts, rowid, demande) VALUES ('delete', old.id, old.demande); END;
"""
_PRET = set()   # bases déjà mises à niveau pendant ce processus


def _mettre_a_niveau(c):
    """Ajoute sans rien perdre ce qui manque à une base créée avant le 12/11/2026."""
    cols = {r[1] for r in c.execute("PRAGMA table_info(souvenirs)")}
    # Idée n°8 : combien de fois un souvenir a servi, et quand pour la dernière fois
    if "utilisations" not in cols:
        c.execute("ALTER TABLE souvenirs ADD COLUMN utilisations INTEGER DEFAULT 0")
    if "derniere_utilisation" not in cols:
        c.execute("ALTER TABLE souvenirs ADD COLUMN derniere_utilisation TEXT")
    neuf = not c.execute("SELECT 1 FROM sqlite_master WHERE name='souvenirs_fts'").fetchone()
    c.executescript(SCHEMA_FTS)
    if neuf:   # remplir l'index avec ce qui existe déjà
        c.execute("INSERT INTO souvenirs_fts(souvenirs_fts) VALUES ('rebuild')")
        c.execute("INSERT INTO missions_fts(missions_fts) VALUES ('rebuild')")
    c.commit()


def connexion():
    os.makedirs(os.path.dirname(BASE), exist_ok=True)
    c = sqlite3.connect(BASE, timeout=30)
    c.row_factory = sqlite3.Row
    c.execute("PRAGMA journal_mode=WAL")
    c.executescript(SCHEMA)
    if BASE not in _PRET:
        _mettre_a_niveau(c)
        _PRET.add(BASE)
    return c


def _dicts(lignes):
    res = []
    for r in lignes:
        d = dict(r)
        d.pop("vecteur", None)
        res.append(d)
    return res


# ---------------------------------------------------------------- Vecteurs
def vecteur(texte, prefixe="search_document: "):
    corps = json.dumps({"model": MODELE_VECTEURS, "input": [prefixe + texte[:6000]], "truncate": True,
                        "keep_alive": "5m", "options": {"num_ctx": 2048}}).encode("utf-8")
    req = urllib.request.Request(OLLAMA + "/api/embed", data=corps, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        v = json.loads(r.read().decode("utf-8"))["embeddings"][0]
    n = sum(x * x for x in v) ** 0.5 or 1.0
    return array("f", [x / n for x in v]).tobytes()


def _vecteur_sur(texte, prefixe="search_document: "):
    try:
        return vecteur(texte, prefixe)
    except Exception:
        return None   # Ollama absent : on enregistre quand même, sans recherche par le sens


# ---------------------------------------------------------------- Missions
def nouvelle_mission(demande, profil):
    with connexion() as c:
        return c.execute("INSERT INTO missions(date, demande, etat, profil) VALUES (?,?,?,?)",
                         (_maintenant(), demande, "en cours", profil)).lastrowid


def maj_mission(mid, **champs):
    if "synthese" in champs and champs["synthese"]:
        champs["vecteur"] = _vecteur_sur("Demande : %s\nRéponse : %s" % (champs.get("demande") or demande_de(mid), champs["synthese"]))
    champs.pop("demande", None)
    if not champs:
        return
    cles = ", ".join("%s=?" % k for k in champs)
    with connexion() as c:
        c.execute("UPDATE missions SET %s WHERE id=?" % cles, list(champs.values()) + [mid])


def demande_de(mid):
    with connexion() as c:
        r = c.execute("SELECT demande FROM missions WHERE id=?", (mid,)).fetchone()
    return r["demande"] if r else ""


def ajouter_echange(mid, etape, role, modele, consigne, reponse, reflexion="", duree_s=0, tokens_s=0, mesures=None):
    with connexion() as c:
        return c.execute("INSERT INTO echanges(mission_id, date, etape, role, modele, consigne, reponse, reflexion, duree_s, tokens_s, mesures)"
                         " VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                         (mid, _maintenant(), etape, role, modele, consigne, reponse, reflexion, duree_s, tokens_s,
                          json.dumps(mesures or {}, ensure_ascii=False))).lastrowid


def ajouter_desaccord(mid, point, positions, justifications=None, resolu=False):
    with connexion() as c:
        return c.execute("INSERT INTO desaccords(mission_id, point, positions, justifications, resolu) VALUES (?,?,?,?,?)",
                         (mid, point, json.dumps(positions, ensure_ascii=False),
                          json.dumps(justifications or [], ensure_ascii=False), int(bool(resolu)))).lastrowid


def maj_desaccord(did, justifications, resolu):
    with connexion() as c:
        c.execute("UPDATE desaccords SET justifications=?, resolu=? WHERE id=?",
                  (json.dumps(justifications, ensure_ascii=False), int(bool(resolu)), did))


def ajouter_decision(mid, decision, pourquoi):
    with connexion() as c:
        return c.execute("INSERT INTO decisions(mission_id, date, decision, pourquoi) VALUES (?,?,?,?)",
                         (mid, _maintenant(), decision, pourquoi)).lastrowid


def mission_complete(mid):
    with connexion() as c:
        m = c.execute("SELECT * FROM missions WHERE id=?", (mid,)).fetchone()
        if not m:
            return None
        res = _dicts([m])[0]
        res["echanges"] = _dicts(c.execute("SELECT * FROM echanges WHERE mission_id=? ORDER BY id", (mid,)).fetchall())
        res["desaccords"] = _dicts(c.execute("SELECT * FROM desaccords WHERE mission_id=? ORDER BY id", (mid,)).fetchall())
        res["decisions"] = _dicts(c.execute("SELECT * FROM decisions WHERE mission_id=? ORDER BY id", (mid,)).fetchall())
    for d in res["desaccords"]:
        for k in ("positions", "justifications"):
            try:
                d[k] = json.loads(d[k] or "[]")
            except ValueError:
                pass
    return res


# ---------------------------------------------------------------- Souvenirs / projets
def ajouter_souvenir(texte, source="utilisateur"):
    texte = (texte or "").strip()
    if not texte:
        raise ValueError("souvenir vide")
    if SECRET.search(texte):
        raise ValueError("refusé : ce texte ressemble à un mot de passe ou une clé, la mémoire ne garde pas ce genre d'information")
    with connexion() as c:
        return c.execute("INSERT INTO souvenirs(date, texte, source, vecteur) VALUES (?,?,?,?)",
                         (_maintenant(), texte, source, _vecteur_sur(texte))).lastrowid


# ---------------------------------------------------------------- Tri avant d'enregistrer (idée n°7, 12/11/2026)
# Avant, chaque « retiens » s'ajoutait tel quel : doublons et souvenirs contradictoires (« j'habite à Lyon » puis
# « j'ai déménagé à Marseille » restaient tous les deux). Le petit modèle choisit maintenant UNE action.
MODELE_TRI = os.environ.get("OOTA_MODELE_TRI", "qwen3.5:4b")
ACTIONS = ("ajouter", "mettre_a_jour", "supprimer", "rien")
# « supprimer » n'est accepté que si la phrase dit vraiment d'oublier / que ce n'est plus vrai ; sinon on remplace
OUBLI = re.compile(r"(?i)(oubli|efface|supprim|retire|n'est plus|ne \w+ plus|n'\w+ plus|plus vrai|c'[ée]tait faux|est faux|j'ai (arr[êe]t|quitt|vendu|perdu|rendu|abandonn))")

CONSIGNE_TRI = """Tu ranges la mémoire d'un assistant. On te donne les souvenirs déjà enregistrés (numérotés) et une NOUVELLE information. Choisis UNE action :
- ajouter : aucun souvenir ne parle de la même chose.
- mettre_a_jour : un souvenir parle de la MÊME chose, mais c'est devenu différent ou plus précis. id = son numéro ; texte = ce souvenir réécrit en UNE phrase qui contient l'information à jour.
- supprimer : la nouvelle information dit d'oublier un souvenir, ou qu'il n'est plus vrai, sans rien de nouveau à garder. id = son numéro.
- rien : un souvenir dit déjà la même chose (même avec d'autres mots).
Exemples :
[1] J'habite à Lyon. + « j'ai déménagé à Marseille » -> mettre_a_jour, id 1, « J'habite à Marseille. »
[1] J'aime le café. + « j'adore le café » -> rien
[1] J'ai un chat qui s'appelle Mimi. + « oublie l'histoire de mon chat » -> supprimer, id 1
[1] J'aime le café. + « ma sœur s'appelle Inès » -> ajouter
raison : 12 mots maximum. Réponds en JSON."""


def decider(nouveau, existants, modele=None):
    """existants : liste de (id, texte). Renvoie {action, id, texte, raison}. Sans Ollama : « ajouter » (ancien comportement)."""
    nouveau = (nouveau or "").strip()
    defaut = {"action": "ajouter", "id": 0, "texte": nouveau, "raison": ""}
    if not existants:
        return dict(defaut, raison="rien de proche dans la mémoire")
    ids = {int(i) for i, _ in existants}
    corps = {"model": modele or MODELE_TRI, "stream": False, "think": False, "keep_alive": "15m",
             "options": {"num_ctx": 16384, "temperature": 0, "num_predict": 400},   # 200 coupait le JSON (raison trop longue)   # même num_ctx qu'oOTA : pas de rechargement (idée n°19)
             "format": {"type": "object", "required": ["action", "id", "texte", "raison"],
                        "properties": {"action": {"type": "string", "enum": list(ACTIONS)}, "id": {"type": "integer"},
                                       "texte": {"type": "string"}, "raison": {"type": "string"}}},
             "messages": [{"role": "system", "content": CONSIGNE_TRI},
                          {"role": "user", "content": "Souvenirs enregistrés :\n%s\n\nNOUVELLE information : « %s »" % (
                              "\n".join("[%d] %s" % (int(i), t) for i, t in existants), nouveau)}]}
    try:
        req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(corps).encode("utf-8"), headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=120) as r:
            d = json.loads(json.loads(r.read().decode("utf-8"))["message"]["content"])
    except Exception as e:
        return dict(defaut, raison="tri impossible (%s) : ajouté tel quel" % type(e).__name__)
    try:   # une réponse du modèle mal formée (id non numérique, pas un objet) ne doit pas faire planter l'enregistrement
        action, ident = d.get("action"), int(d.get("id") or 0)
        texte, raison = str(d.get("texte") or "").strip(), str(d.get("raison") or "").strip()
    except (AttributeError, TypeError, ValueError):
        return dict(defaut, raison="réponse du tri incohérente : ajouté tel quel")
    if action not in ACTIONS or (action != "ajouter" and ident not in ids):
        return dict(defaut, raison="réponse du tri incohérente : ajouté tel quel")
    if action == "rien":
        # 12/11/2026 : le 4B répondait « déjà connu » en montrant la ligne « mon capitaine » pour une info sur le téléphone.
        # « Déjà connu » seulement si le souvenir désigné reprend au moins la moitié des mots de la nouvelle information.
        existant = dict((int(i), t) for i, t in existants).get(ident, "")
        m, e = _mots(nouveau), _mots(existant)
        if not m or len(m & e) / len(m) < 0.5:
            return dict(defaut, raison="« déjà connu » sans souvenir qui en parle : ajouté")
        return {"action": "rien", "id": ident, "texte": existant, "raison": raison}
    if action == "supprimer" and not OUBLI.search(nouveau):
        action, texte = "mettre_a_jour", nouveau   # prudence : on remplace au lieu d'effacer
    if action == "mettre_a_jour" and (not texte or SECRET.search(texte)):
        texte = nouveau
    if action == "mettre_a_jour" and not OUBLI.search(nouveau):
        # 12/11/2026 : le 4B réécrivait la ligne en perdant l'ancienne information (surchauffe, façon d'allumer…).
        # Mise à jour acceptée seulement si le texte garde ~60 % des mots de l'ancienne ligne ET de la nouvelle info.
        ancien = dict((int(i), t) for i, t in existants).get(ident, "")
        mt, ma, mn = _mots(texte), _mots(ancien), _mots(nouveau)
        garde = lambda mots: (len(mots & mt) / len(mots)) if mots else 1.0
        if garde(ma) < 0.6 or garde(mn) < 0.6:
            return dict(defaut, raison="la mise à jour aurait effacé une information : ajouté à part")
        # 22/11/2026 (test en vrai) : « retiens que je préfère les réponses courtes » -> « Mis à jour : » avec la ligne déjà écrite,
        # mot pour mot. Une « mise à jour » qui ne change rien = déjà connu.
        if texte.strip().rstrip(".") == ancien.strip().rstrip("."):
            return {"action": "rien", "id": ident, "texte": ancien, "raison": "la ligne disait déjà ça"}
    if action == "ajouter":
        texte = nouveau   # on garde les mots de l'utilisateur
        # filet : presque les mêmes mots qu'un souvenir (« j'adore le café noir » / « j'aime le café noir ») = doublon
        m = _mots(nouveau)
        for i, t in existants:
            e = _mots(t)
            if m and e and len(m & e) / len(m | e) >= 0.6 and not OUBLI.search(nouveau):
                return {"action": "rien", "id": int(i), "texte": t, "raison": "presque les mêmes mots qu'un souvenir"}
    return {"action": action, "id": ident if action != "ajouter" else 0, "texte": texte, "raison": raison}


def trier_souvenir(texte, source="utilisateur", modele=None):
    """Comme ajouter_souvenir, mais trie d'abord : ajouter / mettre à jour / supprimer / rien. Renvoie la décision + l'id."""
    texte = (texte or "").strip()
    if not texte:
        raise ValueError("souvenir vide")
    if SECRET.search(texte):
        raise ValueError("refusé : ce texte ressemble à un mot de passe ou une clé, la mémoire ne garde pas ce genre d'information")
    with connexion() as c:
        tous = [(r["id"], r["texte"]) for r in c.execute("SELECT id, texte FROM souvenirs ORDER BY id")]
    if len(tous) > 20:   # au-delà, seulement les plus proches (le petit modèle se perd dans une longue liste)
        proches = {s["id"] for s in chercher(texte, n=8, seuil=0.60, compter=False) if s["genre"] == "souvenir"}
        tous = [t for t in tous if t[0] in proches]
    d = decider(texte, tous, modele)
    if d["action"] == "ajouter":
        d["id"] = ajouter_souvenir(texte, source)
    elif d["action"] == "mettre_a_jour":
        modifier("souvenirs", d["id"], {"texte": d["texte"], "source": source})
    elif d["action"] == "supprimer":
        supprimer("souvenirs", d["id"])
    return d


def trier_profil(chemin, texte, modele=None):
    """Même tri pour profil_utilisateur.md (« !retiens » d'oOTA) : une ligne « - … » par fait.
    Les lignes de consigne (« - (… ») et le surnom « mon capitaine » sont protégés : jamais modifiés ni effacés."""
    texte = (texte or "").strip()
    if not texte:
        raise ValueError("rien à retenir")
    if SECRET.search(texte):
        raise ValueError("refusé : ce texte ressemble à un mot de passe ou une clé, oOTA ne le garde pas")
    try:
        with open(chemin, encoding="utf-8-sig") as f:
            lignes = f.read().splitlines()
    except FileNotFoundError:
        lignes = []
    protegee = lambda l: l.startswith("- (") or "capitaine" in l.lower()
    # les lignes protégées sont montrées au tri (pour voir les doublons) mais ne peuvent être ni modifiées ni effacées
    faits = [(i + 1, l[2:].strip()) for i, l in enumerate(lignes) if l.startswith("- ") and not l.startswith("- (")]
    d = decider(texte, faits, modele)
    if d["action"] in ("mettre_a_jour", "supprimer") and protegee(lignes[d["id"] - 1]):
        if _mots(texte) <= _mots(lignes[d["id"] - 1]):   # « appelle-moi mon capitaine » : déjà dit par la ligne protégée
            d = {"action": "rien", "id": d["id"], "texte": lignes[d["id"] - 1][2:], "raison": "déjà dans une ligne protégée"}
        else:
            d = {"action": "ajouter", "id": 0, "texte": texte, "raison": "ligne protégée : ajouté à part"}
    if d["action"] == "ajouter":
        while lignes and not lignes[-1].strip():
            lignes.pop()
        lignes.append("- " + texte)
    elif d["action"] == "mettre_a_jour":
        lignes[d["id"] - 1] = "- " + d["texte"]
    elif d["action"] == "supprimer":
        del lignes[d["id"] - 1]
    if d["action"] != "rien":
        # écriture atomique : le profil est écrit à côté puis renommé (une coupure en plein « w » le laissait vide)
        tmp = chemin + ".tmp"
        with open(tmp, "w", encoding="utf-8-sig", newline="\r\n") as f:
            f.write("\n".join(lignes) + "\n")
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, chemin)
    return d


def ajouter_projet(nom, description="", etat="en cours"):
    with connexion() as c:
        return c.execute("INSERT INTO projets(nom, description, etat, date) VALUES (?,?,?,?)",
                         (nom, description, etat, _maintenant())).lastrowid


def lister(table="souvenirs", limite=200):
    if table not in TABLES:
        raise ValueError("table inconnue : " + table)
    with connexion() as c:
        return _dicts(c.execute("SELECT * FROM %s ORDER BY id DESC LIMIT ?" % table, (limite,)).fetchall())


COLONNES_MODIFIABLES = {"souvenirs": ("texte", "source"), "projets": ("nom", "description", "etat"),
                        "decisions": ("decision", "pourquoi"), "missions": ("synthese", "etat")}


def modifier(table, ident, champs):
    autorisees = COLONNES_MODIFIABLES.get(table)
    if not autorisees:
        raise ValueError("cette table ne se modifie pas : " + table)
    champs = {k: v for k, v in champs.items() if k in autorisees}
    if not champs:
        raise ValueError("aucun champ modifiable (autorisés : %s)" % ", ".join(autorisees))
    if table == "souvenirs" and "texte" in champs:
        if SECRET.search(champs["texte"]):
            raise ValueError("refusé : ressemble à un mot de passe ou une clé")
        champs["vecteur"] = _vecteur_sur(champs["texte"])
    with connexion() as c:
        n = c.execute("UPDATE %s SET %s WHERE id=?" % (table, ", ".join("%s=?" % k for k in champs)),
                      list(champs.values()) + [int(ident)]).rowcount
    return n


def supprimer(table, ident):
    """Supprime UNE ligne (demandé explicitement par l'utilisateur, depuis l'interface ou la ligne de commande)."""
    if table not in TABLES:
        raise ValueError("table inconnue : " + table)
    with connexion() as c:
        if table == "missions":
            for t in ("echanges", "desaccords", "decisions"):
                c.execute("DELETE FROM %s WHERE mission_id=?" % t, (int(ident),))
        return c.execute("DELETE FROM %s WHERE id=?" % table, (int(ident),)).rowcount


VIDES = set("avec dans pour quoi quel quelle quels quelles est-ce mais sans sous sont etre être avoir fait faire elle elles nous vous ils leur leurs cette ceci cela comme plus moins tout tous toute très bien aussi alors donc encore entre depuis vers chez parce pourquoi comment combien quand demande réponse l'équipe".split())


def _mots(t):
    import unicodedata
    t = unicodedata.normalize("NFD", t.lower().replace("œ", "oe").replace("æ", "ae"))
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    return {m for m in re.findall(r"[a-z0-9]{4,}", t) if m not in VIDES}


PETITS = set("le la les de du des un une et ou en au aux je tu il on me ma mon mes ta ton tes sa son ses ce qu que qui ne pas est ai as a y".split())


def _jetons(t):
    """Mots exacts pour FTS5 : sans accents, 2 lettres ou plus, chiffres compris (« 69003 », « B12 »)."""
    import unicodedata
    t = unicodedata.normalize("NFD", (t or "").lower().replace("œ", "oe").replace("æ", "ae"))   # « sœur » = « soeur »
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    return [m for m in dict.fromkeys(re.findall(r"[a-z0-9]{2,}", t)) if m not in VIDES and m not in PETITS]


def _mots_exacts(c, table, requete):
    """{id: nombre de mots de la requête présents} par FTS5 (idée n°9)."""
    jetons = _jetons(requete)
    if not jetons:
        return {}, jetons
    try:
        ids = [r[0] for r in c.execute("SELECT rowid FROM %s WHERE %s MATCH ? ORDER BY rank LIMIT 50" % (table, table),
                                       # l'index FTS garde « œ » tel quel : on cherche aussi cette forme
                                       (" OR ".join('"%s"' % v for j in jetons for v in dict.fromkeys((j, j.replace("oe", "œ")))),))]
    except sqlite3.OperationalError:
        return {}, jetons
    return {i: 0 for i in ids}, jetons


def chercher(requete, n=5, seuil=0.70, compter=True):
    """Souvenirs et missions passées les plus proches.

    nomic-embed-text est faible en français : des textes sans rapport obtiennent souvent 0,6 à 0,68.
    Score = proximité par le sens + 0,05 par mot important en commun (3 au maximum), seuil 0,70.
    Idée n°9 : + mots exacts (FTS5). Un résultat qui contient un nombre / code de la question, ou au moins la
    moitié de ses mots, passe le seuil même si le sens est faible.
    Idée n°8 : un souvenir qui a souvent servi gagne un peu (+0,01 par usage, 0,03 au maximum) ; ceux renvoyés
    sont comptés (compter=False pour une simple consultation). Sans Ollama : mots en commun seulement."""
    res = []
    try:
        q = array("f")
        q.frombytes(vecteur(requete, "search_query: "))
    except Exception:
        q = None
    with connexion() as c:
        lignes = [("souvenir", r["id"], r["date"], r["texte"], r["vecteur"], r["texte"], r["utilisations"] or 0)
                  for r in c.execute("SELECT id, date, texte, vecteur, utilisations FROM souvenirs")]
        # pour une mission, les mots en commun se comptent sur la DEMANDE seulement (la réponse, longue, partage des mots par hasard)
        lignes += [("mission", r["id"], r["date"], "Demande : %s\nRéponse de l'équipe : %s" % (r["demande"], r["synthese"]), r["vecteur"], r["demande"], 0)
                   for r in c.execute("SELECT id, date, demande, synthese, vecteur FROM missions WHERE synthese IS NOT NULL AND synthese != ''")]
        exacts = {"souvenir": _mots_exacts(c, "souvenirs_fts", requete)[0], "mission": _mots_exacts(c, "missions_fts", requete)[0]}
    mots = _mots(requete)
    jetons = _jetons(requete)
    for genre, ident, date, texte, v, lex, usages in lignes:
        communs = len(mots & _mots(lex))
        if q is not None and v:
            a = array("f")
            a.frombytes(v)
            score = sum(x * y for x, y in zip(q, a)) + 0.05 * min(communs, 3)
        else:
            score = communs / (len(mots) or 1)
        if ident in exacts[genre] and jetons:
            trouves = set(jetons) & set(_jetons(lex))
            part = len(trouves) / len(jetons)
            if any(ch.isdigit() for j in trouves for ch in j) or part >= 0.5:
                score = max(score, seuil + 0.1 * part)
        score += 0.01 * min(usages, 3)
        if score >= seuil:
            res.append({"genre": genre, "id": ident, "date": date, "texte": texte, "score": round(score, 2)})
    res.sort(key=lambda r: -r["score"])
    res = res[:n]
    if compter:
        ids = [r["id"] for r in res if r["genre"] == "souvenir"]
        if ids:
            with connexion() as c:
                c.executemany("UPDATE souvenirs SET utilisations = COALESCE(utilisations, 0) + 1, derniere_utilisation = ? WHERE id = ?",
                              [(_maintenant(), i) for i in ids])
    return res


def a_nettoyer(jours=90):
    """Idée n°8 : souvenirs jamais utilisés depuis plus de `jours` jours. On LISTE seulement : c'est l'utilisateur
    qui décide de supprimer (interface ou --memoire supprimer souvenirs <n°>)."""
    limite = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(time.time() - jours * 86400))
    with connexion() as c:
        return _dicts(c.execute("SELECT id, date, texte, utilisations, derniere_utilisation FROM souvenirs "
                                "WHERE COALESCE(derniere_utilisation, date) < ? AND COALESCE(utilisations, 0) = 0 ORDER BY date",
                                (limite,)).fetchall())


if __name__ == "__main__":
    # python -I -X utf8 memoire.py --trier-profil <fichier> <texte>   (utilisé par « !retiens » d'oOTA)
    import sys
    if len(sys.argv) > 3 and sys.argv[1] == "--trier-profil":
        try:
            print(json.dumps(trier_profil(sys.argv[2], " ".join(sys.argv[3:])), ensure_ascii=False))
        except ValueError as e:
            print(json.dumps({"action": "refus", "raison": str(e)}, ensure_ascii=False))
    else:
        print("usage : memoire.py --trier-profil <fichier> <texte>")
