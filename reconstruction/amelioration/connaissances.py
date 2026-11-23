# -*- coding: utf-8 -*-
"""Base de connaissances locale : recherche « par le sens » dans les documents de l'utilisateur.

Usage :
  python connaissances.py index            -> (re)indexe les documents (seulement les fichiers nouveaux ou modifiés)
  python connaissances.py chercher "texte"  -> affiche les passages les plus proches
  python connaissances.py mcp              -> serveur MCP (stdio) pour Goose : outil chercher_documents

Tout reste sur le PC : les textes sont transformés en vecteurs par Ollama (modèle nomic-embed-text).
Recherche hybride (idée n°10, 12/11/2026) : 60 % par le sens + 40 % par mots exacts (BM25, sans accents),
morceaux d'environ 250 tokens coupés en fin de phrase, qui se chevauchent un peu. Banc : banc-documents.py.
Second tri (idée n°11) : qwen3.5:4b lit les 15 meilleurs passages et remet les plus utiles en tête (~7 s de plus).
Les petits fichiers de notes avec identifiants (login, mot de passe, lien d'administration) ne sont jamais indexés.
"""
import json, os, re, sys, time, zipfile, html, urllib.request, site, logging, math, unicodedata
from array import array

logging.getLogger("pypdf").setLevel(logging.ERROR)   # avertissements de polices sans importance

# Lancé avec « python -I » (mode isolé) : on ajoute quand même le dossier des bibliothèques de l'utilisateur (pypdf)
try:
    if site.getusersitepackages() not in sys.path:
        sys.path.append(site.getusersitepackages())
except Exception:
    pass

OLLAMA = "http://localhost:11434"
MODELE = "nomic-embed-text"
PROFIL = os.environ.get("USERPROFILE", os.path.expanduser("~"))
def _telechargements():
    """Dossier Téléchargements choisi dans Windows (peut être sur un autre disque depuis le 22/11/2026)."""
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders") as k:
            d = os.path.expandvars(winreg.QueryValueEx(k, "{374DE290-123F-4565-9164-39C4925E467B}")[0])
        if os.path.isdir(d):
            return d
    except Exception:
        pass
    return os.path.join(PROFIL, "Downloads")


DOSSIERS = [os.path.join(PROFIL, d) for d in ("Documents", "Desktop")] + [_telechargements(), os.path.join(PROFIL, "OneDrive")]
EXTENSIONS = {".txt", ".md", ".csv", ".docx", ".pdf"}
EXCLURE = re.compile(r"[\\/](node_modules|\.git|venv|\.venv|__pycache__|site-packages|__MACOSX|reconstruction|conseil_logs|amelioration|vendor)[\\/]", re.I)
TAILLE_MAX_FICHIER = 25 * 1024 * 1024
# ~1000 caractères ≈ 250 tokens, coupés en fin de phrase, 150 de chevauchement.
# Mesuré le 12/11/2026 (banc-documents.py, 16 questions) : des morceaux de 2000 caractères (~500 tokens)
# faisaient MOINS bien (top 5 : 14/16 contre 15/16 ; top 1 : 10/16 contre 12/16).
MORCEAU, CHEVAUCHEMENT, MAX_MORCEAUX = 1000, 150, 150
VERSION_INDEX = 2          # changer ce numéro force la réindexation complète (découpage différent)
POIDS_MOTS = 0.4           # part de la recherche par mots exacts (le reste : par le sens) ; 0,4 = meilleur au banc
STOCKAGE = os.environ.get("OOTA_CONNAISSANCES_DIR") or os.path.join(os.environ.get("LOCALAPPDATA", PROFIL), "GooseConnaissances")
F_META, F_VECS = os.path.join(STOCKAGE, "index.json"), os.path.join(STOCKAGE, "vecteurs.bin")
DIM = 768


# ---------- Ollama ----------
def vecteurs(textes, prefixe):
    corps = json.dumps({"model": MODELE, "input": [prefixe + t for t in textes], "truncate": True,
                        "keep_alive": "5m", "options": {"num_ctx": 2048}}).encode("utf-8")
    req = urllib.request.Request(OLLAMA + "/api/embed", data=corps, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=300) as r:
        res = json.loads(r.read().decode("utf-8"))["embeddings"]
    sortie = []
    for v in res:
        n = sum(x * x for x in v) ** 0.5 or 1.0
        sortie.append([x / n for x in v])
    return sortie


