# Installer oOTA

oOTA tourne entièrement sur un PC Windows : aucun abonnement, aucun cloud. L'installation se fait dans le profil
de l'utilisateur, **sans droits d'administrateur**.

## Ce qu'il faut

| | Minimum | Conseillé |
|---|---|---|
| Système | Windows 10 ou 11 (64 bits) | Windows 11 |
| Mémoire vive | 16 Go | 32 Go |
| Carte graphique | aucune (tout tourne sur le processeur, lentement) | NVIDIA 6 Go ou plus, pilote **570 ou plus récent** |
| Disque libre | 20 Go | 65 Go avec les experts 14B |
| Connexion | ~15 Go à télécharger (~40 Go de plus pour les experts 14B) | |

Logiciels installés par le script s'ils manquent : **Python 3.14** (via winget), **Goose 1.58.0**, **Ollama 0.40.16**,
**adb / fastboot** (téléphone Android). Facultatif : **Node.js** (pour tester les pages web créées par oOTA).

## Installation automatique

1. Récupérer le projet, de préférence dans `Bureau\All projects\Assistant oOTA` (n'importe quel dossier marche) :
   ```powershell
   gh repo clone <compte-github>/oota-assistant-ia-locale "$env:USERPROFILE\Desktop\All projects\Assistant oOTA"
   ```
   (ou « Code → Download ZIP » sur GitHub, puis extraire).
2. Vérifier d'abord ce que le script va faire, sans rien installer :
   ```powershell
   cd "$env:USERPROFILE\Desktop\All projects\Assistant oOTA"
   powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1 -Essai
   ```
3. Installer :
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1
   ```
4. Fermer le terminal, en ouvrir un nouveau, puis double-cliquer sur **oOTA** sur le Bureau.

### Options du script

| Option | Effet |
|---|---|
| `-Essai` | n'installe rien ; écrit la configuration adaptée dans `%TEMP%\oota-installation-essai` pour la relire |
| `-AvecEquipe` | ajoute les experts 14B (qwen3:14b, deepseek-r1:14b, phi4:14b, gemma4:12b ; ~33 Go, environ 1 h par modèle). Sans eux, oOTA utilise qwen3:8b |
| `-AvecIndex` | indexe tout de suite les documents (Bureau, Documents, Téléchargements) pour la recherche |
| `-SansModeles` | ne télécharge pas les modèles (à faire plus tard avec `ollama pull`) |
| `-SansAndroid` | n'installe pas adb / fastboot |

Le script peut être relancé sans risque : ce qui est déjà installé est gardé.

## Ce que fait le script

1. **Vérifie** l'espace disque, la carte graphique et la version du pilote NVIDIA.
2. **Python** (winget si absent) et la bibliothèque `pypdf`.
3. **Goose** : télécharge la version 1.58.0 depuis GitHub et **compare son empreinte SHA256** à celle publiée ; fichier refusé si elle diffère.
4. **Ollama** : télécharge la version 0.40.16 et **vérifie la signature** « Ollama Inc. » ; installation silencieuse.
5. **adb / fastboot** depuis le site de Google.
6. **Lanceur PowerShell UTF-8** compilé depuis `shell-utf8.cs` (sans lui, Goose abîme les accents), puis les variables :
   `OLLAMA_CONTEXT_LENGTH=16384`, `OLLAMA_FLASH_ATTENTION=1`, `OLLAMA_KV_CACHE_TYPE=q8_0`, `OLLAMA_KEEP_ALIVE=15m`,
   `OLLAMA_MAX_LOADED_MODELS=2`, `LLAMA_ATTN_ROT_DISABLE=1`, `GOOSE_SHELL`. Ollama est relancé pour les prendre en compte.
7. **Configuration de Goose** (`%APPDATA%\Block\goose\config`) et **fiches de procédure** (`%USERPROFILE%\.agents\skills`),
   copiées depuis `reconstruction\`. Les chemins `C:\Users\<utilisateur>` et le dossier du projet sont remplacés par
   ceux du PC. **Une configuration Goose existante est d'abord sauvegardée** dans `%USERPROFILE%\GooseBackups\`.
8. **Modèles** : `qwen3.5:4b` (principal), `qwen3:8b`, `qwen3:4b-instruct-2507-q4_K_M`, `gemma4:e2b-it-qat`, `nomic-embed-text`.
9. **Raccourci** « oOTA » sur le Bureau, avec le logo.

## Vérifier que tout marche

```powershell
goose --version; ollama --version; ollama list
& ".\assistant.ps1" -Test -Question "Combien de jeux j'ai ?"     # doit choisir la fiche lister-jeux-installes
```
Après une première question, `ollama ps` doit montrer `qwen3.5:4b` à **100 % GPU** (si la carte a 6 Go ou plus).

## Facultatif

- **Entretien automatique chaque soir** (journal des échecs, index des documents, sauvegarde) : tâche planifiée Windows
  qui lance `amelioration\entretien.ps1`.
- **Recherche dans les documents** : `python -I amelioration\connaissances.py index` (les petits fichiers de notes
  contenant des identifiants ou mots de passe sont volontairement ignorés).

## Désinstaller

1. Supprimer le dossier du projet et le raccourci oOTA.
2. `%APPDATA%\Block\goose\config` (configuration Goose) et `%USERPROFILE%\.agents\skills` (fiches).
3. Ollama : « Ajouter ou supprimer des programmes ». Les modèles sont dans `%USERPROFILE%\.ollama\models`.
4. Goose : `%USERPROFILE%\.local\bin\goose.exe`. Lanceur : `%LOCALAPPDATA%\oOTA`.

## Problèmes courants

| Problème | Solution |
|---|---|
| Accents remplacés par « � » | Le lanceur UTF-8 n'est pas utilisé : vérifier `GOOSE_SHELL`, puis ouvrir un nouveau terminal |
| « ollama n'est pas reconnu » | Ouvrir un **nouveau** terminal (le PATH vient d'être modifié) |
| Réponses très lentes | `ollama ps` : si le modèle n'est pas « 100% GPU », mettre à jour le pilote NVIDIA (570+) |
| Un script refuse de se lancer | Lancer avec `powershell -NoProfile -ExecutionPolicy Bypass -File …` |
| Tout se bloque pendant une réponse d'expert | Ollama traite une demande à la fois : ne pas lancer deux questions d'expert ou Goose en même temps |

Historique complet et détails techniques : `JOURNAL_DU_PROJET.md` (section 5 : refaire le projet de zéro).
