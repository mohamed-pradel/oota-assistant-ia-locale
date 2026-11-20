# -*- coding: utf-8 -*-
r"""Carnet de commandes d'oOTA (17/11/2026, demande de l'utilisateur : « des gros carnets de méthodes déjà faits »).

Source : tldr-pages (https://github.com/tldr-pages/tldr), licence CC-BY 4.0 : pages d'aide courtes,
une commande = une description + des exemples prêts à copier. Version française prise quand elle existe.

Seules les commandes UTILES SUR CE PC sont gardées :
- pages Windows (sauf les commandes internes de cmd : dir, copy, del… qui ne marchent pas pareil dans PowerShell) ;
- pages Android (adb…) ;
- pages « common » seulement si le programme est vraiment installé ici (git, ffmpeg, python, curl…),
  et jamais les outils Linux de Git (grep, ls, cat dans ...\usr\bin) : le 4B partirait en commandes Linux.

Utilisation :
  python carnet-commandes.py --construire <dossier tldr décompressé (contient fr\ et en\)>
  python carnet-commandes.py "fermer un processus"
"""
import json, math, os, re, subprocess, sys, unicodedata, urllib.request

ICI = os.path.dirname(os.path.abspath(__file__))
CARNET = os.path.join(ICI, '..', 'connaissances', 'carnet-commandes.json')
SENS = os.path.join(ICI, '..', 'connaissances', 'carnet-commandes-sens.json')
# Sources en plus de tldr (17/11, idée n°49) : un fichier <nom>.json {source, pages} + <nom>-sens.json par source,
# écrits par ecrire_source() (voir sources-carnet.py). tldr reste prioritaire : une commande déjà dans le carnet n'est pas doublée.
SOURCES = os.path.join(ICI, '..', 'connaissances', 'carnet-sources')
MODELE_SENS = os.environ.get('CARNET_MODELE_SENS', 'paraphrase-multilingual')
# Poids par plateforme : une page de Paramètres ou de PowerShell passe un peu devant à score égal (ce sont les outils de CE PC)
POIDS_PLATEFORME = {'windows': 1.15, 'android': 1.0, 'common': 1.0, 'powershell': 1.0, 'parametres': 1.15, 'depannage': 0.9, 'adb': 1.0, 'cmd': 0.85}
POIDS_MOTS = float(os.environ.get('CARNET_POIDS_MOTS', '0.35'))   # 0.35 / 0.5 / 0.65 mesurés au --banc le 17/11
# Sens : en dessous de FOND_SENS = bruit de fond du modèle ; trouvée par le sens SEUL = au moins SEUIL_SENS (charabia, recette : 0,28 à 0,43
# avec paraphrase-multilingual). Chaque modèle a sa propre échelle de cosinus : à régler avec amelioration\banc-sens.py.
FOND_SENS = float(os.environ.get('CARNET_FOND_SENS', '0.2'))
SEUIL_SENS = float(os.environ.get('CARNET_SEUIL_SENS', '0.45'))

# Commandes internes de cmd (ou interdites par les consignes d'oOTA : wmic, findstr) : pas dans le carnet
INTERNES_CMD = set('''assoc break call cd chdir cls color copy date del dir echo endlocal erase exit for ftype goto if md
mkdir mklink move path pause popd prompt pushd rd ren rename rmdir set setlocal shift start time title type ver verify vol
wmic findstr find cmd'''.split())   # find.exe de Windows : même nom que le find Linux interdit par rappel.md