# ---------- Lecture des fichiers ----------
def lire_texte(chemin):
    ext = os.path.splitext(chemin)[1].lower()
    if ext == ".docx":
        with zipfile.ZipFile(chemin) as z:
            x = z.read("word/document.xml").decode("utf-8", "ignore")
        x = re.sub(r"</w:p>|<w:br/>|<w:tab/>", "\n", x)
        return html.unescape(re.sub(r"<[^>]+>", "", x))
    if ext == ".pdf":
        from pypdf import PdfReader
        lecteur = PdfReader(chemin)
        pages = []
        for i, p in enumerate(lecteur.pages[:300]):
            try:
                pages.append(p.extract_text() or "")
            except Exception:
                pass
        return "\n".join(pages)
    with open(chemin, "rb") as f:
        brut = f.read(TAILLE_MAX_FICHIER)
    for enc in ("utf-8-sig", "cp1252"):
        try:
            return brut.decode(enc)
        except UnicodeDecodeError:
            continue
    return brut.decode("utf-8", "ignore")


# ---------- Fichiers d'identifiants : jamais indexés (12/11/2026, demande de l'utilisateur) ----------
R_SECRET_CLE = re.compile(r"(?i)\b(mot de passe|mdp|password|passwd|pwd|pass|identifiant|login)\b\s*[:=]\s*[^\s{<%$]")
R_SECRET_ADMIN = re.compile(r"(?i)wp-admin|cpsess|roundcube|webmail|cpanel")
R_MAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+")
R_JETON = re.compile(r"(?<!\S)(?=\S*[A-Z])(?=\S*[a-z])(?=\S*\d)(?=\S*[^\w\s])[^\s/]{8,40}(?!\S)")   # ressemble à un mot de passe


def ressemble_identifiants(texte):
    """Petit fichier de notes avec identifiants (« login : … », lien d'administration, mail + mot de passe)."""
    if len(texte) > 3000:
        return False
    return bool(R_SECRET_CLE.search(texte) or R_SECRET_ADMIN.search(texte) or (R_MAIL.search(texte) and R_JETON.search(texte)))


def morceau_secret(t):
    """Dans un gros fichier : un passage avec « password: » ET une valeur qui ressemble à un mot de passe."""
    return bool(R_SECRET_CLE.search(t) and R_JETON.search(t))


FIN_PHRASE = re.compile(r"\n\n|\n|[.!?;:](\s)")


def _coupe(texte, debut, fin, cible):
    """Position de coupe propre (fin de paragraphe, de ligne ou de phrase) entre debut et fin, la plus proche de cible."""
    meilleure = None
    for m in FIN_PHRASE.finditer(texte, debut, fin):
        p = m.end()
        if meilleure is None or abs(p - cible) < abs(meilleure - cible):
            meilleure = p
    return meilleure


