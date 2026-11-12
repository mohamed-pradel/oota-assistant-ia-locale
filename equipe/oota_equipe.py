# -*- coding: utf-8 -*-
"""oOTA, chef d'orchestre de l'équipe d'IA locales (mode « mission »).

  python -I oota_equipe.py --mission "demande"        mission complète (profil « complet », modèles 14B)
       options : --leger (petits modèles)  --sans-goose  --roles fichier.json  --muet
                 --depuis-goose (lancée par Goose : ne pas refuser parce que goose.exe tourne ; implique --sans-goose)
  python -I oota_equipe.py --souvenir "texte"          enregistre un souvenir dans la mémoire commune
  python -I oota_equipe.py --memoire lister [table]    souvenirs | missions | decisions | projets | desaccords | echanges
  python -I oota_equipe.py --memoire chercher "texte"
  python -I oota_equipe.py --memoire nettoyer [jours]  liste les souvenirs jamais utilisés depuis 90 jours (ne supprime rien)
  python -I oota_equipe.py --memoire modifier <table> <id> "nouveau texte"
  python -I oota_equipe.py --memoire supprimer <table> <id>
  python -I oota_equipe.py --etat                      état de la machine et des modèles
  python -I oota_equipe.py --tester-modele qwen3:14b   test individuel (vitesse, placement GPU/CPU)

Chaîne d'une mission : souvenirs -> plan (cerveau) -> agents un par un (chacun lit le travail des
précédents) -> comparaison (accords / désaccords) -> vérification des désaccords (justifier ou corriger)
-> critique croisée -> correction -> synthèse (cerveau). Un seul gros modèle chargé à la fois.
Les agents n'exécutent aucune commande : une vérification sur le PC est confiée à Goose (lecture seule).
"""
import json, os, re, subprocess, sys, time, traceback, urllib.request, urllib.error

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)
sys.path.insert(0, ICI)                                   # lancé avec « python -I » : le dossier du script n'est pas dans sys.path
sys.path.append(os.path.join(PROJET, "amelioration"))     # base de connaissances existante (connaissances.py)
try:
    import site
    if site.getusersitepackages() not in sys.path:
        sys.path.append(site.getusersitepackages())       # problème n°17 du journal (pypdf installé avec --user)
except Exception:
    pass

import ressources as R
import memoire as M
import bac_a_sable as B
CORRECTIONS_CODE_MAX = 3      # plan du 11/11/2026, étape 4 : 3 essais de correction au maximum après les tests

F_ROLES = os.path.join(ICI, "roles.json")
F_ETAT = os.path.join(ICI, "memoire", "etat.json")
F_VERROU = os.path.join(ICI, "memoire", "mission.lock")
D_LOGS = os.path.join(ICI, "missions_logs")
GOOSE = os.path.join(os.environ.get("USERPROFILE", ""), ".local", "bin", "goose.exe")
# Rôle « documents » retiré le 11/11/2026 : le cerveau reçoit lui-même les passages des documents (un chargement de modèle en moins).
# Il reste dans NOMS pour afficher les anciennes missions.
ROLES_PLAN = ["raisonnement", "technique", "goose"]
NOMS = {"cerveau": "oOTA (cerveau)", "raisonnement": "Agent Raisonnement", "technique": "Agent Technique",
        "documents": "Agent Documents", "critique": "Agent Critique", "secours": "Agent de secours", "goose": "Goose (PC)",
        "bac_a_sable": "Bac à sable (code exécuté)"}
MUET = False


def dire(*t):
    if not MUET:
        print(*t, flush=True)


def lire_json(chemin, defaut=None):
    try:
        with open(chemin, encoding="utf-8-sig") as f:
            return json.load(f)
    except Exception:
        return defaut


def ecrire_json(chemin, obj):
    tmp = chemin + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)
    os.replace(tmp, chemin)


def couper(t, n):
    # marque explicite : avec « […] », deepseek-r1 imitait la coupure et écourtait sa propre réponse
    t = (t or "").strip()
    return t if len(t) <= n else t[:n].rstrip() + " (extrait raccourci par oOTA)"


def identite():
    try:
        with open(os.path.join(PROJET, "oota_identite.md"), encoding="utf-8-sig") as f:
            return f.read().strip()
    except Exception:
        return "Tu es oOTA, l'assistant IA 100 % local de l'utilisateur."


# =================================================================== Appel d'un modèle
class Abandon(Exception):
    pass


def appeler(modele, systeme, utilisateur, think=False, schema=None, num_predict=1000, num_ctx=8192,
            delai=600, temperature=0.5, suivi=None):
    """Appel en streaming, avec délai maximum réel. Renvoie {texte, reflexion, duree_s, tokens_s, ...}."""
    corps = {"model": modele, "stream": True, "keep_alive": "10m",
             "messages": [{"role": "system", "content": systeme}, {"role": "user", "content": utilisateur}],
             "options": {"num_ctx": num_ctx, "num_predict": num_predict, "temperature": temperature}}
    if "thinking" in R.capacites(modele):
        corps["think"] = bool(think)          # les modèles sans réflexion (phi4, llama2) refusent ce paramètre
    if schema:
        corps["format"] = schema
    debut = time.time()
    texte, reflexion, fin = [], [], {}
    for essai in (1, 2):
        try:
            req = urllib.request.Request(R.OLLAMA + "/api/chat", data=json.dumps(corps).encode("utf-8"),
                                         headers={"Content-Type": "application/json"})
            with urllib.request.urlopen(req, timeout=300) as rep:
                dernier = 0
                for ligne in rep:
                    if not ligne.strip():
                        continue
                    morceau = json.loads(ligne.decode("utf-8"))
                    if morceau.get("error"):
                        raise RuntimeError(morceau["error"])
                    msg = morceau.get("message") or {}
                    if msg.get("thinking"):
                        reflexion.append(msg["thinking"])
                    if msg.get("content"):
                        texte.append(msg["content"])
                    if morceau.get("done"):
                        fin = morceau
                        break
                    if time.time() - debut > delai:
                        raise Abandon("délai de %d s dépassé" % delai)
                    if suivi and time.time() - dernier > 2:
                        dernier = time.time()
                        suivi(len("".join(texte)) + len("".join(reflexion)))
            break
        except urllib.error.HTTPError as e:
            detail = e.read().decode("utf-8", "ignore")
            if essai == 1 and "think" in corps and "think" in detail.lower():
                corps.pop("think")            # repli identique à conseil.ps1
                continue
            raise RuntimeError("Ollama a refusé (%s) : %s" % (e.code, couper(detail, 200)))
    duree = time.time() - debut
    ev, evd = fin.get("eval_count", 0), fin.get("eval_duration", 0)
    return {"texte": "".join(texte).strip(), "reflexion": "".join(reflexion).strip(), "duree_s": round(duree, 1),
            "tokens_s": round(ev / (evd / 1e9), 1) if evd else 0, "tokens": ev,
            "chargement_s": round(fin.get("load_duration", 0) / 1e9, 1), "fin": fin.get("done_reason", "")}


def extraire_json(texte):
    """Lit le JSON d'une réponse (même entouré de texte ou de ```json)."""
    texte = re.sub(r"(?s)<think>.*?</think>", "", texte or "")
    try:
        return json.loads(texte)
    except ValueError:
        m = re.search(r"(?s)\{.*\}", texte)
        if m:
            try:
                return json.loads(m.group(0))
            except ValueError:
                pass
    return None


# =================================================================== La mission
class Notes(list):
    def append(self, x):
        if x not in self:
            super().append(x)


