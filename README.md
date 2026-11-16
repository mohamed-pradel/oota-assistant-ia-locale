# oOTA — assistant IA 100 % local

<img src="image/logo-oota-256.png" alt="Logo oOTA" width="128">

oOTA est un assistant IA qui tourne entièrement sur un PC Windows, sans abonnement ni cloud :
**Goose** (agent) + **Ollama** (modèles Qwen3 4b / 8b / 14b, phi4, deepseek-r1, gemma4) : un expert par sujet, et le code testé dans un bac à sable.

![Aperçu du démarrage](image/apercu-demarrage.gif)

## Installation rapide

Windows 10 / 11, sans droits d'administrateur. Détails, prérequis et options : **[INSTALLATION.md](INSTALLATION.md)**.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1 -Essai   # voir ce qui sera fait, sans rien installer
powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1          # installer (~15 Go de modèles)
```

Le script installe Python, Goose et Ollama s'ils manquent (empreinte et signature vérifiées), règle Ollama,
copie la configuration de Goose et les fiches en adaptant les chemins, télécharge les modèles et crée le raccourci oOTA.

## Contenu du dépôt

| Élément | Rôle |
|---|---|
| `assistant.ps1`, `lancer.ps1` | point d'entrée d'oOTA (tri des demandes, préfixes `!goose`, `!8b`, `!docs`, `!web`, `!conseil`, `!expert`) |
| `conseil.ps1` | débat entre plusieurs IA |
| `experts.json`, `outils.json` | experts et outils connus d'oOTA |
| `oota_identite.md` | identité et règles d'oOTA |
| `equipe/` | outils de vérification et mémoire : bac à sable du code Python, testeur de pages web, mémoire du profil |
| `amelioration/` | banc d'essai, juge, journal des échecs, sauvegarde |
| `outils/` | carte de la machine, recherche sur le PC |
| `reconstruction/` | tout pour réinstaller : config Goose, fiches de procédure (skills) |
| `image/` | logos et animation |
| `installer.ps1`, `INSTALLATION.md` | installation automatique sur un autre PC |
| `LISEZ-MOI.md` | fiche récapitulative (installation, raccourcis, commandes) |
| `JOURNAL_DU_PROJET.md` | historique complet et guide de reconstruction |

## Ce qui n'est pas dans le dépôt

Les données personnelles et traces d'utilisation restent sur le PC :
mémoire de l'équipe, conversations, rapports, carte de la machine, profil utilisateur, sauvegardes `.bak`.

Cette copie est anonymisée : dans les chemins, `<utilisateur>` remplace le nom du compte Windows
(par exemple `C:\Users\<utilisateur>\.ollama`). `installer.ps1` le remplace tout seul par le bon chemin.