# Le français de l'utilisateur -> les mots anglais des pages (beaucoup de pages n'existent qu'en anglais)
SYNONYMES = {
    'fermer': 'kill terminate stop close end', 'arreter': 'stop kill terminate shutdown', 'tuer': 'kill terminate',
    'processus': 'process task', 'programme': 'process program application', 'tache': 'task process schedule',
    'lancer': 'start run launch execute', 'demarrer': 'start boot run', 'redemarrer': 'restart reboot',
    'eteindre': 'shutdown power off', 'veille': 'sleep hibernate power', 'ouvrir': 'open start',
    'fichier': 'file', 'fichiers': 'file files', 'dossier': 'directory folder', 'dossiers': 'directory folder',
    'copier': 'copy', 'deplacer': 'move', 'renommer': 'rename', 'supprimer': 'delete remove', 'effacer': 'delete remove erase',
    'creer': 'create make new', 'chercher': 'search find', 'trouver': 'find search locate', 'rechercher': 'search find',
    'lister': 'list', 'liste': 'list', 'afficher': 'display show list print', 'voir': 'show display list view',
    'taille': 'size', 'espace': 'space disk free', 'disque': 'disk drive volume', 'cle': 'usb drive',
    'reseau': 'network', 'internet': 'network connection ping', 'wifi': 'wireless wlan network', 'adresse': 'address ip',
    'connexion': 'connection network', 'port': 'port', 'telecharger': 'download', 'envoyer': 'send upload push',
    'utilisateur': 'user account', 'compte': 'account user', 'mot': 'password', 'passe': 'password',
    'service': 'service', 'services': 'service', 'pilote': 'driver', 'pilotes': 'driver', 'materiel': 'hardware system',
    'systeme': 'system', 'ordinateur': 'computer system', 'memoire': 'memory', 'processeur': 'cpu processor',
    'batterie': 'battery power', 'energie': 'power', 'ecran': 'screen display', 'son': 'sound audio volume',
    'image': 'image picture', 'video': 'video', 'convertir': 'convert', 'compresser': 'compress archive zip',
    'decompresser': 'extract unzip decompress', 'archive': 'archive zip', 'installer': 'install setup winget', 'desinstaller': 'uninstall remove',
    'mettre': 'update upgrade', 'jour': 'update upgrade', 'mise': 'update', 'version': 'version',
    'telephone': 'android device phone adb', 'application': 'app package application', 'applications': 'app package',
    'capture': 'screenshot screencap capture', 'journal': 'log event', 'journaux': 'log event', 'erreur': 'error',
    'droits': 'permission permissions access acl dacl', 'permissions': 'permission acl', 'proprietaire': 'owner ownership',
    'variable': 'variable environment', 'environnement': 'environment', 'chemin': 'path', 'heure': 'time clock',
    'date': 'date time', 'planifier': 'schedule task', 'registre': 'registry', 'pare': 'firewall', 'feu': 'firewall', 'pare-feu': 'firewall netfirewallrule',
    'depot': 'repository clone', 'branche': 'branch', 'historique': 'history log', 'modifications': 'changes diff status',
    'imprimer': 'print printer', 'imprimante': 'printer', 'partage': 'share', 'partager': 'share',
    'bluetooth': 'bluetooth', 'cache': 'cache', 'vider': 'clear flush empty', 'nettoyer': 'clean cleanup',
    'reparer': 'repair fix check', 'verifier': 'check verify test', 'tester': 'test check', 'ip': 'ip address',
    'annuler': 'undo revert reset cancel abort', 'dernier': 'last latest previous', 'revenir': 'revert restore undo',
    'restaurer': 'restore', 'sauvegarder': 'backup save', 'sauvegarde': 'backup', 'libre': 'free available',
    'occupe': 'used usage', 'cloner': 'clone', 'publier': 'push publish', 'recuperer': 'pull fetch download get',
    'logiciel': 'software package install', 'logiciels': 'software package',
    'dns': 'dns', 'ping': 'ping', 'serveur': 'server', 'contenu': 'content contents list', 'texte': 'text', 'lire': 'read display',
    # 17/11 (sources en plus : Paramètres, aide PowerShell, adb, dépannage)
    'carte': 'adapter card', 'cartes': 'adapter card', 'parametres': 'settings', 'parametre': 'settings', 'reglages': 'settings', 'reglage': 'settings',
    'activer': 'enable turn on', 'desactiver': 'disable turn off', 'fond': 'background wallpaper', 'store': 'appx store package',
    'partition': 'partition volume', 'partitions': 'partition volume', 'disques': 'disk', 'zip': 'zip archive compress', 'apk': 'apk install app',
    'acces': 'access', 'hotspot': 'hotspot', 'partage': 'share sharing hotspot', 'clavier': 'keyboard', 'souris': 'mouse touchpad',
    'notifications': 'notifications', 'luminosite': 'brightness display', 'resolution': 'resolution display', 'langue': 'language',
    'micro': 'microphone', 'camera': 'camera webcam', 'webcam': 'webcam camera', 'antivirus': 'defender security antivirus',
    'echoue': 'fails failed error', 'deconnecte': 'disconnect drop', 'lent': 'slow performance', 'lente': 'slow performance',
    'demarrage': 'startup boot', 'ecouteurs': 'headphones audio', 'casque': 'headset headphones audio', 'hdmi': 'hdmi displayport audio',
    # 17/11 au soir (idée n°49, ratés du banc) : sens courants qui manquaient. « Windows » = le système d'exploitation (sinon « wsl » passait
    # devant « ver » / systeminfo) ; « cachés » (fichiers) = hidden, pas « cache » ; « utilise le port » = qui écoute sur ce port ;
    # « contenu d'une archive » = la liste de ce qu'elle contient ; « droits d'accès » = listes de contrôle d'accès (ACL / DACL).
    'windows': 'windows operating system os', 'caches': 'hidden', 'cachees': 'hidden', 'cachee': 'hidden', 'masques': 'hidden',
    'utilise': 'used listening using', 'ecoute': 'listening', 'contenus': 'contents list', 'dacl': 'dacl',
    'changer': 'change modify set', 'modifier': 'modify change set edit',
}
# 17/11 (n°49) : expressions françaises dont le sens n'est pas la somme des mots : remplacées par UN mot avant la recherche.
# « point d'accès » = hotspot (avant, « accès » seul était traduit « hotspot » et tirait « droits d'accès » vers le Wi-Fi) ;
# « droits d'accès » = permissions (le mot « accès » seul attirait « partition access path »).
EXPRESSIONS = [(r"\bpoints? d ?acces\b", 'hotspot'), (r"\bdroits? d ?acces\b", 'droits'), (r"\bpermissions? d ?acces\b", 'droits'),
               (r"\bversion (de |d )?windows\b", 'version windows systeme')]