class Mission:
    def __init__(self, demande, profil="complet", sans_goose=False, roles_fichier=None):
        self.demande = demande.strip()
        self.profil = profil
        conf = lire_json(roles_fichier or F_ROLES, {})
        if not conf or profil not in conf:
            raise SystemExit("roles.json illisible ou profil « %s » absent" % profil)
        self.roles = conf[profil]
        self.reg = conf.get("reglages", {})
        self.sans_goose = sans_goose or not self.reg.get("goose_dans_missions", True)
        self.notes = Notes()                 # remarques honnêtes à faire figurer dans la réponse (sans doublons)
        self.indisponibles = set()           # modèles qui ont planté au chargement pendant cette mission
        self.resultats = {}                  # id de sous-tâche -> {role, modele, texte}
        self.tests = {}                      # id de sous-tâche -> résultat du bac à sable (code Python exécuté)
        self.essais_code, self.corrections_code = 0, 0
        self.docs_utiles = []                # passages des documents de l'utilisateur jugés utiles (étape 5)
        self.debut = time.time()
        self.journal = ["# Mission d'équipe du %s\n\n## Demande\n%s\n" % (time.strftime("%d/%m/%Y %H:%M"), self.demande)]
        self.mesures = []
        self.etat = {"mission_id": None, "demande": self.demande, "profil": profil, "debut": time.strftime("%Y-%m-%d %H:%M:%S"),
                     "etape": "démarrage", "agent": "", "modele": "", "termine": False, "erreur": "",
                     "etapes": [], "plan": None, "pid": os.getpid()}

    # ------------------------------------------------------------ suivi (interface + terminal)
    def suivre(self, etape=None, agent=None, modele=None, statut=None, **plus):
        if etape:
            self.etat["etape"] = etape
            if statut:
                self.etat["etapes"].append({"etape": etape, "statut": statut, "heure": time.strftime("%H:%M:%S")})
        if agent is not None:
            self.etat["agent"] = agent
        if modele is not None:
            self.etat["modele"] = modele
        self.etat.update(plus)
        self.etat["ecoule_s"] = round(time.time() - self.debut)
        try:
            libre, total = R.ram()
            self.etat["ram_libre_go"] = libre
        except Exception:
            pass
        try:
            ecrire_json(F_ETAT, self.etat)
        except Exception:
            pass

    def j(self, texte):
        self.journal.append(texte)

    # ------------------------------------------------------------ choix du modèle + ressources
    def modele_pour(self, role):
        info = self.roles.get(role) or self.roles["secours"]
        m = info["modele"]
        secours = self.roles["secours"]["modele"]
        if m in self.indisponibles:     # a planté au chargement pendant cette mission
            rempl = info.get("remplacant") or secours
            if rempl in self.indisponibles or not R.est_installe(rempl):
                rempl = secours
            self.notes.append("%s : le modèle %s ne se charge pas (plantage d'Ollama), remplacé par %s." % (NOMS.get(role, role), m, rempl))
            return rempl, dict(info, modele=rempl)
        if not R.est_installe(m):
            # d'abord le remplaçant prévu dans roles.json (ex. qwen3:14b pour phi4:14b), sinon le secours (qwen3:8b, moins bon)
            rempl = info.get("remplacant")
            if not rempl or rempl in self.indisponibles or not R.est_installe(rempl):
                rempl = secours
            if m != rempl:
                self.notes.append("%s : le modèle %s n'est pas installé, remplacé par %s." % (NOMS.get(role, role), m, rempl))
            m, info = rempl, dict(info, modele=rempl)
        gros = R.taille(m) / 1e9 >= self.reg.get("taille_gros_modele_go", 7)
        libre, _ = R.ram()
        if gros and libre < self.reg.get("ram_libre_min_go_gros_modele", 12):
            R.decharger_autres()          # d'abord libérer ce qu'Ollama occupe
            libre, _ = R.ram()
            if libre < self.reg.get("ram_libre_min_go_gros_modele", 12) and m != secours:
                self.notes.append("%s : seulement %.1f Go de RAM libre, %s remplacé par %s." % (NOMS.get(role, role), libre, m, secours))
                m = secours
        return m, info

    def agent(self, role, etape, consigne_sys, consigne, schema=None, think=None, num_predict=None, temperature=0.5):
        """Fait travailler UN agent : décharge les autres modèles, mesure, appelle, enregistre."""
        args_origine = (think, num_predict)
        modele, info = self.modele_pour(role)
        think = info.get("think", False) if think is None else think
        num_predict = num_predict or info.get("num_predict", 1000)
        if modele.startswith("deepseek-r1") and not think:
            num_predict += 600     # deepseek-r1 réfléchit même avec think:false : marge pour que la réponse ne soit pas vide
        self.suivre(etape=etape, agent=NOMS.get(role, role), modele=modele, statut="en cours")
        dire("  … %s : %s (%s)" % (etape, NOMS.get(role, role), modele))
        decharges = R.decharger_autres(garder=modele)       # jamais deux gros modèles en même temps
        avant = R.mesures()
        systeme = ("Tu es %s dans l'équipe d'IA d'oOTA, l'assistant 100 %% local de l'utilisateur. Ta mission : %s.\n"
                   "Réponds en français, de façon exacte et concrète. Si tu n'es pas sûr d'un fait, dis-le au lieu d'inventer. "
                   "Tu n'as AUCUN accès à l'ordinateur : ne prétends jamais avoir vérifié quelque chose sur le PC. "
                   "Ne te présente pas et ne parle pas de ton modèle.\n%s") % (NOMS.get(role, role), info.get("mission", ""), consigne_sys)
        t0 = time.time()
        try:
            r = appeler(modele, systeme, consigne, think=think, schema=schema, num_predict=num_predict,
                        num_ctx=self.reg.get("num_ctx", 8192), delai=self.reg.get("delai_max_agent_s", 600),
                        temperature=temperature, suivi=lambda n: self.suivre(caracteres=n))
            ok = True
        except Exception as e:
            if re.search(r"(?i)llama-server process has terminated|failed to load|unable to load", str(e)) and modele not in self.indisponibles:
                # le modèle ne se charge pas (ex. phi4:14b avec Ollama 0.40.15) : on le note et on relance avec le remplaçant
                self.indisponibles.add(modele)
                self.etat["etapes"][-1]["statut"] = "échec"
                dire("    %s ne se charge pas (%s) : remplaçant" % (modele, couper(str(e), 90)))
                M.ajouter_echange(self.mid, etape, role, modele, consigne, "(échec) au chargement : " + couper(str(e), 400), "", round(time.time() - t0, 1), 0, {})
                return self.agent(role, etape, consigne_sys, consigne, schema, args_origine[0], args_origine[1], temperature)
            r = {"texte": "", "reflexion": "", "duree_s": round(time.time() - t0, 1), "tokens_s": 0, "tokens": 0,
                 "chargement_s": 0, "fin": "erreur"}
            r["erreur"] = "%s : %s" % (type(e).__name__, e)
            ok = False
            self.notes.append("%s (%s) n'a pas pu répondre à l'étape « %s » : %s" % (NOMS.get(role, role), modele, etape, r["erreur"]))
            R.decharger(modele)            # libère la mémoire après un abandon
        pendant = R.charges()
        if ok and not any(m["nom"] in (modele, modele + ":latest") for m in pendant):
            time.sleep(1.5)                # juste après la réponse, /api/ps ne liste parfois pas encore le modèle
            pendant = R.charges()
        apres = R.mesures()
        texte = r["texte"]
        if ok and not texte and r["reflexion"]:   # réflexion trop longue : on garde la fin de la réflexion
            texte = "(réponse incomplète : l'agent a épuisé sa longueur maximale en réfléchissant ; fin de sa réflexion)\n" + couper(r["reflexion"][-1500:], 1600)
        place = next((m for m in pendant if m["nom"] in (modele, modele + ":latest")), None)
        mes = {"ram_libre_avant_go": avant["ram_libre_go"], "ram_libre_apres_go": apres["ram_libre_go"],
               "vram_avant_go": avant["vram_utilisee_go"], "vram_apres_go": apres["vram_utilisee_go"],
               "cpu_pct_apres": apres["cpu_pct"], "pct_gpu": place["pct_gpu"] if place else None,
               "taille_chargee_go": place["taille_go"] if place else None,
               "modeles_charges": [m["nom"] for m in pendant], "decharges_avant": decharges,
               "chargement_s": r.get("chargement_s"), "tokens": r.get("tokens"), "fin": r.get("fin")}
        gros_charges = [m["nom"] for m in pendant if m["taille_go"] >= self.reg.get("taille_gros_modele_go", 7)]
        mes["gros_modeles_simultanes"] = len(gros_charges)
        self.mesures.append(dict(mes, etape=etape, role=role, modele=modele, duree_s=r["duree_s"], tokens_s=r["tokens_s"], ok=ok))
        M.ajouter_echange(self.mid, etape, role, modele, consigne, texte if ok else "(échec) " + r.get("erreur", ""),
                          r["reflexion"], r["duree_s"], r["tokens_s"], mes)
        self.j("\n## %s — %s (%s, %s s, %s tokens/s, %s %% GPU)\n%s\n" % (
            etape, NOMS.get(role, role), modele, r["duree_s"], r["tokens_s"], mes["pct_gpu"],
            texte if ok else "**Échec** : " + r.get("erreur", "")))
        if r["reflexion"]:
            self.j("<details><summary>Réflexion de l'agent (%d caractères)</summary>\n\n%s\n\n</details>\n" % (len(r["reflexion"]), r["reflexion"]))
        self.etat["etapes"][-1]["statut"] = "ok" if ok else "échec"
        self.etat["etapes"][-1]["duree_s"] = r["duree_s"]
        self.suivre()
        dire("    %s en %s s (%s tokens/s, %s %% GPU)" % ("fait" if ok else "ÉCHEC", r["duree_s"], r["tokens_s"], mes["pct_gpu"]))
        return texte if ok else None

    # ------------------------------------------------------------ étapes
    def plan(self, souvenirs_txt, docs_txt=""):
        roles_ok = ", ".join("%s (%s)" % (r, self.roles[r]["mission"]) for r in ("raisonnement", "technique"))
        goose = "" if self.sans_goose else (' Rôle "goose" : uniquement si une information doit être LUE sur le PC '
                                            "(contenu d'un fichier, état du système) ; Goose agit en lecture seule, sa consigne doit dire exactement quoi lire.")
        schema = {"type": "object", "required": ["comprehension", "sous_taches"], "properties": {
            "comprehension": {"type": "string"},
            "sous_taches": {"type": "array", "items": {"type": "object", "required": ["id", "role", "consigne", "depend_de"], "properties": {
                "id": {"type": "string"}, "role": {"type": "string", "enum": ROLES_PLAN if not self.sans_goose else ROLES_PLAN[:2]},
                "consigne": {"type": "string"}, "depend_de": {"type": "array", "items": {"type": "string"}}}}}}}
        # Plan du 11/11/2026 (étape 2 bis) : seules les IA UTILES travaillent. Plus d'obligation de donner une tâche à chaque rôle.
        sys_ = ("Tu prépares le PLAN de travail. Découpe la demande en 1 à 3 sous-tâches (chaque agent met plusieurs minutes : "
                "le moins possible), chacune confiée à un rôle : %s.%s "
                "N'utilise QUE les rôles vraiment utiles pour cette demande : si un seul expert suffit, fais UNE seule sous-tâche. "
                "Ne donne jamais une sous-tâche à un rôle juste pour l'occuper, et ne confie pas deux fois le même travail. "
                "Chaque consigne est précise et autonome. Si un passage des documents de l'utilisateur concerne la demande, "
                "recopie l'information utile dans la consigne de l'agent concerné (les agents ne voient pas les documents). "
                "depend_de = ids des sous-tâches dont le résultat est nécessaire. N'ajoute PAS de sous-tâche de critique ni de synthèse : "
                "oOTA les fait lui-même. Réponds uniquement en JSON.") % (roles_ok, goose)
        txt = self.agent("cerveau", "Plan", sys_, "Demande de l'utilisateur : %s\n%s%s" % (self.demande, souvenirs_txt, docs_txt),
                         schema=schema, think=self.reg.get("reflexion_pour_le_plan", False), num_predict=900, temperature=0.2)
        p = extraire_json(txt) if txt else None
        taches = []
        if p and isinstance(p.get("sous_taches"), list):
            for i, t in enumerate(p["sous_taches"][:3]):
                if isinstance(t, dict) and t.get("consigne"):
                    role = t.get("role") if t.get("role") in ROLES_PLAN else "raisonnement"
                    if role == "goose" and self.sans_goose:
                        role = "raisonnement"
                    taches.append({"id": str(t.get("id") or "t%d" % (i + 1)), "role": role, "consigne": t["consigne"].strip(),
                                   "depend_de": [str(d) for d in (t.get("depend_de") or [])]})
        if not taches:
            self.notes.append("Le plan du cerveau était inutilisable : oOTA a pris le plan par défaut (raisonnement, technique).")
            p = {"comprehension": self.demande}
            taches = [{"id": "t1", "role": "raisonnement", "consigne": "Analyse la demande et propose les causes ou pistes possibles, classées par probabilité.", "depend_de": []},
                      {"id": "t2", "role": "technique", "consigne": "Donne l'analyse technique et les solutions concrètes, en tenant compte des pistes de t1.", "depend_de": ["t1"]}]
        p["sous_taches"] = self.ordonner(taches)
        return p

    @staticmethod
    def ordonner(taches):
        """Ordre d'exécution qui respecte depend_de (les dépendances inconnues ou circulaires sont ignorées)."""
        ids = {t["id"] for t in taches}
        faites, ordre = set(), []
        reste = list(taches)
        while reste:
            pret = [t for t in reste if all(d in faites or d not in ids for d in t["depend_de"])]
            if not pret:
                pret = [reste[0]]
            for t in pret:
                ordre.append(t)
                faites.add(t["id"])
                reste.remove(t)
        return ordre

    def documents(self, texte):
        """Passages de la base de connaissances existante (amelioration\\connaissances.py)."""
        try:
            import connaissances
            r = connaissances.chercher(texte, n=4)
            return couper(r, 2500)
        except Exception as e:
            return "(base de connaissances indisponible : %s)" % type(e).__name__

    def passages_utiles(self, brut):
        """Découpe le résultat de connaissances.chercher et garde seulement les passages en rapport avec la demande
        (jugés par le modèle rapide de Goose, qwen3.5:4b : il tient sur la carte graphique, ~5 s)."""
        if not brut or brut.startswith("(base de connaissances indisponible") or "base de connaissances est vide" in brut:
            return []
        passages = []
        for m in re.finditer(r"\[(\d+)\]\s+(.+?)\s+\(pertinence ([\d.]+)\)\s*\n(.*?)(?=\n\[\d+\]\s|\Z)", brut, re.S):
            passages.append({"n": int(m.group(1)), "fichier": os.path.basename(m.group(2).strip()), "chemin": m.group(2).strip(),
                             "extrait": couper(re.sub(r"\s+", " ", m.group(4)).strip(), 700)})
        if not passages:
            return []
        rapide = self.reg.get("modele_goose", "qwen3.5:4b")
        liste = "\n".join("[%d] (%s) %s" % (p["n"], p["fichier"], p["extrait"]) for p in passages)
        schema = {"type": "object", "required": ["utiles"], "properties": {"utiles": {"type": "array", "items": {"type": "integer"}}}}
        try:
            r = appeler(rapide, "Tu tries des extraits de documents. Réponds uniquement en JSON.",
                        "Question de l'utilisateur : %s\n\nExtraits :\n%s\n\nDonne les numéros des extraits qui parlent VRAIMENT du sujet de la question "
                        "(par exemple un cas vécu par l'utilisateur sur le même problème). Un extrait hors sujet (billet de train, roman…) n'est pas utile. "
                        "Liste vide si aucun." % (self.demande, liste), schema=schema, num_predict=60, num_ctx=8192, delai=120, temperature=0)
            garder = set((extraire_json(r["texte"]) or {}).get("utiles") or [])
        except Exception as e:
            self.j("\n(tri des passages impossible : %s)\n" % e)
            return []
        vus, utiles = set(), []
        for p in passages:
            if p["n"] in garder and (p["chemin"], p["extrait"][:80]) not in vus:
                vus.add((p["chemin"], p["extrait"][:80]))
                utiles.append(p)
        return utiles[:3]

    def goose(self, consigne):
        """Confie une lecture sur le PC à Goose (seul habilité à agir), en lecture seule."""
        if not os.path.exists(GOOSE):
            return None, "goose.exe introuvable"
        R.decharger_autres(garder=self.reg.get("modele_goose", "qwen3.5:4b"))
        c = ("LECTURE SEULE : ne modifie, ne supprime, ne déplace et n'installe rien. Tâche confiée par oOTA pendant une mission d'équipe : %s "
             "Termine par un compte rendu court des informations trouvées." % consigne)
        nom = "equipe_%s_%s" % (self.mid, time.strftime("%H%M%S"))
        self.suivre(etape="Goose lit le PC", agent=NOMS["goose"], modele=self.reg.get("modele_goose", ""), statut="en cours")
        dire("  … Goose (lecture seule) : %s" % couper(consigne, 90))
        debut = time.time()
        try:
            p = subprocess.run([GOOSE, "run", "--name", nom, "--model", self.reg.get("modele_goose", "qwen3.5:4b"), "-t", c],
                               capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
                               cwd=os.environ.get("USERPROFILE"), creationflags=R.SANS_FENETRE)
            sortie = re.sub(r"\x1b\[[0-9;]*m", "", (p.stdout or "") + (p.stderr or ""))
            ok = p.returncode == 0 and "Ran into this error" not in sortie
        except subprocess.TimeoutExpired:
            sortie, ok = "(Goose a dépassé 300 s)", False
        duree = round(time.time() - debut, 1)
        self.etat["etapes"][-1]["statut"] = "ok" if ok else "échec"
        M.ajouter_echange(self.mid, "Goose", "goose", self.reg.get("modele_goose", ""), c, couper(sortie[-3000:], 3100), "", duree, 0, {})
        self.j("\n## Goose (lecture seule, %s s)\nConsigne : %s\n\n```\n%s\n```\n" % (duree, consigne, couper(sortie[-3000:], 3100)))
        return (couper(sortie[-2500:], 2600) if ok else None), ("" if ok else couper(sortie[-300:], 300))

    def tester_code(self, k):
        """Étape 4 du plan : exécute pour de vrai le code Python de l'agent Technique (bac à sable, 30 s max),
        renvoie les erreurs à l'agent qui corrige (CORRECTIONS_CODE_MAX fois au plus pour toute la mission)."""
        r = self.resultats[k]
        code, autres = B.extraire(r["texte"])
        if autres and not code:
            self.tests[k] = {"statut": "non_execute", "langues": autres}
            self.notes.append("Code %s relu mais pas exécuté (trop risqué : il peut modifier le PC)." % ", ".join(autres))
            return
        if not code:
            return
        if autres:
            self.notes.append("Code %s relu mais pas exécuté (trop risqué) ; seul le code Python a été testé." % ", ".join(autres))
        # plan, étape 4 : seulement le code Python AVEC des tests, et jamais un code qui peut toucher au PC
        if not B.a_des_tests(code):
            self.tests[k] = {"statut": "non_execute", "langues": ["Python (pas de tests)"]}
            self.j("\n## Bac à sable (%s)\nNon exécuté : le code Python n'a pas de tests.\n" % k)
            dire("  Bac à sable : code non exécuté (pas de tests)")
            return
        danger = B.risque(code)
        if danger:
            self.tests[k] = {"statut": "non_execute", "langues": ["Python (%s)" % danger]}
            self.notes.append("Code Python de la sous-tâche %s non exécuté : %s (seulement relu)." % (k, danger))
            self.j("\n## Bac à sable (%s)\nNon exécuté : %s.\n" % (k, danger))
            dire("  Bac à sable : code non exécuté (%s)" % danger)
            return
        res = None
        self._derniers_rates, self._deja_vus = set(), set()
        if not hasattr(self, "_historique"):
            self._historique = []
        while True:
            self.essais_code += 1
            self.suivre(etape="Bac à sable (essai %d)" % self.essais_code, agent="oOTA (exécution du code)", modele="python -I", statut="en cours")
            dire("  … Bac à sable : exécution du code Python (essai %d, 30 s max)" % self.essais_code)
            t0 = time.time()
            res = B.executer(code, self.mid, self.essais_code)
            # le code peut être réparti sur plusieurs sous-tâches (fonction dans l'une, tests dans l'autre) :
            # sur un NameError, oOTA réessaie avec le code des sous-tâches techniques précédentes placé devant
            if res["statut"] != "ok" and any("NameError" in d for d in res["details"]):
                prec = []
                for k2, r2 in self.resultats.items():
                    if k2 == k:
                        break
                    if r2["role"] == "technique":
                        c2 = B.extraire(r2["texte"])[0]
                        if c2:
                            prec.append(c2)
                if prec:
                    combine = "\n\n".join(prec + [code])
                    res2 = B.executer(combine, self.mid, self.essais_code * 100)   # dossier essai_<n>00 : version assemblée
                    if not any("NameError" in d for d in res2["details"]):
                        dire("    (code assemblé avec les sous-tâches précédentes)")
                        res, code = res2, combine
            duree = round(time.time() - t0, 1)
            self.etat["etapes"][-1]["statut"] = "ok" if res["statut"] == "ok" else "échec"
            txt = B.resume(res) + (" (le code n'a pas de tests : seulement lancé)" if res.get("sans_tests") else "")
            dire("    " + txt)
            M.ajouter_echange(self.mid, "Bac à sable (essai %d)" % self.essais_code, "bac_a_sable", "python -I", couper(code, 4000),
                              txt + ("\n\nSortie :\n" + res["sortie"] if res.get("sortie") else ""), "", duree, 0, {"dossier": res["dossier"]})
            self.j("\n## Bac à sable — essai %d (%s s)\n%s\n\nDossier : `%s`\n%s\n" % (
                self.essais_code, duree, txt, res["dossier"], ("```\n%s\n```" % res["sortie"]) if res.get("sortie") else ""))
            if res["statut"] == "ok" or self.corrections_code >= CORRECTIONS_CODE_MAX:
                break
            # les MÊMES tests échouent encore après une correction : la fonction est peut-être juste et les valeurs attendues fausses
            noms = {re.sub(r"\(ligne \d+ : ", "(", d.split(" -> ")[0]) for d in res["details"]}
            meme = bool(noms) and (noms == self._derniers_rates or bool(noms & self._deja_vus))
            self._derniers_rates = noms
            self._deja_vus |= noms
            self._historique.extend(d for d in res["details"] if d not in self._historique)
            historique = ("\n\nHistorique des échecs déjà constatés par l'exécution réelle (ne réintroduis JAMAIS ces erreurs) :\n" +
                          "\n".join("- " + couper(d, 220) for d in self._historique[-6:])) if len(self._historique) > len(res["details"]) else ""
            # Essai du 11/11 : confier la correction à deepseek-r1 quand un échec revient -> délai de 600 s dépassé
            # (réflexion trop longue à ~3 tokens/s). L'agent Technique corrige donc toujours, aidé par l'historique.
            correcteur = "technique"
            insiste = ("\n\nATTENTION : ce sont EXACTEMENT les mêmes tests qui échouent qu'au dernier essai. Ta fonction est donc "
                       "PROBABLEMENT JUSTE et ce sont les VALEURS ATTENDUES de ces tests qui sont fausses. Pour chaque test raté, "
                       "refais le calcul à la main, étape par étape, et écris-le ; puis corrige la valeur attendue du test "
                       "(ou remplace l'exemple par un exemple dont tu as vérifié le calcul).") if meme else ""
            self.corrections_code += 1
            if correcteur != "technique":
                dire("    (le même échec revient : c'est l'Agent Raisonnement qui vérifie les tests à la main)")
            corr = self.agent(correcteur, "Correction après tests (%d/%d)" % (self.corrections_code, CORRECTIONS_CODE_MAX), "",
                              "Demande : %s\n\nTon code :\n```python\n%s\n```\n\nRésultat de l'exécution RÉELLE de ton code par oOTA (bac à sable) :\n%s\n%s\n\n"
                              "Trouve la cause. Le code peut être faux, mais un TEST peut aussi être faux (par exemple un numéro d'exemple "
                              "qui n'est pas vraiment valide : refais le calcul à la main, chiffre par chiffre). Corrige ce qui est faux. "
                              "Commence par une ligne « Corrections : » qui dit ce que tu as changé et pourquoi, puis redonne le code COMPLET "
                              "avec ses tests dans un seul bloc ```python.%s"
                              % (self.demande, couper(code, 3500), "\n".join("- " + d for d in res["details"]) or "(pas de détail)",
                                 ("Sortie du programme :\n" + couper(res["sortie"], 800)) if res.get("sortie") else "", insiste + historique),
                              think=False, num_predict=2200 if correcteur == "raisonnement" else 1800)   # 900 coupait le code (11/11)
            nouveau = B.extraire(corr)[0] if corr else ""
            if nouveau and B.risque(nouveau):
                self.notes.append("La version corrigée du code n'a pas été exécutée : %s." % B.risque(nouveau))
                r = dict(r, texte=corr, corrige_tests=True)
                self.resultats[k] = r
                res = {"statut": "non_execute", "langues": ["Python (%s)" % B.risque(nouveau)]}
                break
            if not nouveau:
                self.notes.append("L'agent Technique n'a pas redonné de code corrigé après l'échec des tests.")
                break
            r = dict(r, texte=corr, corrige_tests=True)
            self.resultats[k] = r
            code = nouveau
        self.tests[k] = res

    def resume_tests(self):
        lignes = []
        for k, t in self.tests.items():
            if t.get("statut") == "non_execute":
                lignes.append("%s : code %s non exécuté (seulement relu)" % (k, ", ".join(t["langues"])))
            else:
                lignes.append("%s : %s%s" % (k, B.resume(t), " (sans tests : seulement lancé)" if t.get("sans_tests") else ""))
        return "\n".join(lignes)

    def comparer(self):
        bloc = "\n\n".join("### %s (%s)\n%s" % (NOMS[r["role"]], k, couper(r["texte"], 1800)) for k, r in self.resultats.items()
                           if r["role"] != "goose")
        schema = {"type": "object", "required": ["accords", "desaccords"], "properties": {
            "accords": {"type": "array", "items": {"type": "string"}},
            "desaccords": {"type": "array", "items": {"type": "object", "required": ["point", "positions"], "properties": {
                "point": {"type": "string"},
                "positions": {"type": "array", "items": {"type": "object", "required": ["agent", "position"], "properties": {
                    "agent": {"type": "string", "enum": sorted({r["role"] for r in self.resultats.values() if r["role"] != "goose"})},
                    "position": {"type": "string"}}}}}}}}}
        sys_ = ("Tu compares le travail des agents. Liste les points d'ACCORD (courts) et les vrais points de DÉSACCORD : "
                "deux agents affirment des choses différentes ou incompatibles sur le même point (cause, chiffre, méthode, recommandation). "
                "Pour chaque désaccord, donne la position de chaque agent concerné (au moins 2). N'invente pas de désaccord. "
                "Au maximum %d désaccords, les plus importants. Réponds uniquement en JSON.") % self.reg.get("desaccords_max", 3)
        txt = self.agent("cerveau", "Comparaison", sys_, "Demande : %s\n\nTravail des agents :\n%s" % (self.demande, bloc),
                         schema=schema, num_predict=800, temperature=0.2)
        c = extraire_json(txt) if txt else None
        if not c:
            return {"accords": [], "desaccords": []}
        des = []
        for d in (c.get("desaccords") or [])[: self.reg.get("desaccords_max", 3)]:
            pos = [p for p in (d.get("positions") or []) if isinstance(p, dict) and p.get("agent") in {r["role"] for r in self.resultats.values()}]
            if d.get("point") and len({p["agent"] for p in pos}) >= 2:
                des.append({"point": d["point"], "positions": pos})
        return {"accords": [a for a in (c.get("accords") or []) if isinstance(a, str)], "desaccords": des}

    def verifier(self, desaccord):
        """Chaque agent concerné reçoit l'argument opposé : il maintient (en justifiant) ou corrige."""
        did = M.ajouter_desaccord(self.mid, desaccord["point"], desaccord["positions"])
        justifs, resolu = [], False
        schema = {"type": "object", "required": ["decision", "justification"], "properties": {
            "decision": {"type": "string", "enum": ["maintiens", "corrige"]}, "justification": {"type": "string"},
            "nouvelle_position": {"type": "string"}}}
        positions = {p["agent"]: p["position"] for p in desaccord["positions"]}
        for tour in range(1, self.reg.get("tours_desaccord_max", 2) + 1):
            maintiens = 0
            for role, pos in positions.items():
                autres = "\n".join("- %s : %s" % (NOMS.get(r, r), p) for r, p in positions.items() if r != role)
                if tour > 1:
                    autres += "\nJustifications du tour précédent :\n" + "\n".join("- %s : %s" % (NOMS.get(x["agent"], x["agent"]), x["justification"]) for x in justifs if x["tour"] == tour - 1 and x["agent"] != role)
                txt = self.agent(role, "Vérification (tour %d)" % tour,
                                 "On te demande de vérifier ta position face à un argument opposé. Sois honnête : si l'autre a raison, corrige ; "
                                 "sinon maintiens en donnant une raison précise. Réponds uniquement en JSON.",
                                 "Demande : %s\n\nPoint contesté : %s\n\nTa position : %s\n\nPosition(s) opposée(s) :\n%s\n\n"
                                 "decision = « maintiens » ou « corrige » ; justification en 2 à 4 phrases ; nouvelle_position si tu corriges."
                                 % (self.demande, desaccord["point"], pos, autres),
                                 schema=schema, think=False, num_predict=320, temperature=0.3)
                v = extraire_json(txt) if txt else None
                if not v:
                    justifs.append({"tour": tour, "agent": role, "decision": "sans réponse", "justification": "(réponse illisible ou absente)"})
                    continue
                dec = v.get("decision") if v.get("decision") in ("maintiens", "corrige") else "maintiens"
                justifs.append({"tour": tour, "agent": role, "decision": dec, "justification": v.get("justification", ""),
                                "nouvelle_position": v.get("nouvelle_position", "")})
                if dec == "corrige":
                    resolu = True
                    if v.get("nouvelle_position"):
                        positions[role] = v["nouvelle_position"]
                else:
                    maintiens += 1
            M.maj_desaccord(did, justifs, resolu)
            if resolu:
                break
        desaccord.update({"id": did, "justifications": justifs, "resolu": resolu})
        self.j("\n### Désaccord : %s\n%s\n\n**%s**\n" % (desaccord["point"], "\n".join(
            "- tour %s, %s : %s — %s" % (x["tour"], NOMS.get(x["agent"], x["agent"]), x["decision"], x["justification"]) for x in justifs),
            "Résolu (un agent a corrigé)" if resolu else "Non résolu (chacun maintient)"))
        return desaccord

    # ------------------------------------------------------------ déroulé complet
    def lancer(self):
        self.mid = M.nouvelle_mission(self.demande, self.profil)
        self.etat["mission_id"] = self.mid
        self.suivre(etape="Souvenirs", statut="ok")
        dire("=== Mission d'équipe n°%d (%s) : un agent à la fois, compter 5 à 20 min ===" % (self.mid, self.profil))

        # 1. mémoire : ce que l'équipe sait déjà
        souv = M.chercher(self.demande, n=4)
        souvenirs_txt = ""
        if souv:
            souvenirs_txt = "\nCe que la mémoire de l'équipe contient de proche (à utiliser SEULEMENT si c'est en rapport avec la demande) :\n" + "\n".join("- (%s du %s) %s" % (s["genre"], s["date"][:10], couper(s["texte"], 400)) for s in souv)
            self.j("\n## Souvenirs retrouvés\n" + souvenirs_txt)
            dire("  %d souvenir(s) retrouvé(s) dans la mémoire" % len(souv))

        # 1 bis. documents de l'utilisateur : lus une fois, TRIÉS par le petit modèle rapide (GPU, quelques secondes),
        #       puis donnés au cerveau (plan + synthèse) au lieu d'un agent Documents 14B
        self.docs_utiles = self.passages_utiles(self.documents(self.demande))
        docs_txt = ""
        if self.docs_utiles:
            docs_txt = ("\n\nPassages UTILES trouvés dans les documents de l'utilisateur (déjà triés : ils concernent la demande ; "
                        "cite le nom du fichier) :\n" + "\n".join("- %s : %s" % (p["fichier"], p["extrait"]) for p in self.docs_utiles))
            self.j("\n## Passages utiles des documents (donnés au cerveau)\n" + docs_txt)
            dire("  %d passage(s) utile(s) dans tes documents" % len(self.docs_utiles))

        # 2. plan
        plan = self.plan(souvenirs_txt, docs_txt)
        self.etat["plan"] = plan["sous_taches"]
        M.maj_mission(self.mid, plan=json.dumps(plan, ensure_ascii=False))
        self.j("\n## Plan\n%s\n\n%s\n" % (plan.get("comprehension", ""), "\n".join(
            "- %s [%s] %s%s" % (t["id"], t["role"], t["consigne"], (" (après %s)" % ", ".join(t["depend_de"])) if t["depend_de"] else "") for t in plan["sous_taches"])))
        dire("  Plan : " + " → ".join("%s(%s)" % (t["id"], t["role"]) for t in plan["sous_taches"]))

        # 3. agents, un par un ; chacun lit le travail des précédents
        for t in plan["sous_taches"]:
            if t["role"] == "goose":
                res, err = self.goose(t["consigne"])
                if res:
                    self.resultats[t["id"]] = {"role": "goose", "modele": "goose", "texte": "Résultat lu sur le PC par Goose :\n" + res}
                else:
                    self.notes.append("Goose n'a pas pu lire l'information demandée (%s) : %s" % (t["consigne"], err))
                continue
            avant = "\n\n".join("### %s (%s) :\n%s" % (NOMS[r["role"]], k, couper(r["texte"], 1500 if k in t["depend_de"] else 900))
                                for k, r in self.resultats.items())
            consigne = "Demande de l'utilisateur : %s\n\nTa sous-tâche (%s) : %s%s%s\n\n%s" % (
                self.demande, t["id"], t["consigne"], souvenirs_txt,
                ("\n\nTravail déjà fait par tes collègues (lis-le, tu peux le contester) :\n" + avant) if avant else "",
                "Réponds à ta sous-tâche en 250 mots maximum (le code ne compte pas), avec des phrases complètes ; ne coupe jamais ta réponse.")
            txt = self.agent(t["role"], "Sous-tâche %s" % t["id"], "", consigne)
            if txt:
                self.resultats[t["id"]] = {"role": t["role"], "modele": self.etat["modele"], "texte": txt}

        if not self.resultats:
            return self.terminer("Aucun agent n'a pu répondre. Vérifie qu'Ollama fonctionne (« ollama ps »).", 0, [], {"accords": [], "desaccords": []}, "")

        # 3 bis. le code Python de l'agent Technique est exécuté pour de vrai (bac à sable), corrigé s'il échoue
        for k, r in list(self.resultats.items()):
            if r["role"] == "technique":
                self.tester_code(k)

        # 4. comparaison + 5. vérification des désaccords
        comp = {"accords": [], "desaccords": []}
        if len({r["role"] for r in self.resultats.values() if r["role"] != "goose"}) >= 2:
            comp = self.comparer()
            self.j("\n## Comparaison\n**Accords :**\n%s\n\n**Désaccords détectés : %d**\n" % (
                "\n".join("- " + a for a in comp["accords"]) or "(aucun listé)", len(comp["desaccords"])))
            for d in comp["desaccords"]:
                self.verifier(d)
            dire("  %d désaccord(s) détecté(s), %d résolu(s)" % (len(comp["desaccords"]), sum(1 for d in comp["desaccords"] if d.get("resolu"))))

        # 6. critique croisée : seulement s'il y a au moins 2 avis à comparer, ou du code à relire
        #    (plan du 11/11/2026 : pas d'agent de plus quand un seul avis sans code suffit)
        tout = "\n\n".join("### %s (%s) :\n%s" % (NOMS[r["role"]], k, couper(r["texte"], 1400)) for k, r in self.resultats.items())
        if comp["desaccords"]:
            tout += "\n\n### Désaccords et justifications :\n" + "\n".join(
                "- %s : %s" % (d["point"], "; ".join("%s %s (%s)" % (NOMS.get(x["agent"], x["agent"]), x["decision"], couper(x["justification"], 200)) for x in d.get("justifications", [])))
                for d in comp["desaccords"])
        if self.tests:
            tout += "\n\n### Résultat des tests (code exécuté pour de vrai par oOTA) :\n" + self.resume_tests()
        nb_avis = sum(1 for r in self.resultats.values() if r["role"] != "goose")
        du_code = any(r["role"] == "technique" and re.search(r"```|\bdef |\bfunction |\bclass |\bimport ", r["texte"]) for r in self.resultats.values())
        critique = None
        if nb_avis >= 2 or du_code:
            critique = self.agent("critique", "Critique croisée",
                                  "Tu relis le travail de tes collègues avec un œil critique. Écris en FRANÇAIS.",
                                  "Demande : %s\n\nTravail de l'équipe :\n%s\n\nDonne 3 à 5 remarques numérotées : erreurs, oublis, affirmations "
                                  "non prouvées, code faux ou risqué. Pour chaque remarque, nomme l'agent concerné. Sois bref et précis." % (self.demande, tout))
        else:
            self.j("\n## Critique croisée\nNon lancée : un seul avis, sans code à relire.\n")
            dire("  Critique non lancée (un seul avis, sans code)")

        # 7. correction par l'agent technique quand il a écrit du CODE, en tenant compte de la critique
        #    (sans code, la synthèse reprend directement la critique : ~5 min gagnées avec les 14B)
        if critique:
            for k, r in list(self.resultats.items()):
                if r["role"] == "technique" and re.search(r"```|\bdef |\bfunction |\bclass |\bimport ", r["texte"]):
                    tests_txt = ("\n\nRésultat des tests de ton code (exécution réelle) : %s" % B.resume(self.tests[k])) if self.tests.get(k, {}).get("total") else ""
                    corr = self.agent("technique", "Correction après critique (%s)" % k, "",
                                      "Demande : %s\n\nTon travail précédent :\n%s%s\n\nCritique reçue :\n%s\n\n"
                                      "Donne ta version corrigée et finale (garde ce qui était juste, et garde les tests dans le même bloc ```python). "
                                      "Commence par une ligne « Corrections : » qui dit ce que tu as changé suite à la critique (ou « aucune, parce que… »)."
                                      % (self.demande, couper(r["texte"], 2500), tests_txt, couper(critique, 1500)))
                    if corr:
                        avant_r, avant_t = r, self.tests.get(k)
                        self.resultats[k] = dict(r, texte=corr, corrige=True)
                        if avant_t and avant_t.get("total"):
                            self.tester_code(k)          # la version corrigée est retestée
                            apres_t = self.tests.get(k) or {}
                            if avant_t.get("statut") == "ok" and apres_t.get("statut") != "ok":
                                self.resultats[k], self.tests[k] = avant_r, avant_t   # la correction casse les tests : on garde la version qui marchait
                                self.notes.append("La correction après critique cassait les tests : oOTA a gardé la version précédente, qui les réussit.")

        # 8. synthèse finale
        tout = "\n\n".join("### %s (%s)%s :\n%s" % (NOMS[r["role"]], k, " — version corrigée après critique" if r.get("corrige") else "", couper(r["texte"], 1600))
                           for k, r in self.resultats.items())
        des_txt = "\n".join("- %s → %s. %s" % (d["point"], "résolu" if d.get("resolu") else "NON résolu",
                            "; ".join("%s : %s (%s)" % (NOMS.get(x["agent"], x["agent"]), x["decision"], couper(x["justification"], 250)) for x in d.get("justifications", [])))
                            for d in comp["desaccords"]) or "(aucun désaccord détecté)"
        regle_tests = ""
        if self.tests:
            rt = self.resume_tests()
            tout += "\n\n### Tests du code (exécutés pour de vrai par oOTA dans le bac à sable) :\n" + rt
            self.notes.append("Tests du code par oOTA : " + rt.replace("\n", " ; ") + ".")
            regle_tests = "Dans la Conclusion, recopie le résultat des tests du code tel quel (« code testé : X test(s) sur Y réussi(s) » ou « non exécuté »). "
        elif re.search(r"```", " ".join(r["texte"] for r in self.resultats.values())):
            self.notes.append("Code non testé (pas de code Python exécutable dans la réponse).")
            regle_tests = "Dans la Conclusion, précise que le code est NON TESTÉ. "
        if self.docs_utiles:
            regle_tests += ("Ajoute une section « ## Ce que disent tes documents » juste après la Conclusion : relie la demande au cas "
                            "décrit dans les passages des documents fournis, en citant le nom du fichier. ")
        appeles = sorted({NOMS[r["role"]] for r in self.resultats.values()} | ({NOMS["critique"]} if critique else set()))
        sys_ = (identite() + "\n\nTu es oOTA et tu écris la RÉPONSE FINALE à l'utilisateur (tutoiement, français simple, sans jargon), "
                "à partir du travail de ton équipe. Structure obligatoire avec ces titres :\n"
                "## Conclusion\n## Ce que chaque agent a apporté (une ligne par agent appelé, en le nommant)\n"
                "## Désaccords restants (ou « aucun »)\n## Niveau de confiance (élevé, moyen ou faible, et pourquoi)\n"
                "Règles : n'invente aucun fait (date, chiffre, caractéristique de matériel) que les agents n'ont pas donné ; "
                "ne dis jamais qu'un agent a vérifié quelque chose sur le PC sauf si un résultat de Goose est fourni ; "
                "si la réponse dépend de l'état réel du PC et que rien n'a été lu sur le PC, la confiance ne peut pas être « élevé » ; "
                "s'il reste un désaccord NON résolu, dis-le clairement ; %s"
                "ne cite que les agents de cette liste : %s." % (regle_tests, ", ".join(appeles)))
        synthese = self.agent("cerveau", "Synthèse", sys_,
                              "Demande : %s\n\nTravail de l'équipe :\n%s\n\nCritique (par l'Agent Critique) :\n%s\n\nDésaccords :\n%s\n\nRemarques d'oOTA :\n%s%s\n\n"
                              "RAPPEL : tutoie l'utilisateur. Si un passage des documents de l'utilisateur concerne la demande, cite-le avec le nom du fichier. "
                              "Dans « Ce que chaque agent a apporté », écris une ligne pour CHACUN de ces agents, "
                              "sans en oublier : %s." % (
                                  self.demande, tout, couper(critique or "(pas de critique : un seul avis, sans code)", 1500), des_txt,
                                  "\n".join("- " + n for n in self.notes) or "(aucune)", docs_txt, ", ".join(appeles)),
                              num_predict=self.roles["cerveau"].get("num_predict", 1400))
        if not synthese:   # filet : sans synthèse, on rend quand même le travail brut
            synthese = "La synthèse a échoué. Voici le travail brut de l'équipe :\n\n" + tout
        else:
            if self.docs_utiles and not any(p["fichier"].lower() in synthese.lower() for p in self.docs_utiles) and "ce que disent tes documents" not in synthese.lower():
                # le cerveau a oublié les documents : oOTA les ajoute lui-même (signé, d'après la base de connaissances)
                synthese = synthese.rstrip() + "\n\n## Ce que disent tes documents (ajouté par oOTA)\n" + "\n".join(
                    "- **%s** : %s" % (p["fichier"], p["extrait"]) for p in self.docs_utiles)
            oublies = [a for a in appeles if a.lower().replace("agent ", "") not in synthese.lower()]
            if oublies:   # ajouté par le programme, signé, d'après le journal (pas inventé)
                self.notes.append("la synthèse ne cite pas %s, qui a pourtant travaillé (voir l'onglet Analyses ou le journal)." % ", ".join(oublies))
        return self.terminer(synthese, len(self.resultats), appeles, comp, critique or "")

    def terminer(self, synthese, n, appeles, comp, critique):
        if self.notes:
            synthese = synthese.rstrip() + "\n\n> Remarques d'oOTA (ajoutées par le programme) : " + " ".join(self.notes)
        duree = round(time.time() - self.debut)
        self.j("\n## Remarques d'oOTA\n%s\n" % ("\n".join("- " + x for x in self.notes) or "(aucune)"))
        self.j("\n## Mesures (un appel par ligne)\n| Étape | Modèle | Durée | tokens/s | % GPU | RAM libre avant → après | Modèles chargés | Gros modèles simultanés |\n|---|---|---|---|---|---|---|---|\n" + "\n".join(
            "| %s | %s | %s s | %s | %s | %s → %s Go | %s | %s |" % (m["etape"], m["modele"], m["duree_s"], m["tokens_s"], m["pct_gpu"],
                                                               m["ram_libre_avant_go"], m["ram_libre_apres_go"], ", ".join(m["modeles_charges"]), m["gros_modeles_simultanes"])
            for m in self.mesures))
        self.j("\n## Réponse finale (%d s au total)\n%s\n" % (duree, synthese))
        os.makedirs(D_LOGS, exist_ok=True)
        fichier = os.path.join(D_LOGS, "mission_%s_n%d.md" % (time.strftime("%Y%m%d_%H%M%S"), self.mid))
        with open(fichier, "w", encoding="utf-8") as f:
            f.write("\n".join(self.journal))
        M.maj_mission(self.mid, demande=self.demande, synthese=synthese, etat="terminée", duree_s=duree, journal=fichier)
        conf = re.search(r"(?i)confiance[^\n]*\n?[^\n]*?\b(élevé|elevé|moyen|faible)", synthese)
        M.ajouter_decision(self.mid, couper(synthese.split("##")[1] if "##" in synthese else synthese, 600),
                           "Agents appelés : %s ; désaccords : %d ; confiance : %s" % (", ".join(appeles), len(comp["desaccords"]), conf.group(1) if conf else "non précisée"))
        R.decharger_tous()                        # rend la mémoire à Windows
        self.suivre(etape="Terminé", agent="", modele="", statut="ok", termine=True, synthese=synthese, journal=fichier)
        return {"mission_id": self.mid, "synthese": synthese, "journal": fichier, "duree_s": duree, "mesures": self.mesures,
                "desaccords": comp["desaccords"], "notes": self.notes}