def decouper(texte):
    texte = re.sub(r"[ \t\r\f\v]+", " ", texte)
    texte = re.sub(r"\n\s*\n+", "\n\n", texte).strip()
    morceaux, i, n = [], 0, len(texte)
    while i < n and len(morceaux) < MAX_MORCEAUX:
        fin = min(n, i + MORCEAU)
        if fin < n:   # couper en fin de phrase dans le dernier quart du morceau, sinon couper net
            fin = _coupe(texte, i + MORCEAU * 3 // 4, fin, fin) or fin
        m = texte[i:fin].strip()
        if len(m) > 40:
            morceaux.append(m)
        if fin >= n:
            break
        # le morceau suivant reprend ~CHEVAUCHEMENT caractères avant, au début d'une phrase si possible
        suivant = _coupe(texte, max(i + 1, fin - CHEVAUCHEMENT - 150), fin - 1, fin - CHEVAUCHEMENT) or (fin - CHEVAUCHEMENT)
        i = max(i + 1, suivant)
    return morceaux


def lister_fichiers():
    for racine in DOSSIERS:
        if not os.path.isdir(racine):
            continue
        for dossier, sous, fichiers in os.walk(racine):
            sous[:] = [s for s in sous if not EXCLURE.search(os.path.join(dossier, s) + os.sep)]
            for nom in fichiers:
                chemin = os.path.join(dossier, nom)
                if os.path.splitext(nom)[1].lower() in EXTENSIONS and not nom.startswith(("~$", "._")):
                    try:
                        st = os.stat(chemin)
                    except OSError:
                        continue
                    if 0 < st.st_size <= TAILLE_MAX_FICHIER:
                        yield chemin, int(st.st_mtime), st.st_size


# ---------- Index ----------
def charger():
    if not (os.path.exists(F_META) and os.path.exists(F_VECS)):
        return {"fichiers": {}, "morceaux": []}, array("f")
    with open(F_META, encoding="utf-8") as f:
        meta = json.load(f)
    vecs = array("f")
    with open(F_VECS, "rb") as f:
        vecs.frombytes(f.read())
    return meta, vecs


def indexer():
    debut = time.time()
    ancien, anciens_vecs = charger()
    if ancien.get("version") != VERSION_INDEX:   # découpage changé : tout refaire
        if ancien["morceaux"]:
            print("Nouvelle version du découpage : réindexation complète (peut prendre 20 à 40 min).")
        ancien, anciens_vecs = {"fichiers": {}, "morceaux": []}, array("f")
    # Regroupe les anciens morceaux par fichier pour réutiliser les vecteurs des fichiers inchangés
    par_fichier = {}
    for k, m in enumerate(ancien["morceaux"]):
        par_fichier.setdefault(m["f"], []).append(k)
    meta = {"version": VERSION_INDEX, "fichiers": {}, "morceaux": []}
    vecs = array("f")
    nouveaux = reutilises = erreurs = secrets = 0
    for chemin, mtime, taille in lister_fichiers():
        info = ancien["fichiers"].get(chemin)
        if info and info["mtime"] == mtime and info["taille"] == taille:
            garder = [k for k in par_fichier.get(chemin, []) if not morceau_secret(ancien["morceaux"][k]["t"])]
            if ressemble_identifiants("\n".join(ancien["morceaux"][k]["t"] for k in par_fichier.get(chemin, []))):
                secrets += 1
                continue
            for k in garder:
                meta["morceaux"].append(ancien["morceaux"][k])
                vecs.extend(anciens_vecs[k * DIM:(k + 1) * DIM])
            meta["fichiers"][chemin] = info
            reutilises += 1
            continue
        try:
            texte = lire_texte(chemin)
        except Exception as e:
            erreurs += 1
            print("  illisible :", chemin, "(", type(e).__name__, ")")
            continue
        if ressemble_identifiants(texte):   # notes avec identifiants : jamais dans l'index (nom du fichier non affiché)
            secrets += 1
            continue
        morceaux = [m for m in decouper(texte) if not morceau_secret(m)]
        for j in range(0, len(morceaux), 32):
            lot = morceaux[j:j + 32]
            for t, v in zip(lot, vecteurs(lot, "search_document: ")):
                meta["morceaux"].append({"f": chemin, "t": t})
                vecs.extend(v)
        meta["fichiers"][chemin] = {"mtime": mtime, "taille": taille}
        nouveaux += 1
        print("  indexé :", chemin, "(%d morceaux)" % len(morceaux))
    os.makedirs(STOCKAGE, exist_ok=True)
    with open(F_META, "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False)
    with open(F_VECS, "wb") as f:
        vecs.tofile(f)
    print("Index terminé : %d fichiers (%d nouveaux/modifiés, %d inchangés, %d illisibles, %d écartés car ils contiennent des identifiants), %d morceaux, %.0f s"
          % (len(meta["fichiers"]), nouveaux, reutilises, erreurs, secrets, len(meta["morceaux"]), time.time() - debut))


MOTS_VIDES = set("""le la les un une des du de d l et ou en au aux a à ce cet cette ces qui que quoi dont où pour par sur dans avec
sans sous est sont il elle ils elles on je tu nous vous mon ma mes ton ta tes son sa ses leur leurs ne pas plus se s y
comment quel quelle quels quelles the of and to in is for on with it this that are be as at or by an from""".split())
_cache = {"cle": None}


def mots_de(texte):
    """Mots en minuscules, sans accents (« Hébergement » = « hebergement »), chiffres gardés, mots vides retirés."""
    t = unicodedata.normalize("NFD", texte.lower().replace("œ", "oe").replace("æ", "ae"))
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    return [m for m in re.findall(r"[a-z0-9]+", t) if m not in MOTS_VIDES and (len(m) > 1 or m.isdigit())]


def _index_mots(meta):
    """Index BM25 des morceaux (gardé en mémoire tant que l'index sur disque ne change pas)."""
    cle = (os.path.getmtime(F_META), len(meta["morceaux"])) if os.path.exists(F_META) else None
    if _cache["cle"] == cle and cle is not None:
        return _cache
    postings, longueurs = {}, []
    for k, m in enumerate(meta["morceaux"]):
        compte = {}
        for w in mots_de(m["t"]):
            compte[w] = compte.get(w, 0) + 1
        longueurs.append(sum(compte.values()))
        for w, c in compte.items():
            postings.setdefault(w, []).append((k, c))
    _cache.update(cle=cle, postings=postings, longueurs=longueurs,
                  moyenne=(sum(longueurs) / len(longueurs)) if longueurs else 1.0)
    return _cache


def scores_mots(meta, requete, k1=1.2, b=0.75):
    ix = _index_mots(meta)
    n, scores = len(ix["longueurs"]), {}
    for w in set(mots_de(requete)):
        liste = ix["postings"].get(w)
        if not liste:
            continue
        idf = math.log(1 + (n - len(liste) + 0.5) / (len(liste) + 0.5))
        for k, c in liste:
            l = ix["longueurs"][k]
            scores[k] = scores.get(k, 0.0) + idf * c * (k1 + 1) / (c + k1 * (1 - b + b * l / ix["moyenne"]))
    return scores


def classer(meta, vecs, requete, poids_mots=None):
    """Liste (score, k, sens brut, mots) triée : 60 % sens + 40 % mots exacts, chaque partie ramenée entre 0 et 1.
    Le score de tri est RELATIF (le 1er vaut toujours ~1) : pour juger si c'est hors sujet, regarder le sens brut."""
    poids = POIDS_MOTS if poids_mots is None else poids_mots
    q = vecteurs([requete], "search_query: ")[0]
    sens = [sum(a * b for a, b in zip(q, vecs[k * DIM:(k + 1) * DIM])) for k in range(len(meta["morceaux"]))]
    if not sens:
        return []
    haut = max(sens)
    plancher = sorted(sens)[len(sens) // 2]          # la médiane : un passage « moyen » vaut 0
    etendue = (haut - plancher) or 1.0
    mots = scores_mots(meta, requete) if poids > 0 else {}
    haut_mots = max(mots.values()) if mots else 0.0
    res = []
    for k, s in enumerate(sens):
        ns = max(0.0, (s - plancher) / etendue)
        nm = (mots.get(k, 0.0) / haut_mots) if haut_mots else 0.0
        res.append(((1 - poids) * ns + poids * nm, k, s, nm))
    res.sort(reverse=True)
    return res


MODELE_TRI = "qwen3.5:4b"   # le modèle rapide d'oOTA (déjà sur la carte graphique)
NB_CANDIDATS = 15           # mesuré : la bonne réponse la plus lointaine du banc était 15e


def candidats(meta, scores, nb):
    """Les nb meilleurs passages, au plus 2 par fichier : liste de (k, sens, mots)."""
    vus, res = {}, []
    for _, k, sens, nm in scores:
        f = meta["morceaux"][k]["f"]
        if vus.get(f, 0) >= 2:
            continue
        vus[f] = vus.get(f, 0) + 1
        res.append((k, sens, nm))
        if len(res) >= nb:
            break
    return res


def retrier(requete, meta, cands):
    """Second tri (idée n°11) : le petit modèle lit les candidats et donne les plus utiles, dans l'ordre.
    Les autres gardent leur ordre d'origine derrière. En cas de problème (Ollama absent, réponse vide) : ordre inchangé."""
    liste = "\n".join("[%d] (%s) %s" % (i + 1, os.path.basename(meta["morceaux"][k]["f"]),
                                         re.sub(r"\s+", " ", meta["morceaux"][k]["t"])[:350]) for i, (k, _, _) in enumerate(cands))
    schema = {"type": "object", "required": ["meilleurs"],
              "properties": {"meilleurs": {"type": "array", "items": {"type": "integer"}}}}
    corps = json.dumps({
        "model": MODELE_TRI, "stream": False, "think": False, "format": schema,
        "options": {"num_ctx": 16384, "temperature": 0, "num_predict": 60},   # même num_ctx que partout ($ctxRapide d'assistant.ps1) : pas de rechargement
        "messages": [
            {"role": "system", "content": "Tu classes des extraits de documents trouvés pour une recherche. Réponds uniquement en JSON."},
            {"role": "user", "content":
                "Recherche : %s\n\nExtraits (numéro, nom du fichier, texte) :\n%s\n\n"
                "Donne dans « meilleurs » les numéros des extraits qui répondent VRAIMENT à la recherche, du plus utile au moins utile, "
                "5 au maximum. Un extrait qui contient exactement le numéro, le code ou le nom cherché est très utile. "
                "Le nom du fichier compte aussi. N'invente pas de numéro. Liste vide si aucun ne correspond." % (requete, liste)}]
    }).encode("utf-8")
    try:
        req = urllib.request.Request(OLLAMA + "/api/chat", data=corps, headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=90) as r:
            texte = json.loads(r.read().decode("utf-8"))["message"]["content"]
        choix = json.loads(texte).get("meilleurs") or []
    except Exception:
        return cands, False
    ordre, pris = [], set()
    for x in choix:
        if isinstance(x, int) and 1 <= x <= len(cands) and x not in pris:
            pris.add(x)
            ordre.append(cands[x - 1])
    if not ordre:
        # None = le modèle a répondu « aucun extrait ne correspond » (liste vide) ; False = réponse inutilisable
        return cands, (None if choix == [] else False)
    return ordre + [c for i, c in enumerate(cands, 1) if i not in pris], True


# AnythingLLM (mode « query », 13/11/2026) : quand rien ne répond vraiment, le DIRE au lieu de laisser le modèle inventer.
# Vrai après une recherche où le second tri a jugé qu'AUCUN extrait ne répond (les passages restent donnés, mais marqués).
DERNIER_TRI_VIDE = False


def resultats(meta, vecs, requete, n=5, poids_mots=None, tri=True):
    """Passages finaux (k, sens, mots) : recherche hybride, puis second tri par le petit modèle."""
    global DERNIER_TRI_VIDE
    DERNIER_TRI_VIDE = False
    scores = classer(meta, vecs, requete, poids_mots)
    if not tri:
        return candidats(meta, scores, n)
    ordre, etat = retrier(requete, meta, candidats(meta, scores, NB_CANDIDATS))
    DERNIER_TRI_VIDE = etat is None
    return ordre[:n]


def chercher(requete, n=5, poids_mots=None, tri=True):
    meta, vecs = charger()
    if not meta["morceaux"]:
        return "La base de connaissances est vide : lance d'abord « python connaissances.py index »."
    # Fichiers dont le NOM correspond (le modèle utilise parfois cet outil pour chercher un nom de fichier)
    mots = [m.lower() for m in re.findall(r"[\w.-]{4,}", requete)]
    par_nom = [f for f in meta["fichiers"] if any(m in os.path.basename(f).lower() for m in mots)][:5]
    entete = ""
    if par_nom:
        entete = "Fichiers dont le nom correspond :\n" + "\n".join("  " + f for f in par_nom) + "\n\nPassages proches (sens + mots exacts) :\n"
    lignes, exacts = [], False
    for k, sens, nm in resultats(meta, vecs, requete, n, poids_mots, tri):   # au plus 2 passages par fichier
        m = meta["morceaux"][k]
        extrait = re.sub(r"\s+", " ", m["t"])[:400]
        marque = "[mots exacts trouvés] " if nm >= 0.5 else ""
        exacts = exacts or nm >= 0.5
        # « pertinence » = ressemblance de sens brute (indicative seulement : juger l'extrait)
        lignes.append("[%d] %s (pertinence %.2f)\n    %s%s" % (len(lignes) + 1, m["f"], sens, marque, extrait))
        if len(lignes) >= n:
            break
    if DERNIER_TRI_VIDE and not par_nom and not exacts:
        entete = ("ATTENTION : aucun passage ne semble répondre vraiment à cette recherche. Ceux-ci sont seulement les moins éloignés. "
                  "S'ils ne répondent pas, dis franchement que tu n'as rien trouvé dans les documents (n'invente pas), "
                  "ou relance la recherche avec d'autres mots.\n\n") + entete
    # Open WebUI (modèle RAG, 13/11/2026) + idée n°12 : chaque information de la réponse cite sa source
    pied = "\n\nDans ta réponse, cite la source de chaque information : le nom du fichier (et son numéro [n])." if lignes else ""
    return entete + "\n".join(lignes) + pied


# ---------- Serveur MCP pour Goose ----------
def serveur_mcp():
    entree = open(sys.stdin.fileno(), "r", encoding="utf-8", closefd=False)
    sortie = open(sys.stdout.fileno(), "w", encoding="utf-8", closefd=False, newline="\n")

    def envoyer(o):
        sortie.write(json.dumps(o, ensure_ascii=False) + "\n")
        sortie.flush()

    outils = [{
        "name": "chercher_documents",
        "description": "Cherche par le sens ET par mots exacts (numéros, codes, noms) dans les documents de l'utilisateur (Documents, Bureau, Téléchargements : txt, md, csv, docx, pdf). "
                       "À utiliser quand l'utilisateur demande de retrouver une information ou un document sur son PC sans connaître le nom du fichier. "
                       "Renvoie les chemins des fichiers et des extraits. "
                       "Pour trouver un fichier dont on connaît le NOM, utilise plutôt shell avec Get-ChildItem -Recurse -Filter \"*nom*\".",
        "inputSchema": {"type": "object", "properties": {"requete": {"type": "string", "description": "Ce qu'il faut retrouver, en quelques mots"}},
                        "required": ["requete"]}}]
    for ligne in entree:
        ligne = ligne.lstrip("﻿ï»¿")   # caractère invisible (BOM) parfois ajouté en tête de flux
        if not ligne.strip():
            continue
        try:
            msg = json.loads(ligne)
        except ValueError:
            continue
        mid, methode = msg.get("id"), msg.get("method")
        if methode == "initialize":
            v = (msg.get("params") or {}).get("protocolVersion", "2024-11-05")
            envoyer({"jsonrpc": "2.0", "id": mid, "result": {"protocolVersion": v, "capabilities": {"tools": {}},
                                                             "serverInfo": {"name": "documents", "version": "1.0"}}})
        elif methode == "ping":
            envoyer({"jsonrpc": "2.0", "id": mid, "result": {}})
        elif methode == "tools/list":
            envoyer({"jsonrpc": "2.0", "id": mid, "result": {"tools": outils}})
        elif methode == "tools/call":
            p = msg.get("params") or {}
            try:
                texte, erreur = chercher((p.get("arguments") or {}).get("requete", "")), False
            except Exception as e:
                texte, erreur = "Erreur : %s (Ollama est-il lancé ?)" % e, True
            envoyer({"jsonrpc": "2.0", "id": mid, "result": {"content": [{"type": "text", "text": texte}], "isError": erreur}})
        elif mid is not None:
            envoyer({"jsonrpc": "2.0", "id": mid, "error": {"code": -32601, "message": "Méthode inconnue"}})


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "index":
        indexer()
    elif cmd == "chercher" and len(sys.argv) > 2:
        print(chercher(" ".join(sys.argv[2:])))
    elif cmd == "mcp":
        serveur_mcp()
    else:
        print(__doc__)