VIDES = set('le la les un une des de du d l a au aux et ou en dans sur pour par avec sans mon ma mes ton ta tes son sa ses ce cette ces qui que quoi comment est sont je tu il on nous vous faire fait'.split())
# 17/11 : mots de plainte (« ne marche plus ») : aucun sens technique, « marche » -> « work » attirait git (« working tree »)
VIDES |= set('ne pas plus marche marcher fonctionne veux voudrais peux faut tout temps toujours'.split())


def sans_accents(t):
    return ''.join(c for c in unicodedata.normalize('NFD', t.lower()) if unicodedata.category(c) != 'Mn')


def mots(t):
    return [m for m in re.findall(r"[a-z0-9][a-z0-9\-\.]*", sans_accents(t)) if m not in VIDES]


def expressions(question):
    q = sans_accents(question).replace("'", ' ').replace('’', ' ')
    for motif, mot in EXPRESSIONS:
        q = re.sub(motif, mot, q)
    return q


def avec_singuliers(ensemble):
    """Les pages écrivent « Displays », « files » : la question dit « display », « file ». Ajoute le singulier (17/11, n°49)."""
    return ensemble | {m[:-1] for m in ensemble if len(m) > 3 and m.endswith('s') and not m.endswith('ss')}


def lire_page(chemin):
    nom, desc, exemples, ex_desc = '', [], [], None
    with open(chemin, encoding='utf-8') as f:
        for ligne in f:
            ligne = ligne.rstrip()
            if ligne.startswith('# '):
                nom = ligne[2:].strip()
            elif ligne.startswith('> '):
                t = ligne[2:].strip()
                if not t.lower().startswith(('plus d', 'more information', 'see also', 'voir aussi')):
                    desc.append(t)
            elif ligne.startswith('- '):
                ex_desc = ligne[2:].strip().rstrip(':')
            elif ligne.startswith('`') and ex_desc is not None:
                exemples.append([ex_desc, ligne.strip('`')])
                ex_desc = None
    return {'nom': nom, 'desc': ' '.join(desc), 'ex': exemples}