# =================================================================== Verrou (une seule mission à la fois)
def prendre_verrou():
    os.makedirs(os.path.dirname(F_VERROU), exist_ok=True)
    if os.path.exists(F_VERROU):
        try:
            pid = int(open(F_VERROU).read().strip() or 0)
        except ValueError:
            pid = 0
        if pid and pid != os.getpid() and R.pid_vivant(pid):
            return "une autre mission est déjà en cours (processus %d)" % pid
    with open(F_VERROU, "w") as f:
        f.write(str(os.getpid()))
    return None


def rendre_verrou():
    try:
        if open(F_VERROU).read().strip() == str(os.getpid()):
            with open(F_VERROU, "w") as f:   # verrou vidé (pas de suppression) = plus aucune mission en cours
                f.write("")
    except Exception:
        pass


def lancer_mission(demande, profil="complet", sans_goose=False, roles_fichier=None, goose_tolere=False):
    if not R.ollama_ok():
        return {"erreur": "Ollama ne répond pas : lance Ollama puis réessaie."}
    occupe = prendre_verrou()
    if occupe:
        return {"erreur": occupe}
    if R.processus_actif("goose.exe") and not goose_tolere:
        rendre_verrou()
        return {"erreur": "Goose travaille déjà dans une autre fenêtre (Ollama ne traite qu'une demande à la fois, problème n°12). Ferme-le puis relance la mission."}
    try:
        with R.PCEveille():
            m = Mission(demande, profil, sans_goose, roles_fichier)
            try:
                return m.lancer()
            except Exception as e:
                m.etat.update(termine=True, erreur="%s : %s" % (type(e).__name__, e))
                m.suivre(etape="Erreur")
                M.maj_mission(m.etat["mission_id"], etat="erreur") if m.etat.get("mission_id") else None
                return {"erreur": "%s : %s" % (type(e).__name__, e), "trace": traceback.format_exc()}
    finally:
        rendre_verrou()


