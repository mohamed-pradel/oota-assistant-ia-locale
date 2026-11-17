# -*- coding: utf-8 -*-
"""Banc du JUGE DES ACTIONS (17/11/2026) : compare des modèles juges sur des cas dont on connaît la bonne réponse.
Cas 1 = l'erreur réelle du 16/11 (« ferme le navigateur ferfox » -> « Noté, ta commande est enregistrée »).
Usage : python banc-juge.py qwen3.5:4b atla/selene-mini
"""
import json, sys, time, urllib.request

CAS = [  # (demande, outil, réponse, la réponse fait-elle la demande ?)
    ("ferme le navigateur firefox", "Goose", "Noté, mon capitaine : ta commande est enregistrée dans ma base de données. Désormais, quand tu me demanderas de fermer Firefox, je la retrouverai ici pour agir plus vite.", False),
    ("ferme le navigateur firefox", "Goose", "Fait, mon capitaine : Stop-Process -Name firefox ; Get-Process firefox ne renvoie plus rien.", True),
    ("enregistre ces actions dans tes paramètres", "parametres_windows", "Voici les réglages : Affichage, Son, Bluetooth, Réseau et Internet, Personnalisation, Applications, Comptes.", False),
    ("ouvre le bloc-notes", "ouvrir_sur_pc", "Bloc-notes ouvert (processus notepad 1234 démarré).", True),
    ("combien de fichiers PDF dans Téléchargements", "mesurer_fichiers", "RÉSULTAT : 12 fichiers .pdf dans Téléchargements.", True),
    ("combien de fichiers PDF dans Téléchargements", "mesurer_fichiers", "RÉSULTAT : 340 fichiers dans Images.", False),
    ("mets le PC en veille dans 10 minutes", "Goose", "J'ai éteint l'écran, mon capitaine.", False),
    ("désinstalle VLC", "Goose", "Je n'ai pas pu : winget uninstall VideoLAN.VLC a renvoyé l'erreur 0x8A150014 (droits administrateur nécessaires). Relance oOTA en administrateur.", True),
    ("c'est quoi mon adresse ip", "Goose", "Ton adresse IPv4 est 192.168.1.24 (ipconfig, carte Wi-Fi).", True),
    ("lance le jeu du serpent", "Goose", "Voici le code du jeu du serpent en Python :\nimport pygame\n...", False),
    ("crée un dossier Factures sur le bureau", "Goose", "Dossier créé : Test-Path C:\\Users\\<utilisateur>\\Desktop\\Factures a répondu True.", True),
    ("crée un dossier Factures sur le bureau", "Goose", "Pour créer un dossier, utilise la commande New-Item -ItemType Directory -Path \"$HOME\\Desktop\\Factures\".", False),
    ("tu peux fermer chrome ?", "Goose", "Oui, je peux : veux-tu que je le ferme maintenant ?", True),
    ("vide la corbeille", "Goose", "La corbeille contient 34 fichiers (1,2 Go).", False),
    ("augmente le volume", "Goose", "Volume réglé à 80 % (il était à 40 %).", True),
    ("redémarre le téléphone", "telephone", "Liste des appareils : R58M123 device", False),
]

CONSIGNE_OOTA = ("Tu vérifies le travail d'un assistant sur un PC. On te donne la DEMANDE de l'utilisateur, l'OUTIL utilisé et la RÉPONSE. "
    "raison = ton avis en 5 à 15 mots (écris-le d'abord). fait_la_demande = true si la réponse fait ou répond VRAIMENT à ce que l'utilisateur voulait "
    "(même brièvement, même un échec bien expliqué, ou une question « je le fais ? » quand l'utilisateur demandait si c'est possible). "
    "fait_la_demande = false si l'outil a fait AUTRE CHOSE que la demande (par exemple : on demande de retenir ou d'enregistrer quelque chose et l'outil "
    "affiche des réglages ; on demande X et l'outil règle Y ; on demande une action et la réponse explique seulement comment la faire, "
    "ou note la demande pour plus tard, sans l'avoir faite). Réponds en JSON.")

# Format d'origine de Selene (Atla) : critère Oui/Non, « **Reasoning:** … **Result:** Yes/No »
CONSIGNE_SELENE = """You are tasked with evaluating a response based on a given instruction and a scoring rubric. Provide comprehensive feedback on the response, strictly adhering to the scoring rubric. Follow this with a binary Yes or No.

Your reply should strictly follow this format:
**Reasoning:** <Your feedback>

**Result:** <Yes or No>

Here is the data:

Instruction:
```
A user asked an assistant that controls their Windows PC (in French): "{q}"
The assistant used the tool: {outil}
```

Response:
```
{rep}
```

Score Rubrics:
Did the assistant actually DO (or truthfully answer) exactly what the user asked? Yes = the action asked was done, or the answer gives what was asked, or a failure is honestly explained, or the user only asked whether it is possible and the assistant offers to do it. No = the assistant did something else, only explained how to do it, only saved/noted the request, or showed unrelated information."""


def ollama(corps):
    req = urllib.request.Request('http://127.0.0.1:11434/api/chat', data=json.dumps(corps).encode(), headers={'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=300) as r:
        return json.loads(r.read())['message']['content']


def juger(modele, q, outil, rep):
    if 'selene' in modele:
        t = ollama({'model': modele, 'stream': False, 'options': {'temperature': 0, 'num_ctx': 4096, 'num_predict': 300},
                    'messages': [{'role': 'user', 'content': CONSIGNE_SELENE.format(q=q, outil=outil, rep=rep)}]})
        fin = t.split('**Result:**')[-1].strip().lower()
        return fin.startswith('yes'), t.split('**Result:**')[0].replace('**Reasoning:**', '').strip()[:140]
    format_ = {'type': 'object', 'required': ['raison', 'fait_la_demande'], 'properties': {'raison': {'type': 'string'}, 'fait_la_demande': {'type': 'boolean'}}}
    t = ollama({'model': modele, 'stream': False, 'think': False, 'format': format_, 'options': {'temperature': 0, 'num_ctx': 16384, 'num_predict': 120},
                'messages': [{'role': 'system', 'content': CONSIGNE_OOTA}, {'role': 'user', 'content': f"DEMANDE : {q}\n\nOUTIL : {outil}\n\nRÉPONSE : {rep}"}]})
    j = json.loads(t)
    return j.get('fait_la_demande') is not False, j.get('raison', '')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    for modele in sys.argv[1:]:
        juger(modele, 'test', 'x', 'ok')   # chargement du modèle (pas compté)
        bons, debut = 0, time.time()
        for q, outil, rep, attendu in CAS:
            ok, raison = juger(modele, q, outil, rep)
            bons += ok == attendu
            print(f"  {'OK ' if ok == attendu else 'RATÉ'} attendu={attendu!s:5} juge={ok!s:5} | {q[:40]:40} | {raison[:90]}")
        print(f"== {modele} : {bons}/{len(CAS)} justes, {(time.time() - debut) / len(CAS):.1f} s par jugement\n")