def construire(racine):
    pages = {}
    for plateforme in ('windows', 'android', 'common'):
        for langue in ('en', 'fr'):   # fr en dernier : remplace l'anglais quand il existe
            dossier = os.path.join(racine, langue, plateforme)
            if not os.path.isdir(dossier):
                continue
            for fichier in os.listdir(dossier):
                cle = fichier[:-3]
                p =lire_page(os.path.join(dossier, fichier))
                ancien = pages.get((plateforme, cle))
                p['en'] = (ancien or {}).get('en', '') if langue == 'fr' else p['desc'] + ' ' + ' '.join(e[0] for e in p['ex'])
                p['langue'] = langue
                p['plateforme'] = plateforme
                pages[(plateforme, cle)] = p
    # Ce qui existe VRAIMENT sur ce PC : cmdlets, fonctions et programmes vus par PowerShell (Linux de Git exclu)
    sortie = subprocess.run(['powershell', '-NoProfile', '-Command',
        "Get-Command -CommandType Cmdlet,Function,Application -ErrorAction SilentlyContinue | "
        "Where-Object { $_.CommandType -ne 'Application' -or $_.Source -notmatch '\\\\usr\\\\bin\\\\' } | "
        "ForEach-Object { $_.Name -replace '\\.exe$','' }"], capture_output=True, text=True, encoding='utf-8', errors='ignore').stdout
    presentes = {n.strip().lower() for n in sortie.splitlines() if n.strip()}
    garde = []
    deja = set()
    for (plateforme, cle), p in sorted(pages.items(), key=lambda kv: ('windows', 'android', 'common').index(kv[0][0])):
        if cle in INTERNES_CMD or cle in deja:
            continue
        # Page « alias » (son seul exemple renvoie vers une autre page : « tldr magick convert ») : inutile
        if all(c.startswith('tldr ') for _, c in p['ex']):
            continue
        # page « adb-install » -> programme « adb » ; « git-commit » -> « git » ; cmdlet « stop-process » tel quel
        if cle not in presentes and cle.split('-')[0] not in presentes:
            continue
        deja.add(cle)
        p['cle'] = cle
        garde.append(p)
    os.makedirs(os.path.dirname(CARNET), exist_ok=True)
    with open(CARNET, 'w', encoding='utf-8') as f:
        json.dump({'source': 'tldr-pages, licence CC-BY 4.0, https://github.com/tldr-pages/tldr', 'pages': garde}, f, ensure_ascii=False)
    par = {}
    for p in garde:
        par[p['plateforme']] = par.get(p['plateforme'], 0) + 1
    print(f"Carnet construit : {len(garde)} commandes {par} -> {os.path.abspath(CARNET)}")
    # Recherche par le SENS (17/11) : modèle multilingue de Hugging Face (paraphrase-multilingual-mpnet, via Ollama),
    # pour qu'une question en français trouve une page écrite en anglais sans dépendre du dictionnaire SYNONYMES.
    sens = {}
    textes = [(p['cle'], texte_sens(p)) for p in garde]
    for i in range(0, len(textes), 32):
        lot = textes[i:i + 32]
        for (cle, _), v in zip(lot, vecteurs([t[:1500] for _, t in lot])):
            sens[cle] = [round(x, 5) for x in v]
    with open(SENS, 'w', encoding='utf-8') as f:
        json.dump({'modele': MODELE_SENS, 'vecteurs': sens}, f)
    print(f"Sens calculé pour {len(sens)} commandes ({MODELE_SENS})")


def est_probleme(question):
    """La question décrit-elle une PANNE (« le son ne marche plus ») plutôt qu'une action (« éteins le PC ») ?
    Les articles de dépannage ne passent devant les commandes que pour une panne (17/11 : « éteindre l'ordinateur dans
    une heure » donnait « l'écran s'éteint quand le PC est verrouillé » avant la commande shutdown)."""
    q = sans_accents(question)
    return bool(re.search(r"\b(ne|n'|pas|plus|erreur|echou\w*|bloqu\w*|probleme\w*|plant\w*|lent\w*|deconnect\w*|bug\w*|impossible|"
                          r"marche|fonctionne|panne|refuse|crash\w*|ecran bleu|introuvable|disparu\w*|coupe\w*)\b", q))