def tester_modele(modele):
    """Test individuel d'un modèle : une question simple, vitesse, placement GPU/CPU. Résultat dans journaux\\tests_modeles.md."""
    if not R.est_installe(modele):
        print("%s n'est pas installé." % modele)
        return 1
    R.decharger_autres()
    avant = R.mesures()
    try:
        r = appeler(modele, "Réponds en français, en 3 phrases.", "Explique ce qu'est la mémoire vive (RAM) d'un ordinateur.",
                    think=False, num_predict=700, num_ctx=8192, delai=600)   # deepseek-r1 réfléchit même avec think:false
        if not r["texte"] and r["reflexion"]:
            r["texte"] = "(réponse vide : longueur épuisée par la réflexion) " + r["reflexion"][:100]
    except Exception as e:
        print("ÉCHEC : %s" % e)
        with open(os.path.join(ICI, "journaux", "tests_modeles.md"), "a", encoding="utf-8") as fh:
            fh.write("| %s | %s | ÉCHEC | - | - | - | - | %s |\n" % (time.strftime("%d/%m %H:%M"), modele, couper(str(e).replace("\n", " "), 160)))
        return 1
    place = next((m for m in R.charges() if m["nom"] in (modele, modele + ":latest")), {})
    apres = R.mesures()
    R.decharger(modele)
    pct = place.get("pct_gpu")
    placement = ("%s %% GPU / %s %% CPU" % (pct, 100 - pct)) if pct is not None else \
        "inconnu (Ollama annonce %s Go)" % place.get("taille_annoncee_go")
    ligne = "| %s | %s | %s s | %s | %s Go | %s | %s → %s Go | %s |" % (
        time.strftime("%d/%m %H:%M"), modele, r["chargement_s"], r["tokens_s"], place.get("taille_go"), placement,
        avant["ram_libre_go"], apres["ram_libre_go"], couper(r["texte"].replace("\n", " "), 120))
    f = os.path.join(ICI, "journaux", "tests_modeles.md")
    nouveau = not os.path.exists(f)
    with open(f, "a", encoding="utf-8") as fh:
        if nouveau:
            fh.write("# Tests individuels des modèles\n\n| Date | Modèle | Chargement | tokens/s | Taille chargée | Placement | RAM libre avant → après | Début de la réponse |\n|---|---|---|---|---|---|---|---|\n")
        fh.write(ligne + "\n")
    print(ligne)
    return 0


