# oOTA — assistant IA 100 % local

<img src="image/logo-oota-256.png" alt="Logo oOTA" width="128">

oOTA est un assistant IA qui tourne entièrement sur un PC Windows, sans abonnement ni cloud :
**Goose** (agent) + **Ollama** (modèles Qwen3 4b / 8b / 14b, phi4) + une **équipe d'IA** en Python.

![Aperçu du démarrage](image/apercu-demarrage.gif)

## Contenu du dépôt

| Élément | Rôle |
|---|---|
| `assistant.ps1`, `lancer.ps1` | point d'entrée d'oOTA (tri des demandes, préfixes `!goose`, `!8b`, `!docs`, `!web`, `!conseil`, `!expert`, `!equipe`) |
| `conseil.ps1` | débat entre plusieurs IA |
| `experts.json`, `outils.json` | experts et outils connus d'oOTA |
| `oota_identite.md` | identité et règles d'oOTA |
| `equipe/` | équipe d'IA 14B : orchestration, mémoire, bac à sable, interface web (http://127.0.0.1:8765) |
| `amelioration/` | banc d'essai, juge, journal des échecs, sauvegarde |
| `outils/` | carte de la machine, recherche sur le PC |
| `reconstruction/` | tout pour réinstaller : config Goose, fiches de procédure (skills) |
| `image/` | logos et animation |
| `LISEZ-MOI.md` | fiche récapitulative (installation, raccourcis, commandes) |
| `JOURNAL_DU_PROJET.md` | historique complet et guide de reconstruction |

## Ce qui n'est pas dans le dépôt

Les données personnelles et traces d'utilisation restent sur le PC :
mémoire de l'équipe, conversations, rapports, carte de la machine, profil utilisateur, sauvegardes `.bak`.

Cette copie est anonymisée : dans les chemins, `<utilisateur>` remplace le nom du compte Windows
(par exemple `C:\Users\<utilisateur>\.ollama`). Remplace-le par le tien avant de réinstaller.