def texte_sens(p):
    return f"{p['cle']} : {p['desc']} {p.get('en', '')} " + ' ; '.join(e[0] for e in p['ex'])


def ecrire_source(nom, licence, pages, sens=True):
    """Écrit une source du carnet (pages au format {cle, desc, ex, plateforme}) et, si possible, ses vecteurs de sens."""
    os.makedirs(SOURCES, exist_ok=True)
    for p in pages:
        p.setdefault('en', '')
        p['cle'] = p['cle'].lower()
    with open(os.path.join(SOURCES, nom + '.json'), 'w', encoding='utf-8') as f:
        json.dump({'source': licence, 'pages': pages}, f, ensure_ascii=False)
    if not sens:
        return len(pages)
    vs = {}
    for i in range(0, len(pages), 32):
        lot = pages[i:i + 32]
        for p, v in zip(lot, vecteurs([texte_sens(p)[:1500] for p in lot])):
            vs[p['cle']] = [round(x, 5) for x in v]
    with open(os.path.join(SOURCES, nom + '-sens.json'), 'w', encoding='utf-8') as f:
        json.dump({'modele': MODELE_SENS, 'vecteurs': vs}, f)
    return len(pages)


def charger_tout():
    """Toutes les pages (tldr d'abord, puis chaque source) + leurs vecteurs de sens + la licence de chaque page."""
    with open(CARNET, encoding='utf-8') as f:
        c = json.load(f)
    pages = c['pages']
    for p in pages:
        p['_source'] = c.get('source', 'tldr-pages, CC-BY 4.0')
    fichiers_sens = [SENS]
    deja = {p['cle'] for p in pages}
    if os.path.isdir(SOURCES):
        for nom in sorted(os.listdir(SOURCES)):
            if not nom.endswith('.json') or nom.endswith('-sens.json'):
                continue
            with open(os.path.join(SOURCES, nom), encoding='utf-8') as f:
                s = json.load(f)
            for p in s['pages']:
                if p['cle'] in deja:
                    continue
                deja.add(p['cle'])
                p['_source'] = s.get('source', nom)
                pages.append(p)
            fichiers_sens.append(os.path.join(SOURCES, nom[:-5] + '-sens.json'))
    return pages, fichiers_sens


def vecteurs(textes):
    req = urllib.request.Request('http://127.0.0.1:11434/api/embed', headers={'Content-Type': 'application/json'},
                                 data=json.dumps({'model': MODELE_SENS, 'input': textes}).encode())
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())['embeddings']


def cosinus(a, b):
    s = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a)); nb = math.sqrt(sum(y * y for y in b))
    return s / (na * nb) if na and nb else 0.0


