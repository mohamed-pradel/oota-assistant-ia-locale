# -*- coding: utf-8 -*-
"""Chaque échec réel de Goose devient tout seul un test du banc d'essai (idée n°16, 16/11/2026).

Pourquoi : le banc ne contenait que des questions écrites à la main ; une erreur vue dans une vraie conversation
pouvait revenir sans que personne ne le voie. Ici, chaque demande RATÉE (outil inexistant, boucle, refus, pas de
réponse finale, appel mal formé) est ajoutée à banc-auto.json ; banc-essai.ps1 -Auto la rejoue.

Le banc ne doit JAMAIS modifier le PC : on ne garde que les demandes en lecture seule (une question, sans verbe
d'action, et la session d'origine n'a rien écrit ni installé). Les autres sont listées sans être ajoutées.

Usage :  python echecs-vers-banc.py              (7 derniers jours, 5 tests ajoutés au plus)
         python echecs-vers-banc.py --jours 14 --max 10 --essai   (--essai : montre sans rien écrire)
"""
import argparse, datetime, hashlib, importlib.util, json, os, re, sqlite3, sys

ICI = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("usage_fiches", os.path.join(ICI, "usage-fiches.py"))
uf = importlib.util.module_from_spec(spec); spec.loader.exec_module(uf)

AUTO = os.path.join(ICI, "banc-auto.json")
BANC = os.path.join(ICI, "banc-essai.json")
RE_DEMANDE = re.compile(r"Demande de l'utilisateur\s*:\s*(.+?)(?:\n\s*\n|\n\(|$)", re.S)
RE_QUESTION = re.compile(r"\?\s*$|^(combien|quel|quelle|quels|quelles|où|ou est|est-ce|c'est quoi|qu'est-ce|quand|pourquoi|"
                         r"liste|montre|affiche|donne|dis-moi|cherche|trouve|y a-t-il|ai-je)\b", re.I)
RE_ACTION = re.compile(r"\b(install|désinstall|desinstall|supprim|efface|lance|ouvre|cré|cree|écri|ecri|modifi|change|déplace|"
                       r"deplace|renomm|range|trie|activ|désactiv|desactiv|règle|regle|mets|met |copie|télécharg|telecharg|envoie|"
                       r"publie|redémarr|redemarr|éteins|eteins|arrête|arrete|corrige|répare|repare|relance|vide|nettoie|joue)", re.I)
RE_ECRIT = re.compile(r"(?i)\b(Set-Content|Out-File|Add-Content|Clear-Content|Remove-Item|Move-Item|Rename-Item|Copy-Item|New-Item|"
                      r"Start-Process|winget|choco|pip|npm|composer|git\s+(clone|config|commit|push)|reg\s+add|Set-ItemProperty|"
                      r"Stop-Process|Invoke-Item)\b|(^|[^\d])>{1,2}\s*[^\s$&]")
OUTILS_ECRIT = ("write", "edit", "text_editor", "pc__lancer_en_fond", "pc__php_extensions", "pc__installer")
SUITES = re.compile(r"^(ok|oui|non|continue|vas-y|retest|ressaye|merci|go)\b", re.I)


