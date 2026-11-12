# -*- coding: utf-8 -*-
"""Base de connaissances locale : recherche « par le sens » dans les documents de l'utilisateur.

Usage :
  python connaissances.py index            -> (re)indexe les documents (seulement les fichiers nouveaux ou modifiés)
  python connaissances.py chercher "texte"  -> affiche les passages les plus proches
  python connaissances.py mcp              -> serveur MCP (stdio) pour Goose : outil chercher_documents

Tout reste sur le PC : les textes sont transformés en vecteurs par Ollama (modèle nomic-embed-text).
"""
import json, os, re, sys, time, zipfile, html, urllib.request, site, logging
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
DOSSIERS = [os.path.join(PROFIL, d) for d in ("Documents", "Desktop", "Downloads", "OneDrive")]
EXTENSIONS = {".txt", ".md", ".csv", ".docx", ".pdf"}
EXCLURE = re.compile(r"[\\/](node_modules|\.git|venv|\.venv|__pycache__|site-packages|__MACOSX|reconstruction|conseil_logs|amelioration)[\\/]", re.I)
TAILLE_MAX_FICHIER = 25 * 1024 * 1024
MORCEAU, CHEVAUCHEMENT, MAX_MORCEAUX = 1000, 150, 150
STOCKAGE = os.path.join(os.environ.get("LOCALAPPDATA", PROFIL), "GooseConnaissances")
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


def decouper(texte):
    texte = re.sub(r"[ \t\r\f\v]+", " ", texte)
    texte = re.sub(r"\n\s*\n+", "\n\n", texte).strip()
    morceaux, i = [], 0
    while i < len(texte) and len(morceaux) < MAX_MORCEAUX:
        m = texte[i:i + MORCEAU]
        if len(m.strip()) > 40:
            morceaux.append(m.strip())
        i += MORCEAU - CHEVAUCHEMENT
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
    # Regroupe les anciens morceaux par fichier pour réutiliser les vecteurs des fichiers inchangés
    par_fichier = {}
    for k, m in enumerate(ancien["morceaux"]):
        par_fichier.setdefault(m["f"], []).append(k)
    meta = {"fichiers": {}, "morceaux": []}
    vecs = array("f")
    nouveaux = reutilises = erreurs = 0
    for chemin, mtime, taille in lister_fichiers():
        info = ancien["fichiers"].get(chemin)
        if info and info["mtime"] == mtime and info["taille"] == taille:
            for k in par_fichier.get(chemin, []):
                meta["morceaux"].append(ancien["morceaux"][k])
                vecs.extend(anciens_vecs[k * DIM:(k + 1) * DIM])
            meta["fichiers"][chemin] = info
            reutilises += 1
            continue
        try:
            morceaux = decouper(lire_texte(chemin))
        except Exception as e:
            erreurs += 1
            print("  illisible :", chemin, "(", type(e).__name__, ")")
            continue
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
    print("Index terminé : %d fichiers (%d nouveaux/modifiés, %d inchangés, %d illisibles), %d morceaux, %.0f s"
          % (len(meta["fichiers"]), nouveaux, reutilises, erreurs, len(meta["morceaux"]), time.time() - debut))


def chercher(requete, n=5):
    meta, vecs = charger()
    if not meta["morceaux"]:
        return "La base de connaissances est vide : lance d'abord « python connaissances.py index »."
    # Fichiers dont le NOM correspond (le modèle utilise parfois cet outil pour chercher un nom de fichier)
    mots = [m.lower() for m in re.findall(r"[\w.-]{4,}", requete)]
    par_nom = [f for f in meta["fichiers"] if any(m in os.path.basename(f).lower() for m in mots)][:5]
    entete = ""
    if par_nom:
        entete = "Fichiers dont le nom correspond :\n" + "\n".join("  " + f for f in par_nom) + "\n\nPassages proches par le sens :\n"
    q = vecteurs([requete], "search_query: ")[0]
    scores = []
    for k in range(len(meta["morceaux"])):
        v = vecs[k * DIM:(k + 1) * DIM]
        scores.append((sum(a * b for a, b in zip(q, v)), k))
    scores.sort(reverse=True)
    lignes, vus = [], {}
    for s, k in scores:
        m = meta["morceaux"][k]
        if vus.get(m["f"], 0) >= 2:      # au plus 2 passages par fichier
            continue
        vus[m["f"]] = vus.get(m["f"], 0) + 1
        extrait = re.sub(r"\s+", " ", m["t"])[:400]
        lignes.append("[%d] %s (pertinence %.2f)\n    %s" % (len(lignes) + 1, m["f"], s, extrait))
        if len(lignes) >= n:
            break
    return entete + "\n".join(lignes)


# ---------- Serveur MCP pour Goose ----------
def serveur_mcp():
    entree = open(sys.stdin.fileno(), "r", encoding="utf-8", closefd=False)
    sortie = open(sys.stdout.fileno(), "w", encoding="utf-8", closefd=False, newline="\n")

    def envoyer(o):
        sortie.write(json.dumps(o, ensure_ascii=False) + "\n")
        sortie.flush()

    outils = [{
        "name": "chercher_documents",
        "description": "Cherche par le sens dans les documents de l'utilisateur (Documents, Bureau, Téléchargements : txt, md, csv, docx, pdf). "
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