def chercher(question, nb=3, mode='mixte'):
    pages, fichiers_sens = charger_tout()
    q = mots(expressions(question))
    probleme = est_probleme(question)
    if not q:
        return 'Donne 2 à 5 mots qui décrivent ce que tu veux faire (ex. « fermer un programme »).'
    # Chaque mot de la question compte UNE fois : son meilleur résultat parmi lui-même et ses traductions.
    # Un mot rare (mp3, ip, firewall) pèse plus qu'un mot partout (process, file) : idf.
    groupes = []
    for m in q:
        syn = SYNONYMES.get(m, '') or SYNONYMES.get(m[:-1], '') if m.endswith('s') else SYNONYMES.get(m, '')
        groupes.append([(m, 1.0)] + [(s, 0.8) for s in syn.split() if s != m])
    fiches = []
    compte = {}
    for p in pages:
        nom = p['cle'].lower()
        d = avec_singuliers(set(mots(p['desc'] + ' ' + p.get('en', ''))))
        e = avec_singuliers(set(mots(' '.join(x[0] + ' ' + x[1] for x in p['ex']))))
        fiches.append((p, nom, d, e))
        if p['plateforme'] == 'depannage':
            continue   # 17/11 : les longs articles de dépannage gonflaient le compte des mots (shutdown, time…) et cachaient les commandes
        for m in d | e | set(nom.split('-')):
            compte[m] = compte.get(m, 0) + 1
    n = len(pages)
    # Sens de la question (si Ollama ou le fichier manque : mots-clés seuls, sans erreur)
    proche = {}
    if mode != 'mots':
        try:
            vs = {}
            for fs in reversed(fichiers_sens):   # tldr lu en dernier : il garde la priorité en cas de doublon
                if os.path.exists(fs):
                    with open(fs, encoding='utf-8') as f:
                        d = json.load(f)
                    if d.get('modele', MODELE_SENS) == MODELE_SENS:   # vecteurs d'un autre modèle : incomparables
                        vs.update(d['vecteurs'])
            vq = vecteurs([question])[0]
            proche = {cle: cosinus(vq, v) for cle, v in vs.items()}
        except Exception:
            proche = {}
    resultats = []
    for p, nom, d, e in fiches:
        score, touches = 0.0, 0
        for groupe in groupes:
            meilleur = 0.0
            for m, poids in groupe:
                idf = math.log(1 + n / (1 + compte.get(m, 0)))
                if m == nom:
                    v = 4
                elif m in nom.split('-'):
                    v = 2
                elif m in d:
                    v = 1.5
                elif m in e:
                    v = 0.7
                else:
                    continue
                meilleur = max(meilleur, v * poids * idf)
            score += meilleur
            touches += meilleur > 0
        if score:
            # Une page qui répond à TOUS les mots de la question passe devant une page qui en a un seul très rare
            score *= (touches / len(groupes)) ** 2
            score *= POIDS_PLATEFORME.get(p['plateforme'], 1.0)
            if p['plateforme'] == 'depannage' and not probleme:
                score *= 0.3
        resultats.append([score, p])
    # Mélange : mots-clés ramenés entre 0 et 1, plus le sens (au-dessus du bruit de fond de 0,2)
    plus_haut = max((r[0] for r in resultats), default=0) or 1
    for r in resultats:
        mots_cles = r[0] / plus_haut
        c = proche.get(r[1]['cle'], 0.0)
        # Trouvée par le sens SEULEMENT : il faut au moins 0,45 (charabia et « recette de gâteau » : 0,28 à 0,43 ; vraies questions : 0,45 à 0,58)
        s = 0.0 if not proche or (r[0] == 0 and c < SEUIL_SENS) else max(0.0, c - FOND_SENS) / (1 - FOND_SENS)
        if r[1]['plateforme'] == 'depannage' and not probleme:
            s *= 0.3
        r[0] = s if mode == 'sens' else (mots_cles if not proche else POIDS_MOTS * mots_cles + (1 - POIDS_MOTS) * s)
    resultats = [r for r in resultats if r[0] > 0.05]
    resultats.sort(key=lambda r: -r[0])
    if not resultats:
        return f"Rien dans le carnet pour « {question} ». Cherche sur Internet (outil de recherche web)."
    sortie, licences = [], []
    for score, p in resultats[:nb]:
        lignes = [f"## {p['cle']} ({p['plateforme']}) : {p['desc']}"]
        for d, c in p['ex'][:6]:
            c = re.sub(r'\{\{(.*?)\}\}', r'<\1>', c)
            lignes.append(f"- {d} : {c}")
        if p.get('etapes'):   # fiche de dépannage : les étapes dans l'ordre
            lignes += [f"{i}. {e}" for i, e in enumerate(p['etapes'][:8], 1)]
        sortie.append('\n'.join(lignes))
        lic = p.get('_source', '').split(',')[0]
        if lic and lic not in licences:
            licences.append(lic)
    sortie.append(f"(Sources : {' ; '.join(licences)}. Remplace les <…> par les vraies valeurs. Ce sont des exemples : vérifie le résultat après.)")
    return '\n\n'.join(sortie)


