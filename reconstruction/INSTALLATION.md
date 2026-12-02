# Installer oOTA

oOTA tourne entièrement sur un PC Windows : aucun abonnement, aucun cloud. L'installation se fait dans le profil
de l'utilisateur, **sans droits d'administrateur**.

## Ce qu'il faut

| | Minimum | Conseillé |
|---|---|---|
| Système | Windows 10 ou 11 (64 bits) | Windows 11 |
| Mémoire vive | 16 Go | 32 Go |
| Carte graphique | aucune (tout tourne sur le processeur, lentement) | NVIDIA 6 Go ou plus, pilote **570 ou plus récent** |
| Disque libre | 25 Go | 70 Go avec les experts 14B |
| Connexion | ~20 Go à télécharger (~40 Go de plus pour les experts 14B) | |

Logiciels installés par le script s'ils manquent : **Python 3.14** (via winget), **Goose 1.58.0**, **Ollama 0.40.16**,
**adb / fastboot** (téléphone Android). Facultatif : **Node.js** (pour tester les pages web créées par oOTA).

## Installation en un clic (conseillée)

1. Télécharger le seul fichier **`Installer-oOTA.cmd`** (page *Releases* du dépôt, ou le fichier à la racine → « Download raw file »).
2. Double-cliquer dessus. Si Windows affiche « Windows a protégé votre ordinateur » : *Informations complémentaires* → *Exécuter quand même*.
3. Attendre la fin (20 min à 1 h). Le fichier :
   - trouve la dernière version sur GitHub et la télécharge (le dépôt est désigné par son numéro, sans compte si le dépôt est public) ;
   - **dépôt privé** : installe l'outil officiel `gh` (empreinte SHA256 vérifiée, sans administrateur) et ouvre la connexion GitHub
     dans le navigateur (il faut un compte invité sur le dépôt) ;
   - copie oOTA dans `Bureau\All projects\Assistant oOTA` ;
   - lance `installer.ps1` (tout ce qui est décrit plus bas), puis note la version installée (`%LOCALAPPDATA%\oOTA\version-github.json`).
4. Double-cliquer sur **oOTA** sur le Bureau.

Si oOTA est déjà installée, relancer `Installer-oOTA.cmd` fait une **mise à jour**.

## Mettre à jour

Dire à oOTA **« mets-toi à jour »** (ou `!maj` ; **« es-tu à jour ? »** vérifie seulement). Elle lance `outils\mettre-a-jour.ps1` :