# =================================================================== Ligne de commande
def main(argv):
    global MUET
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if not argv or argv[0] in ("-h", "--aide", "--help"):
        print(__doc__)
        return 0
    MUET = "--muet" in argv
    if argv[0] == "--mission" and len(argv) > 1:
        roles_f = argv[argv.index("--roles") + 1] if "--roles" in argv else None
        r = lancer_mission(argv[1], "leger" if "--leger" in argv else "complet", "--sans-goose" in argv or "--depuis-goose" in argv, roles_f,
                           goose_tolere="--depuis-goose" in argv)
        if r.get("erreur"):
            print("oOTA : la mission n'a pas pu aboutir : " + r["erreur"])
            return 1
        print("\n=== SYNTHÈSE ===")
        print(r["synthese"])
        print("=== FIN ===\n(%d s — détail : %s)" % (r["duree_s"], r["journal"]))
        return 0
    if argv[0] == "--souvenir" and len(argv) > 1:
        try:
            # idée n°7 (12/11/2026) : tri avant d'enregistrer (ajouter / mettre à jour / supprimer / rien)
            d = M.trier_souvenir(" ".join(argv[1:]))
            print({"ajouter": "Souvenir enregistré (n°%d).", "mettre_a_jour": "Souvenir n°%d mis à jour : " + d["texte"],
                   "supprimer": "Souvenir n°%d oublié.", "rien": "Déjà en mémoire (souvenir n°%d) : rien à ajouter."}[d["action"]] % d["id"])
        except ValueError as e:
            print(e)
            return 1
        return 0
    if argv[0] == "--memoire" and len(argv) > 1:
        a = argv[1]
        if a == "lister":
            for l in M.lister(argv[2] if len(argv) > 2 else "souvenirs"):
                print(json.dumps(l, ensure_ascii=False)[:400])
        elif a == "chercher" and len(argv) > 2:
            for s in M.chercher(" ".join(argv[2:]), compter=False):   # simple consultation : pas comptée comme un usage
                print("[%s n°%d, %s, score %.2f] %s" % (s["genre"], s["id"], s["date"], s["score"], couper(s["texte"], 300)))
        elif a == "nettoyer":   # idée n°8 : liste seulement, ne supprime rien
            jours = int(argv[2]) if len(argv) > 2 and argv[2].isdigit() else 90
            vieux = M.a_nettoyer(jours)
            print("%d souvenir(s) jamais utilisé(s) depuis plus de %d jours%s" % (len(vieux), jours, " :" if vieux else "."))
            for s in vieux:
                print("  n°%d (%s) %s" % (s["id"], s["date"][:10], couper(s["texte"], 200)))
            if vieux:
                print("Pour en supprimer un : --memoire supprimer souvenirs <n°>")
        elif a == "modifier" and len(argv) > 4:
            champ = {"souvenirs": "texte", "projets": "description", "decisions": "decision", "missions": "synthese"}.get(argv[2], "texte")
            print("%d ligne(s) modifiée(s)." % M.modifier(argv[2], argv[3], {champ: " ".join(argv[4:])}))
        elif a == "supprimer" and len(argv) > 3:
            print("%d ligne(s) supprimée(s)." % M.supprimer(argv[2], argv[3]))
        else:
            print(__doc__)
            return 1
        return 0
    if argv[0] == "--tester-modele" and len(argv) > 1:
        return tester_modele(argv[1])
    if argv[0] == "--etat":
        print(json.dumps(R.mesures(), ensure_ascii=False, indent=1))
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