# Banc du carnet : questions de l'utilisateur, en français courant -> pages acceptées (expression régulière)
BANC = [('voir mon adresse ip', 'ipconfig'), ('fermer un processus', 'taskkill'), ('désinstaller une application du téléphone', 'adb-uninstall'),
        ('annuler le dernier commit git', 'git-revert|git-reset'), ('installer un logiciel', 'winget'), ('lister les services', 'sc|get-service'),
        ('mon wifi ne marche plus', 'netsh.*|ipconfig'), ("éteindre l'ordinateur dans une heure", 'shutdown'), ('quels programmes tournent', 'tasklist|get-process'),
        ('vider le cache dns', 'ipconfig'), ('copier un fichier sur le téléphone', 'adb-push|adb'), ('mettre à jour tous mes logiciels', 'winget'),
        ('voir la version de windows', 'winver|systeminfo|ver'), ('qui utilise le port 8000', 'netstat'), ('tester si un site répond', 'ping|curl|test-netconnection'),
        ('réparer les fichiers système', 'sfc|dism'), ('faire une capture du téléphone', 'adb-shell|adb|screencap|adb:take-a-screenshot'), ('voir le contenu d un zip', 'tar|expand-archive|7z')]
# 17/11 (sources en plus, idée n°49) : questions que tldr seul ne couvrait pas
BANC_SOURCES = [("ouvrir les réglages du point d'accès mobile", 'ms-settings:network-mobilehotspot'), ('ouvrir les paramètres bluetooth', 'ms-settings:bluetooth'),
                ('ouvrir les réglages du son', 'ms-settings:sound.*'), ('ouvrir windows update', 'ms-settings:windowsupdate'),
                ("changer le fond d'écran", 'ms-settings:personalization-background'), ('voir les cartes réseau', 'get-netadapter'),
                ('désactiver la carte réseau', 'disable-netadapter'), ('compresser un dossier en zip', 'compress-archive|tar|7z'),
                ('voir les applications du store installées', 'get-appxpackage'), ('ouvrir un port dans le pare-feu', 'new-netfirewallrule|netsh.*'),
                ('voir les disques et partitions', 'get-disk|get-partition|get-volume|get-physicaldisk|diskpart'),
                ('installer une application apk sur le téléphone', 'adb-install|adb:install.*'), ('connecter le téléphone en wifi avec adb', 'adb-connect|adb:.*wi-fi.*|adb:connect.*'),
                ('mon wifi se déconnecte tout le temps', 'depannage:.*(wireless|wifi|wi-fi).*|netsh.*|ms-settings:network.*'),
                ("le son ne marche plus par l'hdmi", 'depannage:.*audio.*|ms-settings:sound.*'), ('windows update échoue', 'depannage:.*update.*|ms-settings:windowsupdate.*'),
                # 17/11 : commandes de Windows (source 8)
                ('copier un dossier avec tous ses sous-dossiers', 'robocopy|xcopy|copy-item'), ('lancer un programme tous les jours à 8 heures', 'schtasks.*|register-scheduledtask|new-scheduledtask.*'),
                ("changer les droits d'accès d'un dossier", 'icacls|set-acl|takeown'), ('vérifier le disque dur pour des erreurs', 'chkdsk|repair-volume'),
                ('voir les fichiers cachés d un dossier', 'attrib|get-childitem|dir'), ('redémarrer le pc tout de suite', 'shutdown|restart-computer')]


def banc(questions, modes=('mots', 'sens', 'mixte'), afficher=True):
    """Rend {mode: (top1, top3)} ; affiche les ratés du mode mixte."""
    res = {}
    for mode in modes:
        top1 = top3 = 0
        for q, attendu in questions:
            noms = re.findall(r'^## (\S+)', chercher(q, 3, mode), re.M)
            ok = [bool(re.fullmatch(attendu, x)) for x in noms]
            top1 += bool(ok[:1] and ok[0]); top3 += any(ok)
            if afficher and mode == 'mixte' and not any(ok):
                print(f"   raté ({mode}) : {q} -> {noms}")
        res[mode] = (top1, top3)
        if afficher:
            print(f"{mode:6} : top 1 = {top1}/{len(questions)}, top 3 = {top3}/{len(questions)}")
    return res


if __name__ == '__main__':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass
    if len(sys.argv) >= 3 and sys.argv[1] == '--construire':
        construire(sys.argv[2])
    elif len(sys.argv) >= 2 and sys.argv[1] == '--banc':
        banc(BANC_SOURCES if '--sources' in sys.argv else BANC + BANC_SOURCES if '--tout' in sys.argv else BANC)
    elif len(sys.argv) >= 2:
        print(chercher(' '.join(sys.argv[1:])))
    else:
        print(__doc__)