1. compare sa version à la dernière sur GitHub, et dit ce qui a changé ;
2. télécharge la nouvelle version dans un dossier temporaire neuf ;
3. sauvegarde chaque fichier qui va être remplacé dans `sauvegardes\avant-mise-a-jour-<date>`, ainsi que les fiches et la configuration de Goose ;
4. copie les nouveaux fichiers — rien n'est supprimé, les données personnelles (mémoire, conversations, rapports) ne sont pas touchées ;
5. relance `installer.ps1 -MiseAJour` : chemins adaptés au PC, configuration Goose, fiches, nouveaux modèles ou logiciels
   (Ollama n'est relancé que si un réglage a changé) ;
6. lance `tests\lancer-tests.ps1` : si un test qui passait avant la mise à jour rate après, **tout revient comme avant** ;
7. redémarre oOTA avec la nouvelle version.

Les fiches qu'oOTA a améliorées elle-même sur ce PC sont remplacées par celles du dépôt ; leur ancienne version reste dans la sauvegarde.

## Installation manuelle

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

1. **Vérifie le PC** et s'arrête tout de suite, avec la raison, si oOTA ne peut pas y tourner : Windows 32 bits ou plus ancien
   que Windows 10 1809, processeur ARM sous Windows 10, moins de 8 Go de mémoire, moins de 10 Go libres, scripts interdits par
   l'administrateur (PC d'entreprise ou d'école). Signale ce qui rendra oOTA lente ou incomplète : pas de carte NVIDIA (ou carte AMD),
   pilote NVIDIA ancien, moins de 16 Go de mémoire, processeur ARM sous Windows 11, compte Windows avec accents.
2. **Python** : winget s'il est là, sinon l'installeur officiel de python.org (**signature « Python Software Foundation » vérifiée**).
   Puis les bibliothèques utilisées par oOTA : `pypdf`, `pymupdf` (PDF scannés), `pillow` (photos), `libzim` (Wikipédia hors ligne),
   `numpy`, `sounddevice`, `faster-whisper`, `piper-tts` (voix). Puis la **voix** : les voix françaises Piper `fr_FR-tom-medium` (homme, celle d'oOTA)
   et `fr_FR-siwis-medium` (secours) (**empreintes SHA256 des fichiers officiels vérifiées**) et le modèle d'écoute whisper « small » (~0,5 Go).
   Dans la conversation : **F3** maintenue = parler (le texte s'écrit, Entrée pour l'envoyer), **F4** = voix qui lit les réponses, **F2** = micro toujours ouvert.
3. **Goose** : télécharge la version 1.58.0 depuis GitHub et **compare son empreinte SHA256** à celle publiée ; fichier refusé si elle diffère.
4. **Ollama** : télécharge la version 0.40.16 et **vérifie la signature** « Ollama Inc. » ; installation silencieuse.
5. **adb / fastboot** depuis le site de Google.
6. **Lanceur PowerShell UTF-8** compilé depuis `shell-utf8.cs` (sans lui, Goose abîme les accents), puis les variables :
   `OLLAMA_CONTEXT_LENGTH=16384`, `OLLAMA_FLASH_ATTENTION=1`, `OLLAMA_KV_CACHE_TYPE=q8_0`, `OLLAMA_KEEP_ALIVE=15m`,
   `OLLAMA_MAX_LOADED_MODELS=2`, `LLAMA_ATTN_ROT_DISABLE=1`, `GOOSE_SHELL`. Ollama est relancé pour les prendre en compte.
7. **Configuration de Goose** (`%APPDATA%\Block\goose\config`) et **fiches de procédure** (`%USERPROFILE%\.agents\skills`),
   copiées depuis `reconstruction\`. Les chemins `C:\Users\<utilisateur>` et le dossier du projet sont remplacés par
   ceux du PC. **Une configuration Goose existante est d'abord sauvegardée** dans `%USERPROFILE%\GooseBackups\`.
8. **Modèles** : `qwen3.5:4b`, `qwen3:8b`, `gemma4:e2b-it-qat`, `nomic-embed-text`,
   `paraphrase-multilingual` (carnet des commandes), le 8B compressé `hf.co/unsloth/Qwen3-8B-GGUF:Q3_K_M` ; puis fabrique
   **`qwen3.5:4b-32k`** (le modèle principal d'oOTA, `reconstruction\Modelfile-qwen3.5-4b-32k`) et `qwen3:8b-q3` (copie du 8B compressé : depuis le 23/11/2026, le modèle des réponses courantes, plus rapide car il tient presque entier sur une carte de 6 Go ; aussi l'expert code en mode modification).
   Les chemins `C:\Users\<utilisateur>` des scripts du projet sont aussi adaptés au PC.
   S'il trouve des modèles libres fabriqués avec Heretic (`..\heretic\modeles\Modelfile-*` à côté de leur fichier `.gguf`),
   il les ajoute aussi à Ollama (voir « Modèles libres » plus bas) ; sinon oOTA garde les modèles d'origine.
9. **Raccourci** « oOTA » sur le Bureau, avec le logo.

## Essayer l'installation sur un Windows neuf (Bac à sable Windows)

Pour vérifier qu'oOTA s'installe chez quelqu'un d'autre, sans risque pour son propre PC (Windows 10/11 Pro, ~35 Go libres) :

1. Une fois, en administrateur : `Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All`, puis redémarrer.
2. `powershell -NoProfile -ExecutionPolicy Bypass -File tests\bac-a-sable\preparer-essai.ps1` : ouvre un Windows vierge (sans winget,
   sans Python, sans carte NVIDIA, effacé à la fermeture) qui lance tout seul le vrai `Installer-oOTA.cmd`, puis les tests d'oOTA
   et deux vraies questions. Il installe la version **publiée** sur GitHub.
3. `... preparer-essai.ps1 -Bilan` : résumé des résultats (dans `%LOCALAPPDATA%\oOTA\essai-bac-a-sable\resultat`).

## Vérifier que tout marche

```powershell
goose --version; ollama --version; ollama list
& ".\assistant.ps1" -Test -Question "Combien de jeux j'ai ?"     # doit choisir la fiche lister-jeux-installes
```
Après une première question, `ollama ps` doit montrer `qwen3.5:4b` à **100 % GPU** (si la carte a 6 Go ou plus).

## Modèles libres (Heretic), facultatif

Les modèles d'origine refusent ou contournent beaucoup de demandes pourtant légitimes : recherches sur Internet un peu
sensibles, savoir-faire pratique (« j'ai oublié le code de mon cadenas »), histoires sans filtre. oOTA peut utiliser à la place
des **modèles libres**. Ce sont les mêmes modèles, passés par [Heretic](https://github.com/p-e-w/heretic), un outil qui
retire les refus en changeant le moins possible le modèle.

Exemple, le 4B : 3 % de refus au test de Heretic au lieu de 99 %.

Sur le PC de développement :
- `qwen3.5-4b-libre-32k` est le modèle rapide d'oOTA quand il est installé ;
- `!libre <demande>` fait répondre directement le modèle libre ;
- quand un modèle refuse, esquive ou fait la morale, la demande est redonnée au modèle libre.

Sans modèle libre, rien ne casse : oOTA prend les modèles d'origine.

**Le 8B libre** (`qwen3-8b-libre`, depuis le 02/12/2026) remplace `qwen3:8b-q3` pour les réponses courantes et les recherches sur
Internet quand il est installé. Avec une carte de 6 Go, Heretic ne peut pas traiter un 8B lui-même. On prend donc un Qwen3-8B déjà
passé par Heretic, publié avec ses mesures (`saidutta69/Qwen3-8B-heretic` : 10 refus sur 100 au lieu de 100) :
`heretic-outils\installer-8b-libre.ps1` le télécharge, vérifie son empreinte, le compresse comme le 8B d'origine et l'ajoute à Ollama.
Sur un banc à l'aveugle de 19 demandes, il refusait ou esquivait 1 demande légitime sur 12 au lieu de 3, pour une qualité égale.

Pour fabriquer un modèle soi-même (carte NVIDIA de 6 Go : modèles d'environ 4B, compressés en 4 bits ; compter une nuit par modèle) :
1. `git clone https://github.com/p-e-w/heretic` **à côté** du dossier d'oOTA, puis copier dedans les scripts de `heretic-outils\`.
2. Dans ce dossier, créer son environnement : `uv venv --python 3.12`, puis PyTorch pour CUDA
   (`uv pip install --no-config torch --index-url https://download.pytorch.org/whl/cu126`), puis `uv pip install --no-config --no-sources -e .`.
   Vérifier `torch.cuda.is_available()` = True ; « No GPU detected » doit être corrigé avant d'aller plus loin.
3. `.\lancer-heretic.ps1 -Modele "Qwen/Qwen3.5-4B" -Nuit` : il télécharge le modèle, fait tous les essais, puis `choisir-essai.py`
   garde le meilleur compromis (au plus 10 % de refus, modèle le moins abîmé).
4. `.\convertir-pour-ollama.ps1 -Dossier modeles\Qwen3.5-4B-heretic -Nom qwen3.5-4b-libre -Modelfile modeles\Modelfile-qwen3.5-4b-libre`
   (il faut aussi llama.cpp dans `..\outils-llama.cpp` : voir les pièges notés en tête du script), puis relancer `installer.ps1`.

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
| L'installation s'est arrêtée ou a raté une étape | Lire (ou envoyer) le journal : `%LOCALAPPDATA%\oOTA\installation-telechargement.log` (téléchargement) et `%LOCALAPPDATA%\oOTA\installation.log` (installation). Relancer `Installer-oOTA.cmd` : ce qui est déjà installé est gardé |
| « ARRÊT : oOTA ne peut pas être installée sur ce PC » | La raison est donnée juste au-dessus (Windows trop ancien ou 32 bits, mémoire, place, PC verrouillé par l'administrateur) |
| « PRIVÉ : le dépôt d'oOTA est privé » pendant une mise à jour | Être invité sur le dépôt, puis une fois `gh auth login` (ou relancer `Installer-oOTA.cmd`) |
| « ANNULÉ : la nouvelle version casse … test(s) » | Rien n'a changé (retour automatique). Réessayer plus tard, quand une version corrigée sera publiée |

Historique complet et détails techniques : `JOURNAL_DU_PROJET.md` (section 5 : refaire le projet de zéro).