def demande_et_ecrit(messages):
    """(texte de la demande de l'utilisateur, la session a-t-elle écrit/installé quelque chose ?, fiche imposée)"""
    demande, ecrit, fiche = None, False, None
    for role, cj, mj in messages:
        try:
            contenu = json.loads(cj)
        except ValueError:
            continue
        for c in contenu:
            if c.get("type") == "text" and role == "user" and demande is None:
                t = c.get("text", "")
                if "<turn-context>" in t:
                    continue
                m = RE_DEMANDE.search(t)
                demande = (m.group(1) if m else t).strip()
                demande = re.sub(r"\s*Réponds UNIQUEMENT à cette demande.*$", "", demande, flags=re.S).strip()   # rappel ajouté par oOTA
                f = uf.RE_FICHE.search(t)
                fiche = f.group(1) if f else None
            elif c.get("type") == "toolRequest":
                v = (c.get("toolCall") or {}).get("value") or {}
                nom = v.get("name") or ""
                if any(nom == o or nom.endswith("__" + o) or nom.startswith(o) for o in OUTILS_ECRIT):
                    ecrit = True
                arg = json.dumps(v.get("arguments") or {}, ensure_ascii=False)
                if RE_ECRIT.search(arg) or re.search(r"(?i)RunAs", arg):
                    ecrit = True
                if nom == "load_skill" and fiche is None:
                    fiche = (v.get("arguments") or {}).get("name")
    return demande, ecrit, fiche


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--jours", type=int, default=7)
    ap.add_argument("--max", type=int, default=5)
    ap.add_argument("--essai", action="store_true")
    a = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    fiches = sorted(d for d in os.listdir(uf.FICHES) if os.path.isfile(os.path.join(uf.FICHES, d, "SKILL.md")))
    auto = json.load(open(AUTO, encoding="utf-8")) if os.path.exists(AUTO) else []
    deja = {t["q"].lower().strip() for t in auto}
    deja |= {t.get("q", "").lower().strip() for t in json.load(open(BANC, encoding="utf-8-sig")).get("goose", [])}
    limite = (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=a.jours)).strftime("%Y-%m-%d %H:%M:%S")
    db = sqlite3.connect("file:" + uf.BASE + "?mode=ro", uri=True)
    ajoutes, ecartes = [], []
    for sid, nom, cree in db.execute("select id, name, created_at from sessions where session_type='user' and created_at >= ? "
                                     "and name not like 'banc%' order by created_at desc", (limite,)).fetchall():
        msgs = db.execute("select role, content_json, metadata_json from messages where session_id=? order by id", (sid,)).fetchall()
        r = uf.analyser(msgs, fiches)
        if not r["graves"]:
            continue
        demande, ecrit, fiche = demande_et_ecrit(msgs)
        if not demande or len(demande) < 12 or len(demande) > 200 or SUITES.match(demande):
            continue
        cle = demande.lower().strip()
        if cle in deja:
            continue
        deja.add(cle)
        pourquoi = ", ".join(sorted(set(r["graves"])))
        # une fiche qui demande les droits administrateur ouvrirait une fenêtre Windows pendant le banc (personne pour cliquer)
        # (fiches lues dans la session, ou fiche d'aujourd'hui qui répondrait à cette demande : 2 mots de sa description)
        mots_demande = set(re.findall(r"\w{4,}", demande.lower()))
        admin = False
        for f in fiches:
            texte = open(os.path.join(uf.FICHES, f, "SKILL.md"), encoding="utf-8").read()
            if not re.search(r"(?i)RunAs|fenêtre de permission|droits administrateur", texte):
                continue
            desc = re.search(r"(?m)^description:\s*(.+)$", texte)
            mots_desc = set(re.findall(r"\w{4,}", desc.group(1).lower())) if desc else set()
            if f in (r["lues"] | r["imposees"] | {fiche}) or len(mots_demande & mots_desc) >= 3:
                admin = True
        if ecrit or admin or RE_ACTION.search(demande) or not RE_QUESTION.search(demande):
            ecartes.append("%s : « %s » (%s ; pas en lecture seule)" % (nom, demande, pourquoi))
            continue
        if len(ajoutes) >= a.max:
            ecartes.append("%s : « %s » (%s ; limite de %d ajouts atteinte)" % (nom, demande, pourquoi, a.max))
            continue
        t = {"id": "auto-" + hashlib.md5(cle.encode("utf-8")).hexdigest()[:6], "q": demande,
             "source": "%s (%s) : %s" % (nom, cree[:16], pourquoi), "ajoute": datetime.date.today().isoformat()}
        if fiche in fiches:
            t["fiche"] = fiche
        ajoutes.append(t)
    print("Tests ajoutés au banc automatique (%d) :" % len(ajoutes))
    for t in ajoutes:
        print("  + %s  « %s »  [%s]" % (t["id"], t["q"], t["source"]))
    print("Échecs non ajoutés (%d) :" % len(ecartes))
    for e in ecartes[:20]:
        print("  - " + e)
    if ajoutes and not a.essai:
        with open(AUTO, "w", encoding="utf-8") as fh:
            json.dump(auto + ajoutes, fh, ensure_ascii=False, indent=2)
        print("Écrit : %s (%d tests). Rejouer : banc-essai.ps1 -Goose -Auto" % (AUTO, len(auto) + len(ajoutes)))


if __name__ == "__main__":
    main()
