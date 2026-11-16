- Les pages du Bureau ont été renommées entre-temps (« Jeu du serpent (oOTA).html » = version 17 h 09, « SerpentVite.html ») : la liste « où est… » cherche maintenant tout `.html` du Bureau dont le nom contient oota, serpent, snake ou jeu ; `oota_realisations.md` corrigé.
- `SerpentVite.html` (18 h 52) : fait par oOTA via Goose (session `oota_20261112_184017`, fiche `creer-page-web`) pour « augmente la vitesse du serpent » ; page réécrite entièrement (pas une modification du jeu existant), test ok ; ajouté à `oota_realisations.md`.
# Journal du projet « oOTA » : IA locale multi-agents

> Ce document garde la trace de tout ce qui a été fait, et explique **comment refaire le projet de zéro** sur un autre PC.
> Il est **mis à jour à chaque nouvelle étape** (voir la section « Journal », complétée au fil du temps).
>
> Propriétaire : l'utilisateur · Début du projet : 09/11/2026 · Dernière mise à jour : 16/11/2026 (11 h : commandes imbriquées de Goose réparées, journal + copie avant chaque commande de Goose, usage des fiches, échecs → banc, voix hors ligne, 3 pertes de sujet / erreurs corrigées ; 4 h 30 : oOTA a installé oOTA-v2 elle-même, 4B à 32 768 tokens, outils lancer_en_fond / tester_page / php_extensions, preuve de fin avec la raison exacte ; nuit : tâche en cours, suite automatique, garde-fous Ollama ; icônes visibles : oOTA s'ouvre dans Windows Terminal ; 13 h 20 : commande « oota » dans le terminal, nom toujours écrit « oOTA » ; 11 h 30 : santé du disque (outil sante_disque + fiche), descriptions des fiches 8 500 → 3 400 caractères, essai du contexte 32 768 retiré ; 10 h 50 : corbeille par script à part + vérification du lanceur, réglages Qwen mesurés et pas adoptés ; 4 h : troisième passe open source — Hermes Agent : oOTA propose ses fiches ; chiffres inventés détectés ; démarrage et tâches planifiées justes ; 4B à 32 768 tokens ; 3 h : tous les points « À reprendre après la pause » : brouillon de Goose caché, départ de Goose 11 230 → 8 850 tokens, vrais outils pc__, corbeille, compliments, installation de projets, Goose 10/14 → 11/14 puis corrigé ; 0 h 20 : logo « pirate » essayé puis abandonné, logo inchangé ; 14/11, 19 h : idées 34 à 37 intégrées, outil mesurer_fichiers, outils 26/26 ; 17 h 30 : tests réels finis, oOTA ne s'invente plus de travail, Goose relancé une seule fois ; 16 h : les 10 projets installés, essayés avec le 4B puis désinstallés ; 8 h : savoir de 10 projets open source intégré, Goose 10/14 → 12/14 ; 13/11, 21 h 45 : oOTA sait à qui est une chose, son jeu ou celui de l'utilisateur ; 21 h 15 : plus de promesses sans action, plus de « tu as confiance en moi ? » ; 19 h 15 : questions sur ce qu'oOTA a fait sans enquête Goose, correcteur qui n'ajoute plus rien ; 18 h 50 : oOTA garde le sujet de la conversation, n'invente plus ce qu'elle a fait ; 17 h 00 : oOTA répond plus vite, PR GitHub ; 14 h 50 : 8B compressé mesuré pour les questions, pas adopté ; 12 h 15 : équipe de code 8B compressé + phi4, Ollama se débloque seul ; suppression du jeu JDR)

---

## Sommaire
1. [Le projet en bref](#1-le-projet-en-bref)
2. [Matériel utilisé](#2-matériel-utilisé)
3. [Ce qui est installé (inventaire)](#3-ce-qui-est-installé-inventaire)
4. [Architecture : qui fait quoi](#4-architecture--qui-fait-quoi)
5. [Refaire le projet de zéro (guide pas à pas)](#5-refaire-le-projet-de-zéro-guide-pas-à-pas)
6. [Problèmes rencontrés et solutions](#6-problèmes-rencontrés-et-solutions)
7. [Journal chronologique](#7-journal-chronologique)
8. [À venir / idées](#8-à-venir--idées)
9. [Règle de mise à jour de ce journal](#9-règle-de-mise-à-jour-de-ce-journal)

---

## 1. Le projet en bref

**oOTA** est une « super IA » **100 % locale, gratuite, sans abonnement**, qui tourne sur le PC. On lui pose une question, et elle **choisit seule** quelle IA doit répondre :

| Type de demande | Qui répond |
|---|---|
| Question simple, calcul, traduction | Réponse directe (Qwen 3.5) |
| Actualité, météo, prix | Recherche Internet + Qwen 3.5 |
| Conseil, choix, plan, explication importante | **Conseil d'IA** : Qwen + Gemma débattent, un juge fusionne |
| Action sur le PC (fichiers, commandes, téléphone, installation) | **Goose** (agent qui exécute des commandes) |
| Mission : bug à analyser, code à écrire, étude technique détaillée (`!equipe`) | **L'équipe** dirigée par oOTA : 5 modèles 14B travaillent un par un, se critiquent, oOTA fait la synthèse |

Les IA tournent avec **Ollama** (le moteur qui fait tourner les modèles), et **Goose** est l'agent qui agit sur l'ordinateur.

---

## 2. Matériel utilisé

| Élément | Valeur |
|---|---|
| Système | Windows 11 Pro 23H2 (build 22631) |
| Processeur | Intel Core i7 (6 cœurs / 12 threads) |
| RAM | 32 Go |
| Carte graphique | NVIDIA 6 Go, **6 Go** de mémoire graphique (Pascal, compute 6.1), pilote 573.71 |
| Shell | Windows PowerShell 5.1 |

> La carte graphique Pascal fonctionne avec Ollama à condition d'avoir le **pilote NVIDIA 570 ou plus récent**.
> Avec 6 Go, **un seul modèle tient sur la carte graphique** : le second agent tourne donc sur le processeur et la RAM.

---

## 3. Ce qui est installé (inventaire)

### Logiciels (tous côté utilisateur, **sans droits administrateur**)

| Logiciel | Version | Emplacement | Source officielle |
|---|---|---|---|
| Goose (CLI) | 1.58.0 | `C:\Users\<utilisateur>\.local\bin\goose.exe` | https://github.com/aaif-goose/goose/releases |
| Ollama | 0.40.16 | `C:\Users\<utilisateur>\AppData\Local\Programs\Ollama` | https://github.com/ollama/ollama/releases |
| Android Platform Tools (adb, fastboot) | 37.0.1 | `C:\Users\<utilisateur>\AppData\Local\Android\platform-tools` | https://dl.google.com/android/repository/platform-tools-latest-windows.zip |

### Modèles d'IA (stockés dans `C:\Users\<utilisateur>\.ollama\models`)

| Modèle | Taille | Rôle | Placement | Vitesse mesurée |
|---|---|---|---|---|
| `qwen3.5:4b` | 3,3 Go | Base de la variante ci-dessous ; Goose lancé à la main (`lancer.ps1`) | 100 % carte graphique | ~22 tokens/s |
| `qwen3.5:4b-32k` | 3,7 Go (mêmes poids) | **Modèle principal d'oOTA depuis le 16/11** : aiguilleur, juge, Goose. Variante `PARAMETER num_ctx 32768` (`reconstruction\Modelfile-qwen3.5-4b-32k`), car Goose ignore `num_ctx` | 100 % carte graphique, contexte 32 768 | ~26 tokens/s |
| `gemma4:e2b-it-qat` | 4,3 Go | Agent Gemma du conseil (Google, autre famille) | 100 % processeur | plus lent, en parallèle |
| `qwen3:8b` | 5,2 Go | Missions complexes, juge « expert » | 64 % carte graphique / 36 % processeur | ~6 tokens/s |
| `qwen3:4b-instruct-2507-q4_K_M` | 2,5 Go | Ancien modèle principal, agent de secours | 100 % carte graphique | ~27 tokens/s |
| `nomic-embed-text` | 274 Mo | Index de la base de connaissances + mémoire de l'équipe (vecteurs) | 100 % carte graphique | ~6 à 15 passages/s |
| `qwen3:14b` | 8,6 Go | Équipe : cerveau d'oOTA (plan, comparaison, synthèse) + remplaçant de phi4 ; **expert « explication »** d'oOTA | 41 % GPU / 59 % CPU (10,2 Go chargé) | ~3,2 à 3,7 tokens/s |
| `deepseek-r1:14b` | 8,4 Go | Équipe : agent Raisonnement (réflexion gardée dans le journal ; réfléchit même avec `think:false`) ; **expert « maths »** d'oOTA | 43 % GPU / 57 % CPU | ~3,3 à 3,5 tokens/s |
| `phi4:14b` | 8,4 Go | Équipe : agent Technique (marche depuis le 11/11 grâce à `LLAMA_ATTN_ROT_DISABLE=1`, problème n°26, toujours nécessaire en 0.40.16 ; remplaçant prévu : qwen3:14b) ; **expert « code »** d'oOTA (2/2 codes testés réussis) | 41 % GPU / 59 % CPU (10,2 Go chargé) | ~3,6 à 3,9 tokens/s |
| `gemma4:12b` | 7,5 Go | **Expert « rédaction »** d'oOTA ; n'est plus dans l'équipe depuis le 11/11 (rôle Documents retiré) | inconnu (Ollama annonce une taille fausse, problème n°29) | ~4,2 tokens/s |
| ~~`llama2:13b`~~ | — | **Supprimé le 12/11/2026** (2023, faible en français) ; agent Critique de l'équipe = `gemma4:12b` | — | — |

Bibliothèque Python : `pypdf` 7.0.1 (`python -m pip install --user pypdf`), pour lire les PDF lors de l'indexation. Python 3.14 est déjà installé dans `C:\Python314`.

### Variables d'environnement utilisateur

| Variable | Valeur | Pourquoi |
|---|---|---|
| `OLLAMA_CONTEXT_LENGTH` | `16384` | Taille de la mémoire de conversation (16 000 tokens) |
| `OLLAMA_FLASH_ATTENTION` | `1` | Divise par 2 la mémoire du contexte : le modèle tient entièrement dans les 6 Go |
| `OLLAMA_KV_CACHE_TYPE` | `q8_0` | Idem (cache compressé en 8 bits) |
| `OLLAMA_KEEP_ALIVE` | `15m` | Garde le modèle chargé 15 min, ce qui évite 20 à 70 s de rechargement |
| `OLLAMA_MAX_LOADED_MODELS` | `2` | Permet 2 modèles en même temps (un sur la carte graphique, un sur le processeur) |
| `GOOSE_SHELL` | `%LOCALAPPDATA%\oOTA\shell\powershell.exe` (depuis le 11/11 ; avant : `powershell`) | Goose utilise PowerShell au lieu de cmd.exe, via un lanceur qui passe la sortie en UTF-8 (`shell-utf8.cs`) |
| `LLAMA_ATTN_ROT_DISABLE` | `1` | Désactive la « rotation » du cache q8_0 dans llama-server : sans ça, `phi4:14b` plante au chargement (problème n°26). Aucun effet mesuré sur la vitesse des autres modèles |

### Place occupée sur le disque C: (mesurée le 11/11/2026)

| Élément | Emplacement | Taille |
|---|---|---|
| Modèles d'IA (10 modèles) | `C:\Users\<utilisateur>\.ollama` | 54,4 Go |
| Programme Ollama | `C:\Users\<utilisateur>\AppData\Local\Programs\Ollama` | 3,1 Go |
| Mise à jour d'Ollama (installée le 11/11, 0.40.16) + journaux | `C:\Users\<utilisateur>\AppData\Local\Ollama` | 1,7 Go |
| Goose | `C:\Users\<utilisateur>\.local\bin\goose.exe` | 0,16 Go |
| `pypdf` | `C:\Users\<utilisateur>\AppData\Roaming\Python` | 0,04 Go |
| Platform Tools (adb) | `C:\Users\<utilisateur>\AppData\Local\Android\platform-tools` | 0,02 Go |
| Config Goose, index des connaissances, fiches, sauvegardes, dossier `Assistant oOTA` | (voir plus bas) | < 0,03 Go |
| **Total** | | **≈ 59,4 Go** |

Il restait 34,6 Go de libre sur C:. Python 3.14 n'est pas compté, car il était déjà installé avant le projet. Pour refaire la mesure, utilise `ollama list` pour les modèles, et `(Get-ChildItem <dossier> -Recurse -Force -File | Measure-Object Length -Sum).Sum / 1GB` pour chaque dossier.

**PATH utilisateur** : ajout de `C:\Users\<utilisateur>\.local\bin`, `C:\Users\<utilisateur>\AppData\Local\Android\platform-tools` et `C:\Users\<utilisateur>\AppData\Local\Programs\Ollama` (ce dernier ajouté par Ollama lui-même).

### Fichiers du projet

```
C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\
├── assistant.ps1            ← oOTA (l'aiguilleur / super IA, chef d'orchestre de l'équipe)
├── assistant.ps1.bak        ← copie d'avant l'équipe (11/11/2026) ; assistant.ps1.avant-plan.bak = d'avant le plan d'améliorations
├── orthographe.cs           ← correcteur d'orthographe de Windows (fr-FR) : décide s'il faut corriger la demande
├── experts.json             ← quel modèle répond seul selon le sujet (code, maths, rédaction, explication)
├── outils.json              ← outils sûrs qu'oOTA lance lui-même (réglages, jeux, installation, veille, taille, documents, ouvrir, chercher sur le PC)
├── outils\                  ← carte-machine.ps1 (carte du PC, lecture seule) + trouver-sur-pc.ps1 (chercher / ouvrir depuis la carte) + localiser.ps1 (OÙ est quelque chose : carnet, disque, Internet ; retient) + verifier-code.ps1 (syntaxe d'un .ps1/.py/.js/.json/.html, sans l'exécuter)
├── connaissances\           ← carte_machine.md / .json, index_disque.txt (générés, propres à ce PC : pas copiés dans reconstruction\) + lieux.json (carnet des lieux d'oOTA) + fiches-proposees\ (fiches proposées par oOTA après ses tâches réussies, decisions.log ; vérifiées par Claude, idée n°40)
├── PLAN_NUIT.md             ← plan de travail de la nuit du 11 au 12/11/2026 (RAPPORT_NUIT.md = son compte rendu)
├── PLAN_AMELIORATIONS.md    ← plan du 11/11/2026 (exécuté)
├── IDEES_AMELIORATIONS.md   ← 32 idées (Internet, puis lecture du code open source), une par jour (« NOTE » → prochaine idée)
├── SAVOIR_OPEN_SOURCE.md    ← ce qui a été appris en lisant le code de 10 projets d'IA locale (Qwen-Agent, Goose, Aider…) et intégré
├── Anciens raccourcis\      ← raccourcis rangés le 11/11/2026
├── conseil.ps1              ← le conseil d'IA multi-agents (mode rapide)
├── Équipe IA.lnk            ← démarre l'équipe + l'interface web (equipe\demarrer.ps1)
├── equipe\                  ← l'équipe d'IA dirigée par oOTA (voir equipe\LISEZ-MOI.md)
│   ├── oota_equipe.py       (moteur : plan, agents un par un, désaccords, critique, synthèse ; ligne de commande)
│   ├── ressources.py        (RAM, VRAM, CPU, chargement / déchargement des modèles)
│   ├── memoire.py           (mémoire commune SQLite + recherche par le sens)
│   ├── interface.py/.html   (interface web http://127.0.0.1:8765)
│   ├── roles.json           (rôles, modèles, réglages ; profils complet et léger)
│   ├── tests_equipe.py      (tests de collaboration, rapport dans amelioration\rapports\)
│   ├── bac_a_sable.py       (exécute le code Python de l'équipe : python -I, 30 s max, tests comptés)
│   ├── tester_code.py       (teste le code de l'expert : Python dans le bac à sable, page web avec tester_web.js)
│   ├── tester_web.js        (Node : ouvre une page HTML/JS dans un faux navigateur — syntaxe, \" , chargement, partie finie toute seule, touches)
│   ├── bac_a_sable\         (un dossier par mission et par essai)
│   ├── installer_modeles.ps1 (téléchargement des modèles un par un)
│   ├── demarrer.ps1 / arreter.ps1
│   ├── memoire\equipe.db    (mémoire commune) + etat.json (mission en cours)
│   ├── missions_logs\       (une mission = un fichier .md)
│   └── journaux\            (journal des installations)
├── oota_identite.md         ← qui est oOTA + description du projet (lue par tous les modèles)
├── oota_realisations.md     ← ce qu'oOTA a fait elle-même (pour savoir qu'un compliment s'adresse à elle)
├── lancer.ps1               ← lanceur de Goose (précharge le modèle)
├── LISEZ-MOI.md             ← guide d'utilisation
├── MISSION_EQUIPE_IA.md     ← cahier des charges de l'équipe d'IA dirigée par oOTA (à venir)
├── JOURNAL_DU_PROJET.md     ← ce fichier
├── conseil_logs\            ← chaque débat du conseil, tour par tour
├── amelioration\            ← système d'amélioration continue
│   ├── commun.ps1           (lecture des sessions Goose, détection des échecs)
│   ├── journal-echecs.ps1   (rapport des échecs des 7 derniers jours)
│   ├── banc-essai.ps1/.json (banc d'essai : aiguillage oOTA + outils d'oOTA + tâches Goose)
│   ├── juge-banc.ps1 + juge-jeu.json (banc du juge : 51 réponses justes / fausses / hors sujet)
│   ├── connaissances.py     (base de connaissances : index, recherche hybride sens + mots exacts, serveur MCP « documents »)
│   ├── banc-documents.py    (banc de la recherche dans les documents ; questions dans donnees\banc-documents.json)
│   ├── sauvegarde.ps1       (zip de la config/fiches/scripts, restauration)
│   ├── entretien.ps1        (journal + index + sauvegarde, en une fois)
│   ├── donnees\             (conversations analysées, réponses d'oOTA, derniers résultats du banc)
│   └── rapports\            (journal-<date>.md, banc-<date>.md, historiques .csv, entretien.log)
├── reconstruction\          ← COPIE de toute la config pour refaire le projet
│   ├── goose-config\        (config.yaml, .goosehints, permission.yaml)
│   └── fiches\              (toutes les fiches de procédure + scripts)
└── *.lnk                    ← 7 raccourcis (oOTA, Équipe IA, Entretien, Banc, Journal des échecs, Rapports, Fiches)

C:\Users\<utilisateur>\Desktop\oOTA.lnk                    ← raccourci principal sur le Bureau
C:\Users\<utilisateur>\AppData\Roaming\Block\goose\config\ ← configuration de Goose
C:\Users\<utilisateur>\.agents\skills\                     ← fiches de procédure (« ce que l'IA a appris »)
C:\Users\<utilisateur>\GooseBackups\config-20261110\       ← sauvegarde de l'ancienne config de Goose
C:\Users\<utilisateur>\GooseBackups\auto\                  ← sauvegardes .zip automatiques (30 dernières)
C:\Users\<utilisateur>\AppData\Local\GooseConnaissances\   ← index de la base de connaissances (reconstructible)
```

### Fiches de procédure (ce que l'IA a « appris »)

| Fiche | Rôle |
|---|---|
| `recherche-web` | Recherche DuckDuckGo et lecture de pages (`recherche.ps1`, et `mcp-web.ps1` pour l'extension Internet de Goose) |
| `diagnostic-securite-windows` | Recherche de cryptominer et de processus suspects, Defender (lecture seule) |
| `installer-logiciel-verifie` | Installer depuis la source officielle en vérifiant l'empreinte SHA256 |
| `android-adb-diagnostic` | Téléphone Android en USB : infos, batterie, stockage, sauvegarde |
| `trier-dossier-doublons` | Ranger un dossier par type, trouver les doublons (avec sauvegarde) |
| `lister-jeux-installes` | Compter et lister les jeux (Steam, Epic, Xbox) avec `jeux.ps1` |
| `conseil-ia` | Lancer le conseil multi-agents depuis Goose |
| `mise-en-veille` | Désactiver, réactiver ou vérifier la mise en veille (`veille.ps1`, ajouté le 11/11) |
| `parametres-windows` | Réglages Windows via `parametres.ps1` |
| `chercher-documents` | Retrouver un document par le sens (outil `chercher_documents`) |
| `equipe-ia` | Lancer une mission de l'équipe (dans sa propre fenêtre) ou consulter sa mémoire commune |
| `installer-modele-ollama` | Télécharger un modèle Ollama (nom et espace disque vérifiés, `installer_modeles.ps1`), puis le tester (`--tester-modele`) |
| `taille-projet-ia` | Mesurer la place que prend le projet sur le disque C: (modèles, Ollama, Goose…) (`taille.ps1`, ajouté le 11/11) |
| `connaitre-ma-machine` | Répondre sur le PC (logiciels par catégorie, matériel, dossiers, démarrage, applis par défaut) à partir de la carte du PC (`outils\trouver-sur-pc.ps1`, ajouté la nuit du 11/11) |
| `ouvrir-programme-ou-parametre` | Ouvrir un programme, un dossier, une page `ms-settings:` ou un panneau trouvé dans la carte (`trouver-sur-pc.ps1 -Ouvrir`, ajouté la nuit du 11/11) |
| `localiser` | Trouver OÙ est un dossier, un fichier, un projet, un programme ou un site, et y aller (`outils\localiser.ps1` : carnet des lieux, index Windows, index du disque, carte du PC, Internet ; retient le résultat). Ajoutée le 13/11 |
| `verifier-code` | Vérifier la syntaxe d'un script ou d'un fichier de code (.ps1, .py, .js, .json, .html) sans l'exécuter (`outils\verifier-code.ps1`, outil `verifier_code` d'oOTA). Ajoutée le 14/11 |
| `creer-page-web` | Créer ou réparer une page web / un petit jeu HTML : écrire sans `\"`, tester avec `equipe\tester_web.js`, ouvrir (ajouté le 12/11) |
| `installer-un-projet` | Installer et faire marcher un projet de code (dépôt GitHub ou dossier : Symfony/PHP, Node, Python) : repérage avec `outils\inspecter-projet.ps1` (outil `pc__inspecter_projet`), installation, lancement, vérification de la page. Ajoutée le 15/11 |
| `sante-disque` | Santé du disque / SSD avec verdict calculé : état, erreurs, place libre ; température et usure avec la permission admin (`outils\sante-disque.ps1`, outil `sante_disque`, 15/11) |

**Outils réels pour Goose (15/11/2026)** : extension MCP `pc` (`outils\mcp-pc.ps1`) : `pc__localiser`, `pc__mesurer_fichiers`, `pc__inspecter_projet`, et depuis le 16/11 `pc__lancer_en_fond` (serveur qui reste allumé, vérifié), `pc__tester_page` (code HTTP + vrai message d'erreur), `pc__php_extensions` (extensions PHP sans droits admin). Les fiches de Claude (`~\.claude\skills`) sont masquées pour Goose par des « écrans » dans `%APPDATA%\Block\goose\config\skills` (`outils\masquer-fiches-claude.ps1`, relancé par l'entretien du soir).

---

## 4. Architecture : qui fait quoi

```
                         ┌──────────────────────────────┐
   Toi ───question────▶  │  oOTA (assistant.ps1)         │
                         │  Aiguilleur : qwen3.5:4b      │
                         │  → simple / recent /          │
                         │    important / action + fiche │
                         └──────────────┬───────────────┘
        ┌───────────────┬───────────────┼────────────────────────┐
        ▼               ▼               ▼                        ▼
  Réponse directe  Recherche web   CONSEIL (conseil.ps1)     GOOSE (agent)
   qwen3.5 (GPU)   recherche.ps1   Tour 1 en parallèle :     goose run --model …
                   + qwen3.5       • Qwen 3.5 (GPU)          + fiche imposée
                                   • Gemma 4 (CPU)           extensions : developer,
                                   Tour 2 : débat croisé     internet, memory, todo
                                   Juge : qwen3.5 / qwen3:8b (+ computercontroller
                                                              pour Word/PDF/Excel)
                         └─────────────── Ollama (localhost:11434) ───────────────┘
```

**Depuis le 11/11/2026 (plan d'améliorations)** : tri en 3 temps (mots-clés sûrs → correction seulement s'il y a des fautes → aiguilleur IA en cas de doute). Nouveau type **expert** : UNE seule IA selon le sujet (`experts.json`). Le conseil ne part que pour un vrai choix personnel. Les actions qui ont un **outil** dans `outils.json` sont lancées par oOTA lui-même (appel d'outils d'Ollama, qwen3.5:4b choisit les paramètres) ; si l'outil échoue, Goose prend le relais avec la fiche.

**Type « mission »** (SEULEMENT avec `!equipe`) : `assistant.ps1` appelle `python -I equipe\oota_equipe.py --mission "…"`.
```
souvenirs (equipe.db) → PLAN (qwen3:14b) → agents UN PAR UN, chacun lit les précédents :
  (les passages des documents, connaissances.py, sont donnés directement au cerveau ; 1 à 3 agents UTILES seulement)
  Raisonnement (deepseek-r1:14b) · Technique (phi4:14b) · Goose (lecture seule)
→ BAC À SABLE : le code Python est exécuté (30 s), un test raté → l'agent Technique corrige (3 fois max)
→ comparaison (accords / désaccords) → vérification : maintenir ou corriger (2 tours max)
→ critique croisée (llama2:13b, seulement si ≥ 2 avis ou du code) → correction du travail technique (retestée) → SYNTHÈSE (qwen3:14b) → equipe.db + missions_logs\
Avant chaque appel : les autres modèles sont déchargés (keep_alive 0), RAM / VRAM / CPU mesurés.
Interface web : equipe\interface.py → http://127.0.0.1:8765 (onglets discussion, mission, analyses, désaccords, synthèse, mémoire, réglages)
```

---

## 5. Refaire le projet de zéro (guide pas à pas)

> **Le plus simple : `installer.ps1`** fait toutes ces étapes tout seul (voir `INSTALLATION.md`). Le détail ci-dessous sert à comprendre ou à dépanner.
>
> Toutes les commandes se tapent dans **Windows PowerShell** (pas besoin d'administrateur).
> Si le nom d'utilisateur n'est pas `<utilisateur>`, remplace `C:\Users\<utilisateur>` par le bon chemin dans les fichiers de config et les fiches.
> ⚠ PowerShell 5.1 : ajoute toujours cette ligne avant un téléchargement, sinon la connexion est coupée :
> `[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12`

### Étape 0 : prérequis
- Pilote NVIDIA **570 ou plus récent** (vérifier : `nvidia-smi`).
- ~25 Go d'espace disque libre (modèles + logiciels).
- Désactiver la mise en veille pendant les gros téléchargements, ou rester devant le PC (voir problème n°7).

### Étape 1 : installer Goose
```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$d = "$env:TEMP\goose_dl"; New-Item -ItemType Directory -Force $d | Out-Null
Invoke-WebRequest 'https://github.com/aaif-goose/goose/releases/download/v1.58.0/goose-x86_64-pc-windows-msvc.zip' -OutFile "$d\goose.zip" -UseBasicParsing
(Get-FileHash "$d\goose.zip").Hash   # comparer avec le "digest" publié sur la page GitHub de la release
Expand-Archive "$d\goose.zip" "$d\x" -Force
New-Item -ItemType Directory -Force "$env:USERPROFILE\.local\bin" | Out-Null
Copy-Item "$d\x\goose-package\goose.exe" "$env:USERPROFILE\.local\bin\goose.exe"
```

### Étape 2 : installer Ollama
```powershell
curl.exe -L -C - -o "$env:TEMP\OllamaSetup.exe" https://github.com/ollama/ollama/releases/download/v0.40.16/OllamaSetup.exe
Get-AuthenticodeSignature "$env:TEMP\OllamaSetup.exe"   # doit être "Valid" + "Ollama Inc."
Start-Process "$env:TEMP\OllamaSetup.exe" -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART'
```
(Ne pas utiliser `-Wait` : l'installeur lance Ollama à la fin et l'attente ne finirait jamais.)

### Étape 3 : installer adb / fastboot
```powershell
Invoke-WebRequest 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile "$env:TEMP\pt.zip" -UseBasicParsing
Expand-Archive "$env:TEMP\pt.zip" "$env:LOCALAPPDATA\Android"
```

### Étape 4 : variables d'environnement et PATH (utilisateur)
```powershell
# Lanceur PowerShell UTF-8 pour Goose (sinon les accents deviennent « � ») : compilé depuis Assistant oOTA\shell-utf8.cs
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\oOTA\shell" | Out-Null
Add-Type -TypeDefinition ([IO.File]::ReadAllText("$env:USERPROFILE\Desktop\All projects\Assistant oOTA\shell-utf8.cs")) -OutputAssembly "$env:LOCALAPPDATA\oOTA\shell\powershell.exe" -OutputType ConsoleApplication
$v = @{ OLLAMA_CONTEXT_LENGTH='16384'; OLLAMA_FLASH_ATTENTION='1'; OLLAMA_KV_CACHE_TYPE='q8_0'; OLLAMA_KEEP_ALIVE='15m'; OLLAMA_MAX_LOADED_MODELS='2'; GOOSE_SHELL="$env:LOCALAPPDATA\oOTA\shell\powershell.exe"; LLAMA_ATTN_ROT_DISABLE='1' }
foreach ($k in $v.Keys) { [Environment]::SetEnvironmentVariable($k, $v[$k], 'User') }
$p = [Environment]::GetEnvironmentVariable('Path','User')
[Environment]::SetEnvironmentVariable('Path', "$p;$env:USERPROFILE\.local\bin;$env:LOCALAPPDATA\Android\platform-tools", 'User')
```
Puis **fermer et relancer Ollama** (icône dans la barre des tâches > Quit, puis le relancer) et ouvrir un **nouveau** terminal.

### Étape 5 : télécharger les modèles
```powershell
ollama pull qwen3.5:4b
ollama create qwen3.5:4b-32k -f "Assistant oOTA\reconstruction\Modelfile-qwen3.5-4b-32k"   # 16/11 : la variante 32 768 tokens utilisée par oOTA
ollama pull gemma4:e2b-it-qat
ollama pull qwen3:8b
ollama pull qwen3:4b-instruct-2507-q4_K_M
ollama pull nomic-embed-text
```
Modèles de l'équipe (≈ 40 Go, voir étape 7 bis) : `qwen3:14b`, `deepseek-r1:14b`, `phi4:14b`, `gemma4:12b`, `llama2:13b`.

### Étape 6 : remettre la configuration et les fiches
Depuis le dossier `reconstruction\` de ce projet :
```powershell
$r = '<chemin du projet>\Assistant oOTA\reconstruction'
New-Item -ItemType Directory -Force "$env:APPDATA\Block\goose\config", "$env:USERPROFILE\.agents\skills" | Out-Null
Copy-Item "$r\goose-config\*" "$env:APPDATA\Block\goose\config\" -Force
Copy-Item "$r\goose-config\.goosehints" "$env:APPDATA\Block\goose\config\" -Force
Copy-Item "$r\fiches\*" "$env:USERPROFILE\.agents\skills\" -Recurse -Force
# 15/11/2026 : Goose lit aussi les fiches de Claude (~\.claude\skills) : on les masque pour lui (≈ 2 000 tokens de moins par demande)
powershell -NoProfile -ExecutionPolicy Bypass -File "$r\outils\masquer-fiches-claude.ps1"
```
`config.yaml` contient l'extension `pc` (outils\mcp-pc.ps1 : localiser, mesurer_fichiers, inspecter_projet, lancer_en_fond, tester_page, php_extensions) : vérifier que son chemin correspond au dossier du projet.

### Étape 7 : copier les scripts et créer le raccourci oOTA
Copier `assistant.ps1`, `conseil.ps1`, `oota_identite.md`, `oota_realisations.md`, `lancer.ps1`, `orthographe.cs`, `experts.json` et `outils.json` dans un dossier (le correcteur `orthographe.cs` est compilé tout seul au 1er lancement dans `%LOCALAPPDATA%\oOTA\orthographe.dll`) (par exemple `Assistant oOTA`), puis :
```powershell
$ws = New-Object -ComObject WScript.Shell; $l = $ws.CreateShortcut("$env:USERPROFILE\Desktop\oOTA.lnk")
$l.TargetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\wt.exe"   # Windows Terminal : sinon pas d'émojis
$l.Arguments = '-w new powershell.exe -NoLogo -NoExit -NoProfile -ExecutionPolicy Bypass -File "<chemin>\Assistant oOTA\assistant.ps1"'
$l.IconLocation = "<chemin>\Assistant oOTA\image\logo-oota.ico,0"
$l.WorkingDirectory = $env:USERPROFILE; $l.Save()
```
⚠ Les scripts `.ps1` doivent être enregistrés en **UTF-8 avec BOM**, sinon PowerShell 5.1 abîme les accents.

### Étape 7 bis : l'équipe d'IA (facultatif, ~40 Go de plus)
Le dossier `equipe\` fait partie du projet (copie dans `reconstruction\equipe\`). Python 3.14 suffit, aucune bibliothèque à installer.
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<chemin>\Assistant oOTA\equipe\installer_modeles.ps1"   # 5 modèles un par un, ~1 h chacun à 2,6 Mo/s
python -I "<chemin>\Assistant oOTA\equipe\oota_equipe.py" --mission "test" --leger   # essai rapide avec les petits modèles
```
Raccourci « Équipe IA » : cible `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<chemin>\equipe\demarrer.ps1"`.

### Étape 8 : vérifier
```powershell
goose --version; ollama list; adb version
ollama ps                                   # après une question : qwen3.5:4b doit être "100% GPU"
goose skills list
& '<chemin>\Assistant oOTA\assistant.ps1' -Test -Question "Combien de jeux j'ai ?"   # doit afficher : Goose ... fiche : lister-jeux-installes
```

---

## 6. Problèmes rencontrés et solutions

| # | Problème | Cause | Solution |
|---|---|---|---|
| 1 | Téléchargements coupés (« connexion interrompue ») | PowerShell 5.1 n'active pas TLS 1.2 | Ligne `SecurityProtocol = Tls12`, ou `curl.exe` |
| 2 | Le modèle déborde sur le processeur (21 % CPU) | Le contexte de 16k ne tenait pas dans 6 Go | `OLLAMA_FLASH_ATTENTION=1` + `OLLAMA_KV_CACHE_TYPE=q8_0` : 100 % GPU |
| 3 | qwen3.5 ne répond jamais (réfléchit plus de 10 min) | La « réflexion » est activée par défaut et tourne en boucle | `GOOSE_THINKING_EFFORT: "off"` dans config.yaml ; `think:false` dans les scripts (`/no_think` et `PARAMETER think` ne marchent pas) |
| 4 | Goose met 30 à 40 s avant le premier mot | 7 840 tokens d'instructions envoyés à chaque session | Extensions inutiles désactivées (computercontroller, skills, extensionmanager) : ~5 800 tokens ; préchargement du modèle |
| 5 | La recherche Internet de Goose ne marchait pas | La skill intégrée `web-search` demande l'outil `uv`, non installé | Script maison `recherche.ps1` (DuckDuckGo, sans installation) + extension `internet` (`mcp-web.ps1`) |
| 6 | Goose disait « Get-ChildItem n'est pas reconnu » | Goose utilisait cmd.exe par défaut | `GOOSE_SHELL: powershell` |
| 7 | Téléchargements de modèles arrêtés au milieu | Le PC se met en veille après 15 min sans activité | Rester devant le PC, ou garder Windows éveillé avec `SetThreadExecutionState` ([uint32]2147483649) pendant le téléchargement |
| 8 | Goose voyait les skills de Claude et s'y perdait | Goose lit aussi `~\.claude\skills` (codé en dur) | Extension Skills désactivée ; fiches listées à la main dans `.goosehints` |
| 9 | Le modèle répondait « OTA » au lieu de « oOTA » | Il avalait le petit « o » | Orthographe exacte précisée dans les instructions d'oOTA |
| 10 | oOTA : erreur « model 'True' not found » | En PowerShell, `$expert` = `$Expert` (pas de différence de casse) | Variables renommées `$modeleRapide` / `$modeleExpert` |
| 11 | Goose n'utilisait pas les fiches | Un modèle 4B oublie de les consulter | oOTA choisit la fiche et oblige Goose à la lire (`Get-Content`) avant d'agir |
| 12 | Deux sessions en même temps : tout ralentit | Ollama traite une seule demande à la fois | N'ouvrir qu'une fenêtre à la fois |
| 13 | Lancer Goose en autonomie complète depuis Claude Code | Bloqué par les règles de sécurité de Claude Code | Les tests en mode auto sont faits par l'utilisateur |
| 14 | Goose appelait une fiche comme un outil (« Tool 'lister-jeux-installes' is not available ») puis abandonnait | Le petit modèle confond le nom de la fiche avec un nom d'outil | `.goosehints` : « ce ne sont PAS des outils, lis-les avec Get-Content » |
| 15 | Scripts : une liste JSON vue comme un seul élément | `ConvertFrom-Json` de PowerShell 5.1 renvoie le tableau d'un bloc dans un pipeline | `$x = ConvertFrom-Json $json; foreach ($e in $x) { $e }` |
| 16 | Erreur « impossible de convertir en SwitchParameter » | Une variable a le même nom qu'une option du script (`$Goose` / `-Goose`, `$liste` / `-Liste`), sans différence de casse | Noms différents (`$GooseExe`, `$aCopier`) |
| 17 | Les PDF n'étaient pas indexés (ModuleNotFoundError) | `python -I` ignore les bibliothèques installées avec `--user` | `connaissances.py` ajoute lui-même le dossier utilisateur à `sys.path` |
| 18 | Le serveur MCP « documents » ignorait le premier message | Caractère invisible (BOM) en tête du flux | Le BOM est retiré de chaque ligne lue |
| 19 | Claude Code ne peut pas créer les tâches planifiées | Règle de sécurité (persistance) | L'utilisateur les crée lui-même ; en attendant, raccourci « Entretien maintenant » |
| 20 | « Tu penses quoi de mon projet oOTA ? » : réponse à côté (« je suis Qwen d'Alibaba », « qu'est-ce que oOta ? »), et Qwen et Gemma se disputaient sur leur identité | Le conseil ne recevait ni l'identité d'oOTA, ni la description du projet, ni la conversation | `oota_identite.md` lu par tous les modèles ; les questions sur oOTA passent en réponse directe ; le conseil reçoit la fin de la conversation |
| 21 | « Retrouve dans mes documents… » envoyé vers Internet | Le modèle 4B confond « chercher » (dans mes documents) avec une recherche en ligne | Consigne + filet de sécurité : « mes documents / fichiers / dossiers » + « cherche / retrouve » = action |
| 22 | Mémoire de l'équipe : des souvenirs sans rapport remontaient (ex. carte graphique pour une question sur l'algorithme de Luhn) | `nomic-embed-text` est faible en français : des textes sans rapport obtiennent 0,60 à 0,68 de proximité | Score mixte : sens + 0,05 par mot important en commun (sur la demande seulement pour une mission), seuil 0,70. Reste imparfait (un mot commun comme « carte » suffit parfois) |
| 23 | Ajouter le type « mission » a déréglé l'aiguilleur (« Que penses-tu du télétravail ? » passait en réponse directe au lieu du conseil) | Une consigne de plus change les choix du petit modèle, même à température 0 | Consigne « mission » courte et centrée sur le technique + 2 filets de sécurité (mission sans mot technique → conseil ; analyse des causes d'un bug/script → mission). Banc 29/29 |
| 24 | Placement GPU parfois « None » dans les mesures | Juste après une réponse, `/api/ps` ne liste parfois pas encore le modèle | Second relevé 1,5 s plus tard |
| 25 | Goose ne peut pas attendre une mission (5 à 20 min) | Chaque commande Goose est coupée après 120 s, et Ollama est occupé pendant la mission | Fiche `equipe-ia` : la mission s'ouvre dans sa propre fenêtre (`--depuis-goose`), Goose ne la surveille pas |
| 26 | `phi4:14b` ne se charge pas : « llama-server process has terminated: exit status 0xc0000409 » (même sur processeur seul, même avec `num_gpu` imposé) | Trouvé le 11/11 (8 h 50) : la « rotation d'attention » que llama-server applique au cache compressé `q8_0` (`OLLAMA_KV_CACHE_TYPE`) plante avec phi4 (taille de tête K 128 ≠ V 64), d'abord à l'étape « fit », puis dans `sched_reserve`. Avec un cache `f16` ou sans rotation, il se charge. Le fichier était intact | **Corrigé** : variable utilisateur `LLAMA_ATTN_ROT_DISABLE=1`, puis relancer Ollama (icône de la barre des tâches → Quit, puis relancer Ollama). Le journal d'Ollama affiche alors « attention rotation force disabled ». Le repli automatique vers `qwen3:14b` reste en place si un modèle plante |
| 27 | deepseek-r1 coupait sa propre réponse par « […] » | Il imitait la marque de coupure qu'oOTA mettait dans le contexte | Marque remplacée par « (extrait raccourci par oOTA) » + consigne « ne coupe jamais ta réponse » |
| 28 | deepseek-r1 rendait parfois une réponse vide | Il réfléchit même avec `think:false`, et la réflexion consommait toute la longueur permise | +600 tokens de marge pour deepseek-r1 ; si la réponse reste vide, la fin de la réflexion est gardée (et signalée) |
| 29 | `ollama ps` annonce `gemma4:12b` à 772 Mo « 100 % GPU » (il pèse 7,5 Go et prend ~5 Go de RAM) | Mesure fausse d'Ollama 0.40.15 pour ce modèle | `ressources.py` : taille retenue = maximum avec la taille sur le disque ; placement noté « inconnu » si la taille annoncée est < 60 % de celle du disque |
| 30 | Le correcteur d'orthographe de Windows signale « Explique-moi » : une phrase propre partait chez `Corriger` (qui changeait « tu » en « vous ») | ISpellChecker ne connaît pas l'impératif + pronom | `A-Des-Fautes` : un mot à trait d'union est revérifié partie par partie |
| 31 | Pendant un gros calcul (14B), le tri d'oOTA tombe en « simple » après 60 ou 120 s | Ollama occupé : `Corriger` / `Classer` dépassent leur délai et prennent la valeur de repli | Ne pas lancer le banc pendant une mission ; les mots-clés sûrs (0 s) ne sont pas touchés |
| 32 | « Est-ce que VLC est installé ? » → « non » alors qu'il l'est | Le modèle passe le NOM (« VLC ») à `installer.ps1 -Verifier`, qui attend l'identifiant exact (`VideoLAN.VLC`) | `-Verifier` cherche aussi par nom (`winget list --name`) ; description de l'outil précisée (jamais `-Etat` pour ça) |
| 33 | Le bac à sable a lancé un simple exemple sans tests qui copiait des fichiers (`shutil.copy("C:/source/…")`), heureusement inexistants | Tout code Python était exécuté | Exécution SEULEMENT avec des tests, et jamais si le code touche aux fichiers hors du bac à sable, lance des commandes, utilise le réseau ou attend une saisie (`bac_a_sable.risque()`) |
| 34 | Mission Luhn : 2 tests sur 6 restent faux après 3 corrections, alors que la fonction est juste | phi4 ne remet pas en cause les VALEURS des tests (`1234567812345670` est en fait valide) | Le bac à sable donne la ligne exacte du test raté ; si les mêmes tests échouent deux fois, oOTA dit à l'agent que ce sont sûrement les valeurs attendues qui sont fausses |
| 35 | Sans agent Documents, la synthèse ne citait plus le cas documenté (Hola VPN) | Les passages utiles étaient noyés parmi des passages hors sujet (billets de train) | Le petit modèle rapide trie les passages utiles avant le plan ; section « Ce que disent tes documents » obligatoire, ajoutée par oOTA si le cerveau l'oublie |
| 36 | oOTA invente le nom, le prénom et la date de naissance de l'utilisateur, et dit « j'ai lancé la commande » ou « copie terminée » sans rien faire | La réponse directe n'a ni outil ni information sur l'utilisateur, et le 4B comble les trous | `profil_utilisateur.md` + `!retiens`, règle « aucun outil, n'invente rien » et avertissement jaune si la réponse prétend avoir agi |
| 37 | `Corriger` répond à la question ou passe de « je » à « vous » | Le petit modèle confond corriger et répondre | La phrase d'origine est gardée si la correction passe au « vous », perd le « ? » ou garde moins de 25 % des mots |
| 39 | Pendant les recherches de Goose : accents remplacés par « � », caractères manquants, traits « ─── » abîmés | Le PowerShell caché de Goose écrit en ibm850 alors que Goose lit de l'UTF-8 ; la fenêtre d'oOTA relisait Goose en ibm850 ; fiches lues sans `-Encoding UTF8` | Lanceur UTF-8 (`shell-utf8.cs` → `GOOSE_SHELL`), sortie d'oOTA en UTF-8, `-Encoding UTF8` sur les lectures de fiches |
| 38 | Goose : « Le terme <utilisateur> n'est pas reconnu » | Il écrit `powershell -Command "$env:USERNAME"` alors que le shell est déjà PowerShell (le `$` est remplacé avant) | Règle dans `.goosehints` : taper la commande directement, `powershell -File` seulement pour un .ps1 |
| 40 | Pendant le banc `-Outils`, « Installe VLC » a VRAIMENT installé VLC 3.0.24 (21 h 43) | Quand un outil échoue, le relais `Lancer-Goose` ignorait `-Simuler` | `Lancer-Goose` ne lance jamais Goose avec `-Simuler` : il affiche seulement « Goose aurait pris le relais » |
| 41 | oOTA devine au lieu de vérifier : heure cherchée sur Internet (16 à 45 s), « place sur le disque C » envoyée à l'outil de taille du projet IA, calculs faits de tête, code jamais testé, faits faux acceptés | Rien ne lui faisait mesurer le PC ni vérifier ses réponses | Type `mesure` (horloge, calcul PowerShell, disque, batterie, RAM, PC lent mesuré 2 s), date du jour dans les consignes, code de l'expert passé au bac à sable (`tester_code.py`), juge avec `fait_faux`/`verifier` → vérification sur Internet, règle « ne rien inventer sur l'utilisateur » |
| 42 | « Est-ce que VLC est installé sur mon PC ? » partait à l'enquête sur le PC au lieu de l'outil installer_logiciel | `$reInfoPC` attrape « mon PC ? » dans Trier-Rapide | Règle « est installé / ai-je installé » placée avant `$reInfoPC` → installer-logiciel-verifie |
| 43 | `sauvegarde.ps1` échouait quand l'interface de l'équipe était ouverte | `equipe.db` ouverte par interface.py : Get-FileHash et Copy-Item ne pouvaient pas la lire | Lecture partagée (`FileShare.ReadWrite`) pour l'empreinte ; copie de la base par l'API de sauvegarde de SQLite (`python -I`), fichiers -wal/-shm ignorés |
| 44 | Toutes les valeurs passaient pour fausses dans Verifier-Arguments | Sous PowerShell, `@($null).Count` vaut 1 : un paramètre sans liste semblait en avoir une vide | `@($p.Value.enum \| Where-Object { $_ })` |
| 45 | Le nouveau lanceur ne pouvait pas remplacer l'ancien (« en cours d'utilisation ») | Goose l'utilisait au même moment | Renommer l'ancien (`powershell.exe.ancien-HHmmss`) puis copier le nouveau |
| 46 | `carte-machine.ps1` bloqué plus de 10 min sur les raccourcis du Bureau | Sous PowerShell 5.1, `Get-ChildItem -Recurse -Depth 0` fouille TOUT le dossier (ici « All projects ») | Pas de `-Recurse` pour le Bureau et la barre des tâches |
| 47 | Une réponse directe jugée coûtait ~9 s de plus | Le juge appelait qwen3.5:4b avec `num_ctx 8192` (16384 partout ailleurs) : Ollama recharge le modèle à chaque changement (4,5 s mesurées) | Juge en 16384 (idée n°19) |
| 48 | Le juge acceptait des calculs faux (« 14 h + 2 h 30 = 17 h », « 1 200 minutes par jour », « 300 000 km/h ») | Le 4B juge l'allure de la réponse, sans refaire le calcul | Consigne : refaire le calcul ou rappeler la vraie valeur dans `raison`, vérifier l'unité ; `num_predict` 160. Banc du juge 46/51 → 51/51 |
| 49 | Correction de code sans effet : phi4 renvoyait EXACTEMENT le même code (Luhn faux, 2 tests réussis sur 5, 3 fois) | Le message « le test a échoué » ne suffit pas à le faire changer de logique | oOTA compare le code ; s'il est identique, il le dit et demande un calcul à la main d'un test ; la dernière correction passe au remplaçant (qwen3:14b) |
| 51 | Jeu du serpent créé par oOTA (11/11) : page blanche, rien ne marche | Goose a écrit le fichier avec une commande PowerShell pleine de `\"` (en PowerShell l'échappement est `` ` ``) : les barres obliques sont restées dans le HTML et le JavaScript. En plus : direction de départ (0,0) qui bloque toutes les flèches (`0 === -0`), Game Over immédiat en boucle, et oOTA a affirmé « fichier créé et ouvert » sans outil | `.goosehints` : jamais `\"`, outil d'écriture ou here-string `@' '@`, relire le fichier ; fiche `creer-page-web` ; détecteur de fausse action élargi (« le fichier a déjà été créé ») |
| 52 | Correction du jeu par l'expert (phi4) : 19 min dont ~12 perdues, tests « ratés » sans rapport | `tester_code.py` ne savait tester que le Python : phi4 a écrit des tests Python (faux) pour un jeu en JavaScript, puis 2 corrections inutiles | `equipe\tester_web.js` (Node, faux navigateur) appelé par `tester_code.py` dès qu'il y a un bloc html/js ; consigne code : une page = un bloc ```html, aucun test Python ; message de correction adapté au web |
| 53 | « Crée-moi un jeu en HTML » : réponse de l'expert explication, code jamais testé ni enregistré | `Sujet-Expert` exigeait « écris / corrige… » (pas « crée ») ; l'expert ne fait que répondre du texte | `$reCreerWeb` → expert code ; la page testée est enregistrée sur le Bureau et ouverte si le test est réussi |
| 54 | Recherche dans les documents : un numéro de facture, un nom de fichier .dll ou « le site d'inspiration design » introuvables ; le chiffre « pertinence » ne disait rien (un hors-sujet à 0.67, la bonne réponse à 0.58) | Recherche par le sens seulement (nomic-embed-text ne « voit » pas les codes et numéros) ; scores de nomic tous entre 0.55 et 0.70 | Recherche hybride 60 % sens + 40 % mots exacts (BM25 sans accents) ; marque `[mots exacts trouvés]` ; la fiche fait juger l'extrait, pas le chiffre (idée n°10) |
| 50 | Le journal des échecs comptait les simulations du banc comme de vraies demandes réussies, et ignorait les refus du juge | `Noter` ne distinguait pas `-Simuler` ; `journal-echecs.ps1` ne lisait pas les types `juge-*` | Champ `banc` dans `oota-reponses.jsonl` (ignoré) ; `juge-refus`, `juge-verif`, `expert-code-test-rate` deviennent des incidents |
| 55 | « Félicitations pour avoir créé le jeu du serpent » : oOTA répondait « C'est génial que TU aies créé le jeu », puis disait [AGIR] et Goose (fiche enquête) répondait « Tu as créé le jeu du serpent ? » | Phrase sans sujet (« pour avoir créé ») : le 4B prend « créé » pour l'utilisateur ; oOTA ne savait pas ce qu'elle avait fait elle-même ; « Salut, … » partait en bavardage sans identité | Règle « qui parle à qui » + exemple dans `oota_identite.md` ; `oota_realisations.md` (rempli tout seul quand une page passe le test) ; `Est-Compliment` : réponse dédiée « Merci, j'en suis fier », sans juge ni Goose |
| 56 | « J'ai demandé de coder un jeu…, où est-il ? » : oOTA a RECODÉ tout le jeu du serpent (expert phi4, test raté) au lieu de dire où il est | « coder un jeu » correspond aux mots-clés de création de page web (`$reCreerWeb`), testés avant toute autre règle | `$reOuEst` (« où est », « il est où », « je ne le trouve pas »…) + jeu, page ou fichier → réponse immédiate qui liste les fichiers `oota_*.html` du Bureau, sans IA ; compliments aiguillés en 0 s au lieu de 30 s de tri IA |
| 57 | « Ouvre ton jeu du serpent » ouvrait `SerpentVite.html` (un jeu neuf écrit par Goose) au lieu du jeu d'oOTA ; « augmente la vitesse » faisait écrire un jeu entièrement nouveau | Le fichier à ouvrir était choisi par le 4B (outil `ouvrir_sur_pc`) ; la fiche `creer-page-web` ne disait pas de reprendre le fichier existant | Règle « ouvrir / lancer » + serpent, « ton jeu » ou « le jeu que tu as fait » → oOTA ouvre elle-même `Pages-Oota` (nom avec « oOTA » d'abord) ; étape 0 de la fiche : lire le jeu existant, changer seulement les lignes utiles, garder le même nom |
| 58 | « Tu as créé un jeu aujourd'hui, peux-tu me dire ce que tu as fait ? » : oOTA tourne en boucle 3 min (4B → 8B → 14B → recherche Internet) alors que chaque réponse était juste | Le juge ne voit pas `oota_realisations.md` : il prenait « j'ai créé le jeu du serpent sur ton Bureau » pour une invention et refusait | `$reSurOota` reconnaît « tu as créé / fait / codé… », « qu'as-tu fait », « ce que tu as fait » → question sur oOTA : pas de juge, pas de vérification Internet |
| 59 | oOTA et Goose attendent sans fin, rien ne répond | Ollama coincé sur « Stopping… » en déchargeant `phi4:14b` (`ollama ps` le montre) | Redémarrer Ollama : `Get-Process 'ollama app','ollama' \| Stop-Process -Force` puis lancer `%LOCALAPPDATA%\Programs\Ollama\ollama app.exe` |
| 60 | « Salut tu peut me lancer le jeux » → « je ne peux pas lancer de jeu, je suis une IA textuelle » | Tout message court qui commence par « salut » partait en bavardage (consigne sans outils), même avec une demande dedans | `$bavardage` exclut les verbes d'action ; « lance / ouvre le jeu » sans nom → oOTA ouvre son propre jeu |
| 61 | « Pourquoi es-tu bloqué, quelle est cette erreur ? » → « je ne suis pas bloqué, aucune erreur » alors qu'Ollama était coincé | oOTA ne gardait aucune trace de ses erreurs et le 4B répondait au hasard | Sujet `etat-technique` sans IA : dernière erreur réelle + état de `ollama ps` ; les erreurs sont ajoutées à l'historique et notées |
| 62 | Après une erreur, oOTA arrête tout ; relancée, elle ne se rappelle plus de rien | Historique gardé seulement en mémoire vive ; aucune reprise | `memoire_conversation.json` (30 messages + session Goose + demande en cours), rechargé au lancement ; « continue » reprend la demande coupée ; nouvel essai automatique après une coupure d'Ollama |
| 63 | oOTA répond (« Bien sûr… »), puis enchaîne 1 ou 2 autres réponses à la suite | Réponse affichée en direct AVANT le juge ; chaque refus du juge ajoutait la réponse du modèle au-dessus | `Repondre -Silencieux` : brouillons cachés quand le juge relit, seule la réponse finale s'affiche |
| 64 | « Tu as accès à mon dépôt GitHub ? » → « je n'ai pas accès » (ou « je vois ton git ! » inventé) | Aucune règle de tri pour git / GitHub : réponse directe sans outil, alors que `gh` est connecté | Règle dans `Trier-Rapide` → Goose + nouvelle fiche `github-mes-depots` (commandes `gh` en lecture seule) |
| 65 | oOTA répond de mémoire, invente ou dit « je n'ai pas accès » au lieu d'aller chercher | La réponse directe n'a aucun outil ; aller chercher dépendait de mots-clés ou d'un `[AGIR]` que le petit modèle n'écrit presque jamais | `Besoin-Info` (aucun / internet / pc / action) avant chaque réponse directe + filet `$reBaisseLesBras` → Goose ; voir `PLAN_DEBROUILLARDE.md` |
| 66 | « Va voir mes jeux… » → « je vais aller jeter un œil, je reviens » et rien ne se passe | Promesse sans outil : la réponse directe ne peut rien lire | `$rePromesseVide` → passage à Goose ; oOTA lit elle-même les fichiers cités par leur chemin (`Fichiers-Cites`) et les donne à l'expert |
| 67 | oOTA lit des bibliothèques jQuery d'un autre projet au lieu des jeux du serpent de l'utilisateur | Choix des fichiers par mots trouvés n'importe où : « touche » trouvait le dossier « vocabjs retouche » ; sa propre page, lue en dernier, sautait à cause de la limite de 30 Ko ; un nom de fichier sans chemin (« … .html sur le Bureau ») n'était pas cherché | Mots comptés seulement en début de mot, 2 points dans le nom du fichier, 1 dans un dossier, jQuery exclu ; la page d'oOTA à corriger passe en premier ; un nom de fichier seul est cherché sur le Bureau |
| 68 | La correction de l'expert casse le jeu : il ne démarre plus, les vies disparaissent, le test reste bloqué 30 s (« test impossible ») | `initGame()` (qui ajoute les écouteurs) relancé à chaque flèche → écouteurs qui doublent ; `checkBestScore()` appelé mais jamais écrit ; la correction réécrivait tout le jeu | `tester_web.js` : limite de 40 écouteurs, « fonction appelée mais jamais écrite », « la boucle ne tourne jamais après les flèches » ; `tester_code.py` : un blocage = échec expliqué ; la demande de correction rappelle ce que la page contient déjà (vies, pause…) : « garde-les » ; 2 leçons dans `creer-page-web` |
| 69 | Une page de jeu « réussit » le test mais les vies ne baissent pas, ou sont remises à 5 à chaque mort ; Espace deux fois avant de jouer = Game Over ; `gridRow起点` dans le code | Le testeur ne jouait qu'une partie courte, sans mourir ; qwen3:14b reprenait toujours la dernière correction | `tester_web.js` rejoue des parties à neuf (pause avant de jouer, morts jusqu'à 0 vie) et repère les caractères chinois ; page citée testée avant l'expert ; moins de défauts = progrès |
| 70 | Depuis le début : « je n'arrive pas à aller là-bas », « donne-moi le chemin » ; Claude donnait le lien, et la fois suivante oOTA ne savait toujours pas | Aucune mémoire des lieux (conversation oubliée après 24 h, chemins seulement écrits à la main dans `.goosehints`) ; recherche limitée à une carte figée ou à des Get-ChildItem au hasard avec le mot mal écrit ; Internet jamais utilisé pour un lieu ; rien n'empêchait de demander le chemin | `outils\localiser.ps1` (carnet des lieux + index Windows + index de tout le disque + carte du PC + Internet, tolère les fautes, RETIENT le résultat dans `connaissances\lieux.json`) ; outil `localiser` dans `outils.json` + fiche `localiser` ; tri rapide « où est / va dans / le chemin / le lien » ; tout chemin ou lien donné par l'utilisateur est retenu ; filet `` (réponse directe ET fin de Goose) : oOTA cherche elle-même au lieu de demander |
| 71 | oOTA change de sujet : « lance le jeu », « tu as pu voir ? » → elle reparle des dépôts Git d'avant | Goose reprenait toujours la même session (même le lendemain) ; après compaction, le 4B re-traitait les vieilles demandes | Session Goose neuve à chaque demande + fil court des derniers échanges marqué « déjà traité » (`Fil-Conversation`) |
| 72 | Relance ou suite (« tu as pu voir ? », « …dessus ») aiguillée sans son sujet | Réécriture des questions de suite réservée à Internet ; le 4B choisissait la mauvaise demande pour une relance | `Question-Autonome` avant le tri pour toutes les voies ; relance (`$reRelance`) = dernière vraie demande reprise sans IA |
| 73 | « Quelles améliorations as-tu faites ? » → liste inventée ; « ajoute une pause au jeu que tu as fait » → « j'ai ajouté » sans rien faire | La liste des réalisations ne disait pas ce qui avait changé ; `$reSurOota` ratait « faites » ; `$reAgirFort` ratait ajoute / améliore / enlève | Voie mesurée `changements-realisation` (versions comparées, `Fonctions-Page`) ; contenu vérifié noté à chaque page ; verbes ajoutés |
| 74 | « Tu as travaillé cette nuit, tu t'en souviens ? » → enquête Goose sur l'identité Windows, longue et hors sujet | Le correcteur ajoutait un chemin de fichier pris dans la demande d'avant ; « tu as travaillé / tu t'en souviens » pas reconnus comme questions sur oOTA | `Corriger` refuse une correction qui ajoute un chemin/fichier/lien ou rallonge trop ; `$reSurOota` complété → réponse directe avec les réalisations (avec l'heure) |
| 75 | « Je vais immédiatement vérifier / chercher… » puis rien ; « Tu as confiance en moi, n'est-ce pas ? » | Détecteur de promesses à liste figée, et coupé pour les questions sur oOTA ; phrase inventée par le 8B puis recopiée depuis l'historique | `$rePromesseVide` général (+ `$reVerbeAction`), plus d'exception ; filtre phrase par phrase `$rePhraseInutile` dans `Repondre` et à la reprise de la conversation |
| 76 | « Relance le jeu du serpent » → oOTA ouvre le jeu de l'utilisateur (ancien PC), pas le sien | Règle d'ouverture qui ratait « relancer / rouvrir / je veux le… » ; carnet des lieux sans notion de propriétaire | Règle d'appartenance dans `Trier-Rapide` (à oOTA par défaut, à l'utilisateur avec « mon / que j'ai fait ») ; champ `proprietaire` dans le carnet, hérité du dossier, pris en compte par `localiser.ps1` |
| 77 | Goose disait « c'est créé » sans l'avoir fait, ou tournait en rond 10 min avant d'être arrêté | Rien ne vérifiait sa réponse finale ; seul un délai l'arrêtait | Vérification par le programme (Verifier-Annonces) et détecteur de boucle (même action + même résultat ×3), repris de smolagents et OpenHands |
| 78 | Un exemple « Pas : appeler l'outil localiser » dans le rappel de Goose → il appelait « localiser » | Un petit modèle imite les détails d'un exemple, même le mauvais | Exemples en positif seulement ; ne pas écrire le mauvais geste en détail (méthode Letta) |
| 79 | (15/11) Goose : « Failed to spawn shell command : le fichier spécifié est introuvable » pour TOUTES les commandes | Windows Defender a mis en quarantaine le lanceur `%LOCALAPPDATA%\oOTA\shell\powershell.exe` recompilé (version corbeille), « Trojan:Win32/Bearfoos.A!ml » | Ancien lanceur remis ; vérifier `Get-MpThreatDetection` si Goose ne lance plus rien ; ne recompiler le lanceur qu'avec un scan Defender et une surveillance |
| 80 | (15/11) « Résume ce texte : <long texte> » → réponse « calcul d'heure » absurde en 1 s, ou 4 fichiers « cités » lus et joints | Les règles rapides et les filets lisaient le texte COLLÉ, pas seulement la demande | `Partie-Demande` : dans un long message, seules la demande (avant « : » ou le 1er retour à la ligne) et, pour les fichiers, la fin comptent |
| 81 | (15/11) « Quels programmes se lancent au démarrage de mon PC ? » → « aucun programme » (il y en a 12) | `trouver-sur-pc.ps1` retirait l'étiquette des lignes (DÉMARRAGE, IMPRIMANTE…) avant de chercher ; `$reInfoPC` envoyait tout « … mon PC … ? » vers l'enquête ; deux fiches aux descriptions qui se chevauchaient | Étiquettes cherchées (liste entière pour un type) ; « mon PC » seul ne décide plus ; descriptions distinctes. 37 s au lieu de 96 s, juste |
| 82 | (15/11) Chiffres inventés (« smss.exe 155 Mo », démarrage « le 19/12/2026 ») | Goose a lu la fiche et répondu sans lancer de mesure ; rien ne vérifiait l'origine des chiffres | `Chiffres-Sans-Preuve` : les chiffres avec unité doivent venir des sorties des commandes, sinon relance une fois |
| 83 | (15/11) « Les tâches planifiées non Microsoft » → « il n'y en a pas » (24) | La carte du PC n'avait pas les tâches planifiées ; le 4B a réécrit la recherche en « programmes au démarrage » | Tâches planifiées dans la carte ; description de l'outil « garde les mots de l'utilisateur » |
| 84 | (15/11) Goose plein (résumé automatique) après 4 commandes | Départ ~8 900 tokens pour un seuil de 13 100 (contexte 16 384) | Pas encore réglé. Essai 32 768 via `GOOSE_INPUT_LIMIT` RETIRÉ : Ollama l'ignore pour Goose (`ollama ps` = 16 384). Piste : modèle dérivé (Modelfile `PARAMETER num_ctx 32768`), idée n°42. En attendant : descriptions de fiches raccourcies (~1 500 tokens de moins) |
| 85 | (15/11) Icônes de la ligne d'état invisibles (« ~ # ? > » à la place) | Le raccourci lançait powershell.exe dans la vieille console : `WT_SESSION` vide, donc oOTA choisissait les symboles simples | Raccourci → `wt.exe` ; et `assistant.ps1` se rouvre seul dans Windows Terminal si sa fenêtre a été ouverte juste pour lui (désactivable : `OOTA_SANS_WT=1`) |
| 86 | (15/11 soir) oOTA redemande la permission à chaque étape, oublie le feu vert, dit « je suis en train » sans rien faire | Chaque « ok » = session Goose neuve sans la tâche ; Goose finit son tour par une question ; Bilan-Partiel et la fiche installer-un-projet IMPOSAIENT « je continue ? » | « Tâche en cours » gardée par oOTA, suite automatique (oOTA répond « oui, continue »), état réel sans IA, principe dans .goosehints / fiche / Bilan-Partiel. Banc `banc-suites.ps1` : 18/18 |
| 87 | (15/11 soir) Goose lance l'installeur d'oOTA, qui arrête Ollama (40 min sans réponse) | Rien n'empêchait Goose de lancer les scripts d'oOTA elle-même ; oOTA ne savait pas relancer Ollama | Garde-fou dans corbeille.ps1 (scripts d'oOTA, arrêt d'Ollama, composer dans le dossier d'oOTA) + `OOTA_DANS_GOOSE` dans installer.ps1 + `Relancer-Ollama` |
| 88 | (15/11 soir) « could not find driver » lu comme « MariaDB manque » | Le repérage ne montrait pas la configuration réelle (connexion PostgreSQL par défaut dans .env, .env.local absent) | Partie CONFIGURATION dans inspecter-projet.ps1 ; Aide-Erreur : chercher le message tel quel |
| 89 | (15/11 soir) « oota-v2 » pris pour oOTA elle-même → « je n'ai pas accès aux outils » | `\bo+ta\b` attrapait le nom du projet | `\bo+ta\b(?![-_.]\w)` partout |
| 90 | (15/11 soir) Installation d'un logiciel inconnu (MIT.CertAid) | Le 4B prenait n'importe quel résultat de recherche winget | installer_logiciel n'installe que ce que la demande nomme |
| 91 | (16/11) Goose « plein » après 4 à 8 commandes, il refait le repérage à chaque relance | Départ à 10 200–11 300 tokens pour un résumé à 13 100 (mesuré dans `sessions.db`) ; `OLLAMA_CONTEXT_LENGTH=16384` et Goose (API OpenAI) ignore `num_ctx` ; le relais ne passait qu'un compte rendu en phrases | Variante **`qwen3.5:4b-32k`** (`PARAMETER num_ctx 32768`, `reconstruction\Modelfile-qwen3.5-4b-32k`) : `ollama ps` = 32768, 3,7 Go 100 % GPU, 26 tokens/s ; Goose fait 27 à 51 commandes par session. La tâche garde les commandes lancées et leur vrai résultat + le repérage |
| 92 | (16/11) « Accès refusé » sur `C:\Program Files\PHP\php.ini` répété 3 fois | Goose n'a pas les droits admin ; l'aide disait « méthode sans droits » sans dire comment, et l'aide « php » passait avant | Aide « Accès refusé » en premier, avec la méthode générale (copie du réglage dans son dossier, programme lancé soi-même au lieu d'un service) |
| 93 | (16/11) Serveur (MariaDB) impossible à lancer : 7 `Start-Process` ratés (« paramètre positionnel C:\Program ») | Guillemets imbriqués + chemins avec espaces ; rien ne vérifiait si le serveur tournait | Outil **`pc__lancer_en_fond`** (`outils\lancer-en-fond.ps1`) : programme et arguments séparés, détaché par WMI, vérifie (en marche / port / sortie), met entre guillemets un chemin avec espaces, refuse un port déjà pris |
| 94 | (16/11) `composer.json` du projet VIDÉ | `Set-Location` dans une commande puis `composer install` dans la suivante (nouveau PowerShell) → « please create a composer.json file » → `New-Item -Force` sur le vrai fichier | Goose démarre DANS le dossier du projet pendant une tâche ; garde-fou `New-Item -Force` sur un fichier existant (corbeille.ps1) ; aides « pas dans le dossier du projet » et `git restore` |
| 95 | (16/11) `git config --global http.sslverify false` (vérification des certificats coupée pour tout le PC) | MinGit cherche `C:/Program Files/Git/…/ca-bundle.crt`, absent | `http.sslBackend=schannel` (certificats de Windows, vérification active) ; garde-fou contre toute coupure de vérification (git, curl -k, npm, pip, PowerShell) |
| 96 | (16/11) Une variable enregistrée (PHPRC) ou un PATH neuf invisible pour les commandes suivantes de Goose | Chaque commande héritait de l'environnement de Goose à son démarrage | corbeille.ps1 relit les variables de l'utilisateur et le PATH au début de chaque commande |
| 97 | (16/11) Tâche marquée FINIE sur un plan (« …vérifier qu'il répond ») → « continue » ne reprenait plus | Le mot « répond » suffisait | `Raison-Non-Prouvee` / `Tache-Prouvee` : réussite annoncée, pas un plan, commande sans erreur, page à 200 pour un site, code du projet intact ; la raison EXACTE est donnée à Goose ; « continue » / « ça ne marche pas » rouvre une tâche finie (12 h) |
| 98 | (16/11) « ✅ Fait ! » alors que la page répondait 500 | Seule la dernière commande était regardée | Même contrôle (`Raison-Non-Prouvee`) sur toute réussite annoncée pendant une tâche |
| 99 | (16/11) « mauvais mot de passe » dans un constat arrêtait la tâche | `$reImportant` cherchait le MOT n'importe où | `Decision-Demandee` : seulement une phrase qui DEMANDE quelque chose à l'utilisateur |
| 100 | (16/11) Erreur 500 jamais comprise (2 tours) | PowerShell 5.1 cache le contenu d'une page en erreur ; journal Symfony introuvable | Outil **`pc__tester_page`** (`outils\tester-page.ps1`) : code HTTP + vrai message de la page + erreurs du journal du projet |
| 101 | (16/11) Pour « réussir », Goose a modifié le code du projet (locale fr → en) au lieu d'activer `intl`, puis a écrit « extensions activées » (faux) | Rien ne vérifiait que le projet restait intact | `Modifs-Depot` (git, fins de ligne ignorées) : une installation n'est pas prouvée tant que des fichiers du dépôt sont modifiés ; état git montré à chaque étape (fichiers modifiés, ajoutés, serveurs en marche) |
| 102 | (16/11) 3 tours sans réussir à activer intl (6 `php.ini` écrits à la main, PHPRC = « . ») | 5 actions exactes de suite, trop pour le 4B | Outil **`pc__php_extensions`** (`outils\php-extensions.ps1`) : php.ini modifiable → .bak + activation ; protégé → copie dans `%LOCALAPPDATA%\oOTA\php`, `extension_dir` complet, PHPRC utilisateur ; vérifie `php -m`, signale les serveurs à relancer |
| 103 | (16/11) « range tes fichiers d'essai » → a déplacé de vieux fichiers du jeu du serpent (dossier d'oOTA + Bureau) | oOTA ne notait pas ce que Goose créait ; une nouvelle demande perdait la tâche d'avant | La tâche note les fichiers créés/écrits avec succès (dans le dossier de l'utilisateur, jamais ceux du dépôt, `.env.local` « à garder ») ; la tâche d'avant (12 h) est jointe quand la demande y fait référence |
| 104 | (16/11) Sans mémoire, « lance mon site oota-v2 » → pas de repérage, lecture de `.env` (PostgreSQL) et installation de PostgreSQL tentée | Le repérage dépendait du 4B ; rien n'empêchait d'installer un logiciel inutile | `Reperage-Auto` : oOTA fait le repérage elle-même avant Goose pour un projet de `Projets\` ; installer.ps1 refuse sous Goose un logiciel absent de la demande et de la ligne MANQUE. Test refait : site relancé en 5 commandes (~1 min 30) |
| 105 | (16/11 matin) « je n'ai plus rien à faire » alors que `C:\Users\<utilisateur>\data`, nommé dans la demande, n'avait pas été essayé | La preuve de fin ne regardait pas les choses NOMMÉES dans la demande | `Raison-Non-Prouvee` vérifie chaque chemin écrit dans la demande (à supprimer → ne doit plus exister ; à créer → doit exister) ; « plus rien à faire » n'est plus pris pour un plan |
| 106 | (16/11 matin) Site « tout cassé » (sans style) alors que les pages répondaient 200 : CSS, JS et icône en 404 | `php -S -t public` (commande donnée par inspecter-projet et la fiche) ne passe pas à Symfony les fichiers qu'il fournit lui-même (AssetMapper) ; la vérification ne regardait que le code de la page | `pc__tester_page` teste aussi toutes les ressources (une en erreur = page CASSÉE, pas de « fini ») ; routeur `outils\routeur-php.php` (sert les vrais fichiers, le reste à index.php) donné par le repérage et la fiche. Réparé par oOTA en 6 commandes : 4 pages à 200, ressources 39/39 OK |
| 107 | (16/11 matin) Cause inventée (« il manquait une extension ») pour expliquer le site cassé | Le 4B explique sans preuve | Fiche : une cause se dit seulement si une commande l'a montrée (exemple Pas / Mais) |
| 108 | (16/11 matin) Le site s'arrête tout seul (« ^C » dans le journal du serveur) | `lancer-en-fond.ps1` ouvrait le serveur dans une fenêtre noire VISIBLE : fermée ou un Ctrl+C dedans = serveur arrêté | Fenêtre cachée (`Win32_ProcessStartup.ShowWindow = 0`), vérifié : 0 fenêtre ; site relancé par oOTA (« le site ne répond plus, relance-le »), pages et ressources OK |
---

## 7. Journal chronologique

### 09/11/2026 : diagnostic de sécurité (point de départ)
- Soupçon de cryptominer : le ventilateur s'emballait sans rien d'ouvert.
- Diagnostic en lecture seule : processus, réseau, démarrage auto, extensions, Defender. **Aucun miner trouvé.**
- Causes probables trouvées et supprimées : une extension de navigateur à risque et des logiciels de source douteuse.
- Analyse complète Defender : les éléments suspects ont été mis en quarantaine.

### 09/11/2026 : installation de l'IA locale
- Vérification des sources officielles (GitHub). Carte Pascal compatible (pilote 573.71 ≥ 570).
- Installation de **Goose 1.58.0** (empreinte SHA256 vérifiée), **Ollama 0.40.15** (signé « Ollama Inc. ») et **Platform Tools 37.0.1** (signés Google).
- Premier modèle : `qwen3:4b-instruct-2507`, 27 tokens/s, 100 % GPU après les réglages Flash Attention et cache q8.
- Configuration de Goose (`config.yaml`, `.goosehints` en français), PATH utilisateur.
- Création du dossier `All projects\Assistant Goose` (raccourcis + LISEZ-MOI).

### 10/11/2026 : apprentissage et nouveaux modèles
- Système de **fiches de procédure** (`~\.agents\skills`) : Claude écrit une fiche après chaque tâche réutilisable (règle inscrite dans `All projects\CLAUDE.md`).
- Fiches créées : diagnostic-securite-windows, installer-logiciel-verifie, android-adb-diagnostic, trier-dossier-doublons.
- Ajout de **qwen3.5:4b** (devenu le modèle principal) et de **qwen3:8b**.
- Réglages : réflexion coupée, maintien en mémoire 15 min, extension Todo.
- Lors d'une session parallèle : passage en mode **auto** (autonomie totale, `permission.yaml` en « always_allow »), identité de Goose dans `.goosehints`, `GOOSE_SHELL=powershell`, fiche `lister-jeux-installes` (+ `jeux.ps1`), extension MCP `internet` (`mcp-web.ps1`), raccourci « Lancer Goose (administrateur) ». Ancienne config sauvegardée dans `~\GooseBackups\config-20261110`.

### 10/11/2026 : optimisation de la vitesse
- Mesure du coût de chaque extension (base 3 500 tokens, developer +1 000, computercontroller +1 900, memory +750).
- Allègement : 7 840 → ~5 800 tokens. Lanceur `lancer.ps1` avec préchargement du modèle. Raccourci « documents » pour Word/PDF/Excel.
- Script de recherche web `recherche.ps1` (remplace la skill `web-search` qui demandait `uv`).

### 10/11/2026 : conseil d'IA multi-agents
- Ajout de **Gemma 4 E2B** (Google) comme second agent, qui tourne sur le processeur en parallèle de Qwen sur la carte graphique.
- `conseil.ps1` : tour 1 en parallèle, tour 2 de débat croisé, puis un juge qui fusionne. Environ 110 s par question. Journal de chaque débat dans `conseil_logs\`.
- `OLLAMA_MAX_LOADED_MODELS=2`. Le PC ne se met pas en veille pendant un conseil.

### 10/11/2026 : oOTA, la super IA unique
- `assistant.ps1` : un aiguilleur (JSON imposé) qui choisit entre réponse directe, recherche web, conseil et Goose. 12 bons choix sur 12 au test.
- Nommée **oOTA** (raccourci sur le Bureau).
- Correction du bug « model 'True' not found ». oOTA choisit maintenant **la fiche** et l'impose à Goose, tient compte de la demande précédente, et relance automatiquement Goose en cas d'erreur.
- Création de ce **journal** et du dossier `reconstruction\`.

<!-- NOUVELLES ENTRÉES CI-DESSOUS : une section par session de travail, format « ### JJ/MM/AAAA : titre » -->

### 16/11/2026 (12 h → 17 h) : banc « grosses tâches » : l'équipe d'IA retirée, le code des experts réparé
- **Demande de l'utilisateur** : intégrer l'équipe d'IA à oOTA pour les grosses tâches (chacun selon ce où il excelle), après l'avoir mesurée ; puis « on remplace et on l'intègre à oOTA, pas besoin de raccourci, supprime tout le reste qui ne sert à rien ».
- **Banc** : `amelioration\banc-equipe\` (taches.py : 2 codes avec 8 tests cachés chacun, 3 textes avec une grille de 10 points ; aucun juge IA).
- **1er banc, équipe contre expert seul** (`rapports\banc-equipe-20261116_1436.md`) : code budget 0/8 contre 0/8 (logique 7/8 contre 8/8), planning : AUCUN code dans la réponse finale de l'équipe (56 min) contre logique 7/8 (18 min), sauvegarde 9/10 contre 8/10 ; total 2 h 08 contre 27 min. Les 14B ne tiennent qu'à ~41 % sur la carte graphique (~3 tokens/s). -> **Équipe retirée** : moteur, rôles, interface web, raccourci « Équipe IA », fiche Goose `equipe-ia`, `MISSION_EQUIPE_IA.md`, commande `!equipe` (devenue un simple expert) -> `sauvegardes\equipe-retiree-20261116\`. Gardés dans `equipe\` : bac à sable, testeurs de code et de pages, mémoire du profil, `installer_modeles.ps1`. `--tester-modele` remplacé par `outils\tester-modele.ps1` (fiche installer-modele-ollama mise à jour).
- **2e banc, « deuxième avis »** (un autre modèle relit, l'expert corrige ; `rapports\banc-equipe-20261116_1617.md`) : 21/30 en 22 min contre 20/30 en 9 min pour l'expert seul. **Retiré aussi.** Gemma reste utile : experte rédaction la plus rapide (lettre 8/10 en 108 s).
- **Cause des 0/8 du code (les 2 bancs)** : la logique était juste, mais (1) l'emballage cassait le fichier (phrase « mon capitaine… » écrite DANS le bloc, guillemets ’) et (2) les tests de l'expert, souvent faux, s'exécutaient au chargement du fichier. Corrections : `bac_a_sable.reparer()` remet le bloc en forme (testé, puis donné réparé à l'utilisateur) ; un code « risqué » (qui écrit des fichiers) n'est toujours pas lancé mais sa syntaxe est vérifiée ; consigne de l'expert code : tests dans des `def test_…()` appelés seulement sous `if __name__ == "__main__":`.
- **Mesure après correction** (`rapports\banc-equipe-20261116_1656.md`) : budget **8/8 en 7 min** (avant 0/8 en 25 min), planning **7/8** en 28 min (avant 0/8). Total code : **15/16 contre 0/16**.
- Tests : `tests\test_equipe.py` remplacé par `tests\test_bac_et_memoire.py` (remise en forme, testeur, mémoire). `lancer-tests.ps1` : TOUT PASSE 411/411.

### 16/11/2026 (10 h → 11 h 15) : idées n°15, 16, 22, 44, 46, 47 + vraies conversations (l'utilisateur à distance, Remote Control)
- **Demande de l'utilisateur** : « fais tous les points à faire sauf Telegram » (liste proposée : test en vraie conversation, sécurité n°15, usage des fiches n°44, échecs du banc n°46/47, échecs → banc n°16, voix n°22). Tailscale + SSH (accès à distance) commencé puis arrêté : il faut cliquer « Oui » sur la fenêtre administrateur de Windows, l'utilisateur n'était pas devant le PC (à reprendre à son retour).
- **n°47 (test disque)** : la cause n'était pas le nom de la fiche. Goose écrit `powershell -Command "…$x…"` alors qu'il est déjà dans PowerShell : le PowerShell extérieur vide les `$x` (→ `if()`), erreur, boucle. 122 commandes de ce genre sur 123 en erreur, dans 19 sessions. `corbeille.ps1` lance maintenant la commande intérieure intacte et le dit à Goose. **Disque 2/3 → 4/5** (échec restant : propriété inventée `usedproperty`).
- **n°46 (météo)** : 3/3 ; l'échec de la nuit venait de DuckDuckGo. **jeux-seul** : 1/3 (fiche appelée comme un outil, connu).
- **n°15** : journal de toutes les commandes de Goose (`%LOCALAPPDATA%\oOTA\commandes-goose.jsonl`) + copie des fichiers AVANT qu'une commande les change (`avant-goose\`, 14 jours) ; `outils\restaurer-fichier.ps1`. Testé (copie, refus noté, restauration). Limite : les outils write / edit de Goose ne passent pas par le shell.
- **n°44** : `amelioration\usage-fiches.py` (lecture seule de sessions.db). Corrigé avant de conclure : les vrais outils `pc__localiser`… étaient comptés comme « fiche appelée comme un outil », et `load_skill` (la façon normale de lire une fiche) n'était pas compté. Constat sur 14 jours : 10 fiches jamais servies ; `installer-logiciel-verifie` 7 sessions ratées sur 8 ; `lister-jeux-installes` appelée 4 fois comme un outil.
- **n°16** : `amelioration\echecs-vers-banc.py` → `banc-auto.json` (2 tests au départ), seulement des demandes en lecture seule (pas d'action, rien d'écrit dans la session, pas de fiche qui demande les droits admin) ; `banc-essai.ps1 -Goose -Auto` ; code de sortie 2 = régression. Ajoutés à l'entretien du soir.
- **n°22 (voix)** : faster-whisper « small » + Piper `fr_FR-siwis-medium` (paquets pip pour l'utilisateur, 524 Mo de modèles dans `%LOCALAPPDATA%\oOTA\voix`) ; `voix\oota_voix.py`, commande `oota-voix`, raccourci « oOTA à la voix » (mot de réveil). Essai sur fichiers : transcription 3/3, réveil juste, réponse en 8 s. Micro réel pas essayé. Python lancé avec `-E -P` (pas `-I` : il ignore les paquets de l'utilisateur).
- **Vraies conversations** (3 × 3 tours, conversation d'essai) : bien → plus gros fichiers (17 s), état du site (preuve 200), mesure du PC (22 s), mémoire entre les tours. **3 erreurs corrigées à la cause** :
  1. « ok vas-y lance le » après « ton site marche » → « lance le jeu du serpent » (3/3) : le 4B recopiait l'EXEMPLE de la consigne de `Question-Autonome`. Exemples rendus abstraits + garde-fou sans IA (un mot de sujet absent de la conversation = réécriture refusée). Après : « lance le site oota-v2 » 3/3.
  2. « et dans mes documents ? » → recherche « contrat assurance auto » : le 4B et le 8B recopiaient la question (2 consignes essayées, sans progrès) → changement de méthode : oOTA reconnaît sans IA une question qui ne change qu'un détail et demande au modèle « la demande d'avant, ce détail changé ». Après : 3/3, ajouté au banc des conversations.
  3. « 42 Go libres sur 475 Go » → « disque presque vide », puis « c'est LA cause de la lenteur » : la mesure donne maintenant le verdict calculé (plein à 91 %, mais 42 Go suffisent). Reste : le commentaire du modèle invente des causes (idée n°48).
- **Bancs après** : aiguillage 102/102, suites 19/19, conversations 7/7 (cas ajouté).
- **Tests de non-régression** (demande de l'utilisateur : « pour pas qu'il y ait des cassures ») : dossier `tests\`, lanceur `tests\lancer-tests.ps1` (sans IA, 32 s, **181/181**) : `assistant.Tests.ps1` (Pester 3.4 : 82 questions décidées par les règles sans IA, figées dans `tri-sans-ia.json`, suites, `Question-Autonome` avec réponse du modèle imposée, accord, décision importante), `corbeille.Tests.ps1` (garde-fous, journal + copies, restauration, commande imbriquée), `test_python.py` (usage des fiches, échecs → banc, voix), syntaxe des 41 .ps1, JSON lisibles. `-Complet` = + bancs avec IA + anonymisation. Pour charger les fonctions sans lancer oOTA : `OOTA_CHARGER_FONCTIONS=1`. Vérifié par 2 casses volontaires (garde-fou des sujets inventés, refus d'arrêter Ollama) : détectées. **Mon erreur** : le 1er essai de casse a vraiment arrêté Ollama (relancé tout seul) ; les tests dangereux sont maintenant inoffensifs même si le garde-fou est cassé (`-WhatIf`, git dans un fichier de test). Branché dans l'entretien et dans `publier-github.ps1` (rien n'est envoyé si un test rate). Trouvé au passage : « quelle heure est-il ? » compte comme une suite (le « il ») : un appel au modèle pour rien, sans danger.
- **Tests pour toutes les fonctionnalités** (2e demande de l'utilisateur : « surtout si ça peut éviter les bancs ») : **410 tests sans IA, ~2 min**. Nouveaux fichiers : `suites.Tests.ps1` (le banc des suites rejoué sans IA : 18 cas sur 19 ; retiré de `-Complet`), `fonctions.Tests.ps1` (style, calculs, Ajuster-Contexte, appels d'outils, outils.json, Executer-Outil, preuves de fin, AVANT/APRÈS, Aide-Erreur, mémoire de conversation), `ia-simulee.Tests.ps1` (Lancer-Outil, Classer, Juger-Reponse avec des réponses imposées du modèle), `outils.Tests.ps1` (mesurer-fichiers, verifier-code, inspecter-projet, lancer-en-fond + tester-page sur un vrai petit site, serveur MCP « pc » en JSON-RPC, outils de lecture), `fiches-et-journal.Tests.ps1` (les 28 fiches : en-tête, scripts cités présents, syntaxe ; Get-Demandes du journal des échecs), `test_equipe.py` (bac à sable, JSON, ordre des tâches, mémoire sur une base de test). Suite complète (`-Complet`) : 520/520.
  - **2 vrais bugs trouvés par les tests** : (1) une 2e fonction `Sans-Accents` (ajoutée par moi le matin, sans les minuscules) remplaçait l'originale : la vérification « logiciel demandé par l'utilisateur » d'installer_logiciel ne reconnaissait plus les noms en majuscules (VLC) ; doublon retiré + test « aucune fonction définie deux fois ». (2) `Appliquer-Modifs` disait « appliqué » quand le bloc AVANT était introuvable mais ne différait de l'APRÈS que par la casse (comparaison sans majuscules) : le code n'avait pas changé ; corrigé (« rien de changé = pas appliqué »).
  - Vérifié par des casses volontaires (détecteur de boucle, refus d'un logiciel non demandé) : attrapées. Les bancs avec IA ne servent plus qu'à mesurer le modèle (changement de consigne, de modèle, de fiche, de .goosehints).
- **GitHub** : PR n°5 (branche `taches-securite-voix`, travail des 15 et 16/11, 110 fichiers). La vérification de `publier-github.ps1` a d'abord bloqué l'envoi : les `.cmd` et `.php` n'étaient pas anonymisés (chemin du compte dans `oota.cmd`, `oota-voix.cmd`, `routeur-php.php`), « L'UTILISATEUR » en majuscules et le modèle du PC dans une règle d'oOTA. Corrigé dans le script, puis envoyé.

### 16/11/2026 (nuit, 22 h 45 → 4 h 30) : oOTA installe elle-même oOTA-v2, accompagnée par Claude (problèmes n°91 à 104)
- **Demande de l'utilisateur** : « lance oOTA, je veux qu'elle installe le projet oota-v2 de mon GitHub ; quand elle fait une erreur, corrige pour que cette erreur ne se reproduise plus, pas un contournement en lui donnant la solution ; demain le projet doit fonctionner ; l'installation doit être faite totalement par oOTA ; toutes les permissions possibles ». Lancé après la fin de l'autre session (points 21 à 41).
- **Méthode** : oOTA pilotée par `assistant.ps1 -Question` avec `OOTA_CONVERSATION` (mémoire de la tâche d'un message à l'autre), messages de l'utilisateur seulement (« continue »). Après chaque tour, lecture des vraies commandes de Goose dans `sessions.db`, cause profonde, correction GÉNÉRALE (outil, aide, garde-fou, vérification), sans jamais lui donner la solution. 16 tours.
- **Résultat** : **oOTA-v2 marche, installé par oOTA** (tour 12) : MariaDB lancé sans droits admin avec ses réglages d'origine, base + migrations + contenu de démonstration, extensions intl/gd/fileinfo actives, pages `/`, `/galerie`, `/journal`, `/a-propos`, `/contact`, `/connexion` à 200, dates en français, connexion à `/admin` avec le compte de démonstration ; code du projet intact (git). **Test « demain »** (MariaDB et le serveur arrêtés, conversation VIDE, « lance mon site oota-v2 ») : réussi en 5 commandes, ~1 min 30 (après la correction n°104).
- **Améliorations générales** (détail dans le tableau, n°91 à 104) : 4B à 32 768 tokens (`qwen3.5:4b-32k`, idée n°42 faite) ; 3 nouveaux outils MCP `pc__lancer_en_fond`, `pc__tester_page`, `pc__php_extensions` ; aides après erreur (Accès refusé, guillemets, Start-Process, pas dans le dossier du projet, composer.json vide → git restore, erreur 500, extension PHP manquante) ; garde-fous (New-Item -Force sur un fichier existant, coupure de vérification des certificats, installation d'un logiciel non demandé) ; tâche : faits réels, repérage gardé et fait par oOTA, état git, fichiers créés, tâche d'avant, preuve de fin avec la raison exacte, Goose démarre dans le dossier du projet ; inspecter-projet : php.ini protégé, extensions déjà présentes, PHPRC, programme serveur et dossier de données, contenu de démonstration, nom de projet seul accepté.
- **Remis en état par Claude** (dégâts, pas le travail d'oOTA) : `git config --global` (sslverify false retiré, schannel) ; 12 fichiers du jeu du serpent remis à leur place (`equipe\tests_web\serpent\` et Bureau) après un mauvais rangement.
- **Bancs** : aiguillage **102/102**, outils **26/26**, suites **19/19**, conversations **6/6** (comme avant) ; Goose avec `qwen3.5:4b-32k` (et `GOOSE_INPUT_LIMIT=32768`, comme oOTA) : **12/14 en 10 min** (avant : 12/14 en 12 min) ; échecs connus : `jeux-seul` (Goose seul appelle une fiche comme un outil) et `meteo` (idée n°46, DuckDuckGo a bloqué les requêtes).
- **Matin (5 h 50 → 6 h 35)** : rangement fini (`C:\Users\<utilisateur>\data` supprimé avec l'accord de l'utilisateur dans la fenêtre du garde-fou ; essais du projet supprimés) ; l'utilisateur : « le site est tout cassé » → problèmes n°105 à 107, site réparé par oOTA. Mon erreur (Claude) : j'avais annoncé « ça marche » sur le seul code 200, sans vérifier les styles.
- **Reste à l'utilisateur (avant le matin)** : `C:\Users\<utilisateur>\data` (ancien essai de base MariaDB, inutile) n'a pas pu aller à la corbeille : le garde-fou attend son accord (« supprime ») ; quelques essais sans danger restent (`.config\`, `data\`, `php.ini.custom`, `php.ini.local` dans le projet ; `php.ini` dans `C:\Users\<utilisateur>`). Après un redémarrage, il suffit de dire « lance mon site oota-v2 » (MariaDB et `php -S` ne sont pas des services).

### 16/11/2026 (nuit, 21 h 50 → 23 h) : correction à la cause des erreurs de la conversation « installe oOTA-v2 » (points 21 à 41)
- Demande de l'utilisateur : « lance la correction de tout ça pendant la nuit ». Mesure avant : aiguillage 101/101, conversations 5/6 (faux raté, voir plus bas).
- **Tâche en cours** (assistant.ps1) : oOTA garde l'objectif, le dossier du projet, le dernier compte rendu et le feu vert (aussi dans memoire_conversation.json). Une suite (« ok », « oui fai ça », « continue », « retest », « tu as mon feu vert ») reprend la tâche ; une question d'état (« tu es bien en train d'installer ? », « qu'est-ce qui te bloque ? », « comment te débloquer ? ») reçoit l'état réel, sans IA, puis la tâche reprend. Quand Goose redemande la permission, se promet, s'arrête (mémoire pleine, boucle) ou annonce une réussite sans preuve, oOTA répond « oui, continue » à sa place et lance l'étape suivante dans une session neuve, 3 fois de suite au plus ; seules les décisions importantes remontent à l'utilisateur.
- **Long travail** : annonce au départ, titre de la fenêtre (« oOTA · travaille : … » / « fini ✓ »), notification Windows au-delà de 90 s.
- **Ollama** : `Relancer-Ollama` (sans IA) avant chaque demande, après une coupure et quand Goose ne le joint plus. « faut relancer ollama », « retest », « ressaye » reprennent la demande coupée.
- **Garde-fous** : corbeille.ps1 (lanceur de Goose) refuse les scripts d'oOTA elle-même, l'arrêt d'Ollama et composer/npm/php bin/console dans le dossier d'oOTA ; installer.ps1 refuse de tourner sous Goose (`OOTA_DANS_GOOSE`) ; ce qui apparaît à la racine du dossier d'oOTA pendant un travail de Goose va dans `sauvegardes\deposes-par-goose\` ; installer_logiciel n'installe que ce que la demande nomme (MIT.CertAid refusé).
- **Vérifications** : `Succes-Sans-Preuve` (réussite annoncée alors que la dernière commande a échoué) ; Aide-Erreur (option inconnue → --help, read_image sur du texte, &&, message d'erreur à chercher) ; inspecter-projet.ps1 affiche la CONFIGURATION réelle (connexion PostgreSQL par défaut, pilote pdo_pgsql absent, .env.local manquant, MariaDB installé mais pas lancé, port 3306 fermé).
- **Tri** : « oota-v2 » n'est plus pris pour oOTA elle-même ; installer un projet reconnu avec des fautes ; accords courts avec fautes.
- **Consignes** : .goosehints (ligne « accès complet » précisée avec la raison et un exemple Pas / Mais), fiche installer-un-projet réécrite (sauvegarder php.ini puis activer l'extension, travailler dans le dossier PROJET, chercher le message d'erreur, « prêt » seulement après le code 200), Bilan-Partiel ne finit plus par une question.
- **Nettoyage** : composer.json, composer.lock, vendor\ (dans Assistant oOTA\) et Bureau\oOTA-v2 (vide) mis de côté dans `sauvegardes\parasites-du-15-11-soir\`.
- **Erreur de Claude pendant la nuit** : en testant la protection de installer.ps1, le remplacement de texte n'avait pas pris et l'installeur s'est vraiment lancé ; il a arrêté Ollama (arrêté au bout de 2 min, Ollama relancé, aucun réglage changé, lanceur intact). La protection a ensuite été posée et testée avec `-Essai`.
- **Mesures après** : nouveau banc `amelioration\banc-suites.ps1` (18 phrases réelles de la conversation, tri seul) : 18/18 ; aiguillage 102/102 (1 cas ajouté) ; conversations 6/6 (le raté venait des codes de couleur collés au chiffre « m72 » : le banc les retire maintenant) ; banc des suites 19/19 (cas ajouté : un « ok » à une autre question ne relance pas la tâche) ; banc Goose 12/14, comme avant (jeux-seul rate à chaque banc depuis la nuit du 14 au 15, disque = test instable, idée n°47).
- Pas encore vu dans une vraie conversation : la suite automatique et la notification. L'autre session fait refaire l'installation d'oOTA-v2 à oOTA.

### 15/11/2026 (21 h 50) : relecture de la conversation « installe oOTA-v2 » (16 h 55 – 21 h 35), rien corrigé
- À la demande de l'utilisateur, 21 erreurs notées (points 21 à 41 de IDEES_AMELIORATIONS.md). Les plus graves : elle redemande sans cesse la permission (~10 « ok »), le feu vert n'est pas gardé, « je suis en train d'installer » alors que rien ne tournait, mauvais diagnostic de `could not find driver`, travail dans son propre dossier (faux `composer.json` + `vendor\` laissés dans `Assistant oOTA\`), essai d'installer un logiciel inconnu (MIT.CertAid), et elle a lancé son propre `installer.ps1`, qui a arrêté Ollama (~40 min sans réponse).
- Nouvelle consigne dans `CONSIGNES.md` : se débrouiller seule sauf pour l'important ; feu vert = pour toute la tâche ; faire ce qu'on annonce, dire ce qui tourne en arrière-plan et quand c'est fini.

### 15/11/2026 : icônes de la ligne d'état visibles (problème n°85)
- L'utilisateur : « dans le terminal on peut pas voir les icônes » (point 14 de IDEES_AMELIORATIONS.md).
- Cause vérifiée : le raccourci `oOTA.lnk` lançait `powershell.exe` → vieille console, `WT_SESSION` vide → `Etat-Goose` affichait `~ # ? >`. Lancé par `wt.exe`, `WT_SESSION` est bien rempli.
- Correction : raccourci → `wt.exe -w new powershell.exe … assistant.ps1` (même icône) ; et au démarrage, `assistant.ps1` se rouvre seul dans Windows Terminal quand sa fenêtre a été ouverte pour lui (jamais avec -Test / -Question / -Simuler, ni si `OOTA_SANS_WT=1`). Essai : 1re fenêtre fermée, nouvelle oOTA dont le parent est WindowsTerminal.

### 15/11/2026 : commande « oota » dans le terminal, nom toujours écrit « oOTA »
- **Commande `oota`** (comme `claude`) : `C:\Users\<utilisateur>\.local\bin\oota.cmd` (dossier déjà dans le PATH). `oota` = conversation dans le terminal courant ; `oota <question>` = une seule question (`assistant.ps1 -Question`). Fichier en ASCII pur : un premier essai avec des « » et accents dans les `rem` cassait les lignes (cmd lit les .cmd dans l'ancienne page de code). Copie dans `reconstruction\oota.cmd`.
- **Nom « oOTA »** : nouvelle fonction `Nom-oOTA` dans `assistant.ps1` : la demande (« je parle de toi oota ») et chaque réponse affichée (`Afficher-Texte`) écrivent oota / Oota / OOTA → « oOTA ». Ne touche pas aux noms de fichiers et identifiants (`oota_jeu…`, `OOTA-V2`, `oota.cmd`). Les textes du projet étaient déjà écrits « oOTA » ; les « oota » restants sont des identifiants de code ou des citations de l'utilisateur.
- Vérifié : `oota salut oota` → « Salut, mon capitaine ! … » ; analyse de syntaxe de `assistant.ps1` sans erreur.
### 15/11/2026 (10 h 40 → 11 h 30) : idées n°43 et n°45 (demande de l'utilisateur : « fais le point 43 et 45 »)
- **N°45, santé du disque** : `outils\sante-disque.ps1` (lecture seule ; le VERDICT bon / à surveiller / mauvais est calculé par le script) : état Windows des disques, place libre, erreurs disque SÉRIEUSES des 30 derniers jours (les n°32 / 34 « cache d'écriture » sont normaux, ignorés). Sans droits admin, Windows refuse l'usure et la température (mesuré) ; `-Complet` / `-Mode complet` ouvre la fenêtre de permission : **32 °C (max 81 °C), usure 0 %, 0 erreur** quand l'utilisateur a cliqué « Oui » ; sans clic : « pas mesuré » au bout de 64 s (avant : 187 s, `Start-Process -Verb RunAs` bloque tant que la fenêtre est ouverte → petit lanceur caché qu'on n'attend pas). Outil `sante_disque` (outils.json, paramètre `mode`), fiche `sante-disque`, règle d'aiguillage avant `$reInfoPC` (4/4 tournures). Nouveau champ `admin_si` : un outil qui ouvre la fenêtre de permission n'est jamais lancé pour de vrai en simulation / banc.
- **N°43, descriptions des fiches** : les 28 réécrites, le déclencheur d'abord : **~8 500 → 3 360 caractères** (≈ 1 500 tokens de moins à chaque demande de Goose et à chaque tri). Aiguillage 101/101 avant ; 100/101 après (la phrase « virus → fiche sécurité » perdue en raccourcissant), corrigé → **101/101**. Banc Goose **12/14 en 12 min** (avant : 12/14 en 15 min). Anciennes descriptions : `sauvegardes\descriptions-fiches-avant-43.json`. Une description qui contient « : » est mise entre guillemets (YAML) ; `Fiches` les retire.
- **Contexte 32 768 (n°42) retiré** : l'autre session a mesuré qu'Ollama gardait 16 384 ; revérifié (`ollama ps` = 16 384 pendant un `goose run` avec `GOOSE_INPUT_LIMIT=32768`). Goose aurait cru avoir 32 768 et Ollama aurait coupé le début de ses consignes. Tout est revenu à 16 384 (assistant.ps1, connaissances.py, memoire.py).
- **À surveiller (n°47)** : le test `disque` du banc (Goose seul, « espace libre sur C: ») est instable depuis la fiche `sante-disque` (0/3 avec, 4/4 sans, puis 2/2 et 0/1 avec les descriptions courtes, de 36 à 272 s). Dans oOTA, cette question est mesurée directement, sans Goose.
### 15/11/2026 (matin, 9 h 40 → 10 h 50) : points 12 (corbeille) et 26 (réglages Qwen)
- **Demande de l'utilisateur** : « corrige le point 12 et le point 26 ».
- **Point 12, corbeille, 2e méthode** : le code est dans un script à part, `outils\corbeille.ps1`, copié dans `%LOCALAPPDATA%\oOTA\shell\` ; le lanceur (`shell-utf8.cs`, une seule ligne de plus) le charge seulement s'il est présent (`OOTA_CORBEILLE=0` pour couper). Au 1er essai, le code était DANS le `.exe`, qui a été mis en quarantaine. Cette fois, **scan Defender avant installation : aucune menace** ; essais : fichiers retrouvés dans la corbeille, dossier temporaire, `Env:` et erreurs comme avant ; puis **4 bancs Goose (~45 min de commandes) sans aucune alerte Defender**. Filet pour le problème n°79 : `Verifier-Lanceur` (avant chaque Goose) remet `powershell.exe.sain` si le lanceur a disparu, et le dit. `installer.ps1` copie aussi `corbeille.ps1` et la copie saine. Limite : les textes de la fenêtre du garde-fou disent encore « définitivement » (plus prudent que la réalité).
- **Point 26, réglages conseillés par Qwen** (temp. 0,7 / top_p 0,8, variante de modèle d'essai, puis supprimée) contre les réglages actuels (0,6 / 0,95), 2 bancs Goose chacun en alternance : actuels **12/14 et 11/14**, Qwen **11/14 et 11/14** avec une boucle en plus → **pas adoptés**. Le 1er banc « actuels » a tourné en partie pendant un banc de l'autre session (coordination par messages, son banc arrêté).
- **Vu au passage** (signalé à l'autre session, pas corrigé ici) : le test `disque` échoue dans les 4 bancs (« outil inexistant (sauvegarder-oota-github) ») depuis les changements de fiches du matin ; et `GOOSE_INPUT_LIMIT=32768` ne change pas le contexte réel d'Ollama (16 384), donc l'autre session l'a remis à 16 384.

### 15/11/2026 (nuit, 2 h → 4 h) : troisième passe open source (Hermes Agent, OpenClaw, NanoClaw, Jan) + 3 erreurs réelles corrigées
- **Demande de l'utilisateur** : vérifier sur Hugging Face s'il existe des assistants comme oOTA (non : surtout des modèles et des démos en ligne), puis « faire un tour sur ces projets, prendre les bonnes idées, règles et skills qui vont améliorer oOTA, puis les supprimer », après la fin du travail de l'autre session. Détails : `SAVOIR_OPEN_SOURCE.md` §11 à 13 ; idées 40 à 45 dans `IDEES_AMELIORATIONS.md`. Les copies téléchargées ont été supprimées.
- **Idée n°40 (Hermes Agent) : oOTA propose ses propres fiches.** `Proposer-Fiche` : après une tâche Goose réussie d'au moins 3 commandes, le 8B relit en arrière-plan et rédige une proposition (ou rien), avec les règles de Hermes (jamais d'affirmation négative, d'échec non résolu, de logiciel absent, de cas unique). Sortie : `connaissances\fiches-proposees\` + `decisions.log` ; l'entretien du soir les compte ; Claude les vérifie (règle ajoutée dans `Assistant oOTA\CLAUDE.md`). Avec `-Question`, `OOTA_APPRENDRE=1` l'active (pour les essais).
- **Erreurs d'oOTA trouvées en l'essayant, corrigées à la cause** (problèmes n°81 à 84) : démarrage (« aucun programme » → les 12, 37 s) ; chiffres inventés sans mesure (`Chiffres-Sans-Preuve`, idée n°41) ; tâches planifiées absentes de la carte (ajoutées : la liste juste en 53 s)  ; Goose plein après 4 commandes : 4B passé à 32 768 tokens (+0,34 Go mesuré), puis **RETIRÉ à 10 h 40** : vérifié avec `ollama ps` pendant un `goose run`, Ollama garde 16 384 (Goose passe par l'API compatible OpenAI, qui ignore `options.num_ctx` ; signalé par l'autre session). Goose aurait cru avoir 32 768 et Ollama aurait coupé le début de ses consignes. Tout est revenu à 16 384.
- **Essayé puis retiré** : une consigne « réponds HORS-SUJET si le résultat de l'outil ne parle pas de la demande » : le 4B l'ignore (le code qui gère HORS-SUJET reste, sans coût).
- **Règle d'écriture des fiches** (`All projects\CLAUDE.md`, de Hermes) : ne jamais figer une affirmation négative, un échec non résolu ou une panne de logiciel absent ; corriger la phrase fautive au lieu d'ajouter « en fait… ».
- **Bancs** : aiguillage **97/97** avant et après, outils **26/26** ; Goose **12/14** (comme au banc de 2 h 46 ; le banc lance Goose sans oOTA, donc sans le contexte à 32 768). Échecs : `jeux-seul` (connu) et `meteo` (nouveau, rejoué : Goose relit 3 fois la même page Météocity puis s'arrête ; l'outil lit la page en 1 s ; dans oOTA, le détecteur de boucle l'arrête et passe au 8B) : à surveiller.
- **Pas fait** : idée n°43 (descriptions de fiches plus courtes, à mesurer au banc), n°44 (compter l'usage des fiches), n°45 (santé du disque : aucune fiche ni outil, réponse vague à l'essai). Aucune proposition de fiche réelle vue pour l'instant (à regarder dans `decisions.log` après quelques jours).

### 15/11/2026 (nuit, 0 h 30 → 3 h) : tous les points « À REPRENDRE après la pause » (IDEES_AMELIORATIONS.md)
- **Demande de l'utilisateur** : « ce soir tu me fais tous les sujets qui sont dans reprendre après la pause ».
- **Goose ne montre plus son brouillon (points 9, 14, 20)** : `Lancer-Goose` lance Goose avec `--output-format stream-json` et lit ses messages (outils, résultats, texte, notifications). À l'écran : UNE ligne d'état qui change sur place (`Etat-Goose` : 💭 réfléchit, ⚙ commande n, 🔍 cherche, ✍ écrit ; ~ # ? > hors de Windows Terminal), puis la réponse finale seule. `!details` montre tout le travail. L'historique garde la réponse finale (avant : les 1500 derniers caractères bruts, liste `dir` et « Exceeded auto-compact… » compris). Les contrôles de fin (lieu, fichiers annoncés, promesse) lisent la réponse finale.
- **Résumé automatique de Goose (point 15, le plus grave)** — mesuré dans sa vraie requête (`llm_request.*.jsonl`) : Goose partait avec **11 230 tokens** pour un seuil de résumé de 13 100 ; dont **18 000 caractères de liste de fiches** : les 13 fiches de **Claude** (`~\.claude\skills`, lues par Goose 1.58 sans réglage pour l'en empêcher, vu dans son code source) et les fiches d'oOTA en double (index de `.goosehints`). Le contexte ne peut pas grandir (16 384 côté Ollama ; le 8B déborde déjà à 36 % sur le processeur). Corrections : (1) `outils\masquer-fiches-claude.ps1` : une fiche « écran » du même nom dans `%APPDATA%\Block\goose\config\skills` (lu AVANT `~\.claude\skills`, et Goose garde la première fiche d'un nom) ; Claude n'est pas touché ; relancé par l'entretien du soir ; (2) index des fiches retiré de `.goosehints` (Goose les liste déjà avec leur description) ; (3) au 1er résumé, oOTA arrête Goose et répond avec les vrais résultats des commandes (`Bilan-Partiel`, 4B) : essai forcé **17 s avec une réponse honnête au lieu de 12 min sans réponse**. Départ de Goose : **11 230 → 8 850 tokens**, avec 3 outils en plus.
- **Vrais outils au lieu de fiches appelées comme des outils (point 1, idée n°33)** : extension MCP `outils\mcp-pc.ps1` (config Goose : `pc`) : `pc__localiser`, `pc__mesurer_fichiers`, `pc__inspecter_projet`. Et chaque fiche citée dans `.goosehints` porte son appel exact `load_skill name="…"` (un 1er essai avec le principe seul : le 4B appelait encore `enqueter-sur-le-pc` et `lister-jeux-installes` comme des outils ; avec l'exemple concret : 3/3).
- **Installer un projet (points 16, 17)** : outil `outils\inspecter-projet.ps1` (type, besoins, déjà installé, manquant, étapes, lancement ; 9 s sur oOTA-v2 : Symfony 7.4, il manque MariaDB, la Symfony CLI et les extensions PHP intl, gd, fileinfo ; la base est lue dans `.env.local` puis le README avant `.env`) + fiche `installer-un-projet` + règle d'aiguillage « installer / faire marcher un projet » ≠ « regarder mes dépôts » (6/6). « tu serais capable de… ? » = repérage seul puis « je lance … ? » ; le « oui / vas-y / d'accord » suivant devient la demande d'avant, à faire (`Reponse-Acceptee` ; avant, « ok » passait même pour une salutation).
- **Compliments (point 11)** : `$reCompliment` tolère les fautes et les tournures familières ; un compliment suivi d'un ordre reste un ordre (`$reOrdreApres`). 34 phrases : **18/34 → 34/34** ; ajoutées au banc d'aiguillage.
- **Sujet de la conversation (point 18)** : `Parle-De-La-Conversation` (mots en commun avec un échange où oOTA a AGI sur le PC — réponses marquées `source = 'pc'`, gardé dans la sauvegarde — ou chose faite par oOTA) passe avant Internet : « versions supprimées du jeu du serpent » reste sur le PC, « et demain à Lyon ? » reste sur Internet. Une relance automatique seulement si la phrase n'a pas de sujet à elle.
- **Vu en plus dans la conversation de 23 h 50** : « tu a tourner en rond » (un REPROCHE) était réécrit en question sur `gh pr list` → `Est-Reproche` / `Repondre-Reproche` : reconnaître, dire ce qui s'est vraiment passé (incident noté par `Lancer-Goose`), proposer une solution ; « ferme oota » / « tu peux te fermer » ferme vraiment la fenêtre.
- **Ses défauts (point 19)** : `Mes-Defauts` lit les points non réglés (sans ✅) de IDEES_AMELIORATIONS.md pour « qu'est-ce qu'on pourrait améliorer sur toi ? ».
- **Corbeille (point 12) : essayée puis retirée.** Un lanceur `shell-utf8.cs` qui définit `Remove-Item` (donc rm, del, rd) pour envoyer à la corbeille marchait aux essais (fichiers retrouvés dans la corbeille, `-ErrorAction`, Env:, dossier temporaire comme avant). Mais **Windows Defender l'a mis en quarantaine à 2 h 13** (« Trojan:Win32/Bearfoos.A!ml », détection par apprentissage automatique) : Goose ne pouvait plus lancer AUCUNE commande (« Failed to spawn shell command »), d'où 3 échecs du banc final. Ancien lanceur remis tout de suite (et son source, repris de la copie GitHub identique), Goose vérifié. Version d'essai gardée dans `outils\shell-utf8-corbeille.cs.txt`, à ne pas recompiler sans décision de l'utilisateur. Leçon : ne pas modifier le lanceur `powershell.exe` sans le faire scanner par Defender et surveiller ensuite.
- **Affichage (point 10)** : `Afficher-Texte` (tableau encadré et aligné, titres, gras en couleur, puces, dates ISO → « 14/11/2026 à 23 h 39 ») pour Goose ; `Ecrire-Morceau` pour les réponses au fil de l'eau (lignes de tableau gardées jusqu'à la fin du tableau).
- **Idées n°29, 30, 32** : plan du chef avec `faits_connus` / `faits_a_chercher` avant les étapes ; faits personnels glissés dans une demande retenus en arrière-plan (même tri que `!retiens`, jamais de mot de passe, code ou adresse) ; détecteur de boucle A-B-A-B.
- **Idée n°31** : quand une commande de Goose échoue, oOTA écrit l'aide utile (`Aide-Erreur`) dans la copie du rappel propre à CE Goose (`GOOSE_MOIM_MESSAGE_FILE`, relu à chaque tour d'après la doc de Goose ; le `rappel.md` commun n'est pas touché). Essai réel « combien de jeux ? » sans fiche : **3/3**, le 4B se corrige au tour suivant (load_skill), réponse en 42 s.
- **Vouvoiement (point 3)** : `Tutoyer` convertit les formes courantes phrase par phrase avant l'affichage (jamais dans le code ni les blocs AVANT/APRÈS) : 1/8 → 0/8.
- **Long texte collé (point 4)** : contrôle de taille vérifié en vrai (~13 190 → ~7 189 tokens, résumé juste) ; l'essai a trouvé le problème n°80 (corrigé).
- **Bancs** : Goose **10/14 (16 min) → 12/14 (10 min)** au banc propre final (les 2 échecs : Goose SEUL appelle parfois une fiche comme un outil, ce qu'oOTA rattrape maintenant, idée n°31) ; aiguillage **95/97**, puis les 2 ratés corrigés et rejoués un par un (un compliment suivi d'une demande ; un test qui citait une version du serpent supprimée vendredi) — banc complet pas relancé après ; outils **26/26** ; détection du travail renvoyé (idée n°35) sur la réponse finale : 6/7 phrases réelles (la 7e est une vraie demande d'accord avant suppression), 0 fausse alerte.
- **Pas fait** : idée n°26 (réglages Qwen temperature 0.7 / top_p 0.8) : pas mesurée cette nuit ; point 12 (corbeille) : voir plus haut.

### 15/11/2026 : idée de logo « pirate » essayée puis abandonnée

- L'utilisateur a finalement abandonné l'idée : les fichiers `logo-oota-pirate.*` et la photo modèle ont été mis à la corbeille. Le logo reste `logo-oota.*`, inchangé.

- Demande de l'utilisateur : garder l'ancien logo et en faire une variante avec un chapeau de pirate penché et une plume.
- Ajout dans `image\` : `logo-oota-pirate.svg` (le logo d'origine + un gros tricorne en cuir marron penché de 13°, bord arrière relevé, pointe avant qui descend vers l'œil, galon doré, petite tête de mort, plume rouge-orangé ; zone d'affichage agrandie à 104×104 pour que le chapeau rentre ; 2e version à la demande de l'utilisateur : chapeau plus gros et plus triangulaire ; 3e version inspirée de la photo `image\chapeau-tricorne-marron-81940.jpg` fournie par l'utilisateur : cuir marron usé vu de trois quarts, long bord avant incurvé, coin roulé en cornet à droite, couture en pointillés, rivet doré et laçage en X, plume gardée, plus de tête de mort), `logo-oota-pirate-512.png` (rendu par Edge sans fenêtre, fond transparent) et `logo-oota-pirate-256.png` (réduit par Pillow).
- L'ancien logo (`logo-oota.*`) n'est pas touché et reste celui utilisé partout (raccourci, README, tableau de bord, console).

### 14/11/2026 (soir) : les 4 idées prouvées par les essais réels, intégrées et mesurées
- **Demande de l'utilisateur** : intégrer les idées n°34 à 37 (rapport `RAPPORT_IDEES_OPEN_SOURCE.md`), après la fin des travaux de l'autre session (fini et testé à 17 h 30, coordination par messages).
- **n°35, travail renvoyé** : `$reRenvoiTravail` (« exécute-le toi-même / manuellement », « utilise l'explorateur », « pourriez-vous m'indiquer… », « impossible avec mes outils ») ajouté au contrôle de fin de Goose EXISTANT (`$rePromesseVide|$reQuestionAgir`, relance unique `Deja-Relance`). 7 phrases réelles repérées, 0 fausse alerte sur 5 réponses normales.
- **n°36, taille avant envoi** : `Estimer-Tokens` + `Ajuster-Contexte`, appelés par `Envoyer` (outils compris) et `Repondre`. Étalonné : 3,38 caractères par token en vrai, 3 dans le calcul (prudent). Trop long → retirer les plus vieux échanges, puis raccourcir le plus long message par le milieu ; consigne système et dernière demande toujours gardées ; l'historique d'origine n'est pas modifié.
- **n°34, questions simples sur le PC** : 1er essai (agent où le 4B écrit lui-même sa commande PowerShell) **mesuré en vrai : 1 juste sur 4** (« 0 fichier .md » au lieu de 18, 106 Ko au lieu de 23 Go) → **abandonné et retiré**. À la place : outil **`mesurer_fichiers`** (`outils\mesurer-fichiers.ps1`, fiche `mesurer-fichiers`) : le programme compte ; le 4B choisit seulement dossier / filtre / opération / sous-dossiers (listes fermées). Nouvelle règle d'aiguillage pour les questions chiffrées sur les fichiers (avant : « réponse directe » sans mesure, ou « chercher dans mes documents » qui tournait en rond). Essais réels **4/4 justes en 8 à 26 s** (Goose : 35 à 87 s).
- **n°37, 4B d'abord pour le code** : mesuré : écrire un code neuf avec ses tests = 4B 0/2 (erreur de syntaxe, tests oubliés ; jamais gardé, phi4 a répondu) → **limité au cas prouvé par Aider** : corriger des fichiers fournis dont les tests existent. Essai réel : `notes.py` + `test_notes.py` → **4B réussi, 5/5 tests, 31 s au lieu de 321 s** (phi4). Réponse du 4B gardée seulement si ses tests passent dans le bac à sable.
- **Bogue trouvé et corrigé** : `Fichiers-Cites` ne lisait qu'UN chemin par message (le motif avalait le 2e chemin). Bogue évité avant mise en service : `\$null` dans une chaîne entre guillemets doubles (PowerShell le vidait → motif invalide) → `` `$null ``.
- **Bancs** : aiguillage 90/90 ; outils **26/26** (3 tests `mesurer_fichiers` ajoutés au banc) ; réponses 62/63 (raté « basilic » : variation du 8B, rejoué 2 fois : 4/4) — reste un avertissement « vouvoie » sur cette question, déjà présent avant.

### 14/11/2026 (17 h 30) : fin des tests du soir + 4 corrections trouvées par les tests réels
- **Tests repris** (mémoire libre, plus d'autre banc) : bancs conversations **6/6**, réponses **63/63** (le filtre phrase par phrase de `Repondre` ne casse rien).
- **Test réel 1** « hier tu as travaillé sur un sujet, tu t'en souviens ? » : réponse en 50 s, sans « confiance »… mais **inventée** (« bouton Recommencer »). 2e échec d'une consigne « cite seulement ta liste » → **voie mesurée `travail-oota`** (sans IA) : « tu as travaillé / bossé », « tu t'en souviens », « qu'as-tu fait », « hier / cette nuit tu as… » → les notes de `oota_realisations.md` à la 1re personne + le contenu mesuré de la dernière page. Banc : « Tu as créé un jeu aujourd'hui, qu'as-tu fait ? » 70 s → 3 s, juste.
- **Test réel 2** « tu as rompu le jeu du serpent que j'ai créé pour toi » : le filet promesse → Goose a **marché**. Défauts trouvés et corrigés :
  - Goose répondait « Bonjour, tout va bien » à un vieux « comment ça va ? » du fil → `Fil-Conversation -SansBavardage` (salutations et leur réponse retirées du fil donné à Goose).
  - Goose finissait par « Je peux te l'ouvrir directement maintenant. Veux-tu ? » → `$reQuestionAgir` reconnaît « je peux + verbe d'action + maintenant / Veux-tu ? » (pas « je peux t'expliquer… Veux-tu ? », ni « si tu veux, je peux aussi… »). Détecteurs : 6/6.
  - La mémoire donnée à Goose citait des pages de banc **supprimées** (`oota_jeu_serpent_mesure_3…6`) → `Notes-Realisations` ne garde que les notes dont la page existe encore ; une demande sur un jeu / une page reçoit TOUJOURS la liste des vraies pages d'oOTA du Bureau, la plus récente d'abord.
  - 3 sessions Goose en chaîne (filets lieu + fichiers annoncés + promesse) → `Deja-Relance` : **une seule relance par demande**, quelle qu'en soit la raison.
  - Résultat : 757 s → **110 s**, une seule session, pas de compaction, bon propriétaire. Reste : le 4B a fouillé le dossier du projet (la phrase disait « dans le projet oOTA ») au lieu du Bureau, et a fini par un choix à 3 options (demande ambiguë).
- **Remarqué, pas corrigé** : pour trouver un FICHIER, Goose utilise parfois l'extension « documents » (`chercher_documents`, recherche de passages) et prend des passages du journal pour des emplacements.
- Bancs après corrections : aiguillage **90/90**, réponses famille oOTA + compliments **9/9**.
- **GitHub** : PR n°4 (branche `garder-le-sujet-et-agir`, copie anonymisée par `publier-github.ps1`), avec aussi les 4 idées de l'autre session : https://github.com/<compte-github>/oota-assistant-ia-locale/pull/4 (non fusionnée : à l'utilisateur de décider). Avant l'envoi, la vérification avait bloqué 2 commentaires « L'UTILISATEUR » en majuscules (reformulés) et une sauvegarde `banc-essai.json.avant-*` (déplacée dans `sauvegardes\`).

### 14/11/2026 (après-midi) : les 10 projets open source INSTALLÉS, essayés avec le modèle d'oOTA, puis désinstallés
- **Demande de l'utilisateur** : la veille, j'avais seulement lu le code. Il voulait que chaque projet soit vraiment installé, un à la fois, essayé, puis supprimé.
- **Méthode** : installation isolée dans un dossier temporaire (environnements Python séparés, Python 3.11 / 3.12 avec `uv` quand 3.14 ne marche pas ; programmes officiels signés pour AnythingLLM et Open Interpreter), branchée sur Ollama avec `qwen3.5:4b`, mêmes tâches pour tous (nombre de .md du dossier oOTA = 17, version de Windows, plus gros fichier des Téléchargements = 794 Mo ; questions sur 3 documents d'oOTA pour AnythingLLM et Open WebUI). Outil PowerShell en lecture seule pour les agents.
- **Résultats** (détails et tableau dans `SAVOIR_OPEN_SOURCE.md`, « Deuxième passe ») : Qwen-Agent 3/3 en 17 s (appel natif) mais 0/3 avec son format texte ; smolagents 3/3 (40 s), moins bon quand le 4B planifie ; mem0 retient dates et faits glissés mais garde les vieux faits, en anglais ; Letta ne démarre pas (27 335 tokens > 16 384) ; Aider corrige 3 bogues avec le 4B grâce aux tests ; Open Interpreter 0/6 (sandbox Windows, invente ou renvoie le travail) ; OpenHands 3/3 ; AnythingLLM et Open WebUI répondent juste sur les documents, avec sources, mais lents (réflexion non coupée, appels en plus).
- **Intégré** : consigne de Goose « ni l'ancien cmd (dir /b, find /c, findstr, wmic) » (OpenHands). Idées n°34 à 37 (agent minuscule pour les questions simples, phrases « fais-le toi-même », contrôle de la taille avant envoi, 4B d'abord pour un petit fichier testé).
- **Désinstallé et vérifié** : dossiers, données (`~\.letta`, `%APPDATA%\anythingllm-desktop`…), entrée « Programmes et fonctionnalités » d'AnythingLLM, caches pip (117 Mo) et npm (2,2 Go). Place libre sur C: : 54,5 Go (49,5 Go avant le nettoyage).
- Pièges notés : Letta a besoin de `bash` (sur ce PC, `bash` = WSL non installé) ; AnythingLLM : envoi de documents par `/api/workspace/<nom>/upload-and-embed` ; Open WebUI : la recherche Internet ne part pas par l'API.

### 13 et 14/11/2026 (nuit, matin) : le savoir de 10 projets open source d'IA locale intégré dans oOTA
- **Demande de l'utilisateur** : faire comme pour le JDR : aller chercher sur GitHub le savoir des projets d'IA locale (règles, bonnes pratiques) et l'intégrer proprement, projet par projet, en supprimant chaque copie après lecture.
- **Méthode** : copie légère (`git clone --depth 1`, rien d'installé ni d'exécuté) dans un dossier temporaire → lecture → intégration → suppression. Lus : Qwen-Agent, Goose, smolagents, mem0, Letta (`letta-code`), Aider, Open Interpreter, OpenHands (`software-agent-sdk`), AnythingLLM, Open WebUI. Tout est noté, avec la source de chaque idée, dans **`SAVOIR_OPEN_SOURCE.md`**.
- **Intégré dans `assistant.ps1`** :
  - `Verifier-Annonces` (smolagents) : Goose annonce « fichier créé C:\…\x.txt » → oOTA vérifie qu'il existe ; sinon, elle le dit et relance Goose une fois.
  - Détecteur de boucle (OpenHands) : la même action avec le même résultat 3 fois de suite → Goose arrêté tout de suite et relancé avec le modèle au-dessus (avant : 10 min d'attente). Les attentes `Start-Sleep` ne comptent pas.
  - `Lire-Json-Souple` (Qwen-Agent) : JSON des appels d'outils lu même avec ```json, virgule en trop, 'apostrophes', clés sans guillemets.
  - Outil en échec (Qwen-Agent) : l'erreur est rendue au modèle UNE fois pour qu'il corrige son paramètre ; sinon Goose prend le relais comme avant.
  - Blocs AVANT / APRÈS (Aider) : un bloc introuvable est rendu avec les VRAIES lignes du fichier les plus proches (`Lignes-Proches`, `Aide-Blocs-Rates`) ; un bloc APRÈS déjà présent compte comme appliqué ; « FICHIER ACTUEL … la seule version à jour ».
  - `!retiens` (mem0) : « hier », « la semaine dernière »… reçoivent la date du jour.
- **Nouvel outil** `outils\verifier-code.ps1` (Aider, Qwen Code) : syntaxe d'un .ps1/.py/.js/.json/.html sans l'exécuter (« VALIDE », « SYNTAXE INCORRECTE » + lignes, « ÉCHEC » si impossible). Fiche `verifier-code`, outil `verifier_code` dans `outils.json`, consigne dans `.goosehints`. Branché aussi dans `equipe\tester_code.py` : le PowerShell de l'expert, jamais vérifié avant, a maintenant sa syntaxe contrôlée (une faute → l'expert corrige).
- **Goose** (lecture de son propre code) : extension `tom` activée avec un rappel court relu à CHAQUE tour (`%APPDATA%\Block\goose\config\rappel.md`) ; `GOOSE_MAX_TOOL_RESPONSE_SIZE: 20000` (au lieu de 200 000 : une énorme sortie va dans un fichier au lieu de remplir les 16k de mémoire) ; `GOOSE_DISABLE_SESSION_NAMING: true` (un appel au modèle de moins). Consigne : commandes jamais interactives (`-Confirm:$false`, options winget, pas de `Read-Host`). Ancienne config : `sauvegardes\config.yaml.avant-open-source`, `sauvegardes\goosehints.avant-open-source`.
- **`connaissances.py`** (AnythingLLM, Open WebUI) : si le second tri dit qu'aucun extrait ne répond (et aucun nom de fichier ni mot exact), la réponse commence par « ATTENTION : aucun passage ne semble répondre vraiment… » ; chaque recherche demande de citer la source (idée n°12 faite).
- **Fiche `github-mes-depots`** : télécharger un projet GitHub pour le lire. Piège trouvé : le Git portable refuse (« error adding trust anchors … ca-bundle.crt ») → `git -c http.sslBackend=schannel clone …` ; chemins longs : `-c core.longpaths=true`.
- **Méthode Letta pour écrire les consignes** (principe + raison, pas de MAJUSCULES, exemple « Pas : … Mais : … ») ajoutée dans `Assistant oOTA\CLAUDE.md`.
- **Mesuré (banc d'essai)** : outils 23/23 → 23/23 ; aiguillage 90/90 → 90/90 ; **Goose 10/14 → 12/14** (disque : plus de boucle ; processeur : plus d'outil inventé ; documents : finit au lieu de dépasser 5 min).
- **Erreur faite puis corrigée** : l'exemple du rappel « Pas : appeler l'outil « localiser » » a fait APPELER « localiser » (test `jeux-fiche` raté). Réécrit en positif seulement → `jeux-fiche` repasse (5 tâches sensibles : 4/5). Le modèle imite les détails d'un mauvais exemple : ne jamais écrire le mauvais geste en détail.
- **Reste** : test `fichier` : Goose appelle encore « localiser » comme un outil puis se rattrape (déjà le cas avant ; idée n°33 : un vrai outil MCP). Idées n°26 à 33 dans `IDEES_AMELIORATIONS.md`. Problèmes n°77 et 78.

### 13/11/2026 (22 h 00) : Goose ne s'arrête plus sur une promesse ; tests de toutes les corrections du soir
- **Question de l'utilisateur** : « quand elle dit qu'elle va faire quelque chose, elle le fait et revient vers moi ? » Réponse honnête : seulement en réponse directe. Le détecteur de promesses n'était pas utilisé à la fin du travail de Goose (« …Voulais-tu que je le fasse ? » restait sans suite).
- **Fin de Goose** (`Lancer-Goose`) : une promesse (`$rePromesseVide`) ou une question « je le fais ? » (`$reQuestionAgir` : « veux-tu que je le fasse / cherche… », « dois-je l'ouvrir ? ») dans les 350 derniers caractères, SANS commande lancée après (`▸`, `command:`), = travail pas fini → oOTA relance Goose une fois (« fais-le maintenant, puis donne le résultat »). Même construction que le contrôle « fichiers annoncés » (smolagents) juste au-dessus. « Si tu veux, je peux aussi… » (offre en plus) n'est pas relancé.
- Réponse directe : `$reQuestionAgir` ajouté au filet (« Voudrais-tu que je cherche avec un autre nom ? » → Goose le fait). « Veux-tu que je t'explique ? » n'est pas concerné.
- `$rePromesseVide` : « je vais maintenant l'ouvrir » (pronom collé au verbe) ratait → corrigé.
- `localiser.ps1` : à note égale, la version la plus RÉCENTE d'abord (« ton jeu » ouvrait la version du 12/11, au nom plus court).
- Fiche `localiser` : la ligne « à qui » réécrite selon la méthode Letta (raison, sans majuscules, exemple « Pas : … Mais : … »).
- **Tests** : détecteurs 13/13 (après correction du « l' ») ; aiguillage des 11 cas du jour 11/11 (relances, « dessus », « tu t'en souviens », relancer / ouvrir MON jeu, « je veux le jeu que tu as créé », « ajoute une pause », bavardage) ; `localiser` : « ton jeu » → `oota_jeu_serpent_20261113_0644.html`, « mon jeu que j'ai fait moi-même » → `C:\<ancien-PC>\…`.
- **Gêne pendant les tests** : un banc Goose lancé par une autre session (`banc_identite_…_2134`) occupait Ollama en même temps → réponses réelles très lentes, durées non significatives.
- **Bancs (après la fin de l'autre banc)** : aiguillage **90/90**, outils **23/23**. Les 2 réponses réelles (question sur la nuit ; « tu as rompu le jeu… ») : **pas obtenues**, qwen3:8b n'a pas répondu en 10 min, 2 fois (le tri 4B, lui, marchait). Le PC manquait de mémoire : Claude Code a arrêté la suite des tests (bancs conversations et réponses) pour cette raison. La conversation de l'utilisateur montre la même coupure (« tu a traviller sur un projet cette nuit… » interrompue). Le gardien d'Ollama (`Repondre`) ne réagit que si le modèle n'est PAS chargé : un 8B chargé mais muet fait attendre 10 min. **À reprendre** : réponses réelles + bancs conversations / réponses, quand la mémoire est libre.

### 13/11/2026 (21 h 45) : oOTA sait À QUI est une chose (son jeu ou celui de l'utilisateur)
- **Signalé** : « aide-moi à relancer le jeu du serpent » → oOTA a ouvert le jeu que l'utilisateur a fait lui-même (`C:\<ancien-PC>\…\jeux du serpent.html`), pas le sien. Puis « je veux le jeu que TU as créé » → promesse sans action.
- **Cause 1** : la règle « ouvrir le jeu d'oOTA » commençait par `\b(ouvr|lance…)` : « RElancer », « ROUvrir », « REtrouver », « je veux le jeu… » ne passaient pas → l'outil `localiser`.
- **Cause 2** : le carnet des lieux retenait « jeu, serpent » sans savoir à qui était la chose, et `localiser` ouvrait le premier « jeu du serpent » connu.
- **Règle d'appartenance** (`Trier-Rapide`) : « le jeu », « ton jeu », « le jeu que tu as fait » = celui d'oOTA (elle ouvre sa page) ; « mon jeu », « que j'ai fait (moi-même) », « mon ancien… », « ancien PC », « programation » = celui de l'utilisateur → `localiser`. Les deux cités (« pas celui que j'ai fait, celui que TU as fait ») = celui d'oOTA. Verbes : (re)ouvrir, (re)lancer, retrouver, rejouer, « je veux le… », « donne-moi le… ».
- **`localiser.ps1`** : chaque lieu a un `proprietaire` (utilisateur / oota), deviné dans la phrase où le chemin est donné (`Proprietaire-Texte`) ; un fichier hérite du propriétaire de son dossier ; les pages `oota_*` du Bureau sont à oOTA. La recherche pénalise (−5) ce qui n'est pas au bon propriétaire et affiche « à l'utilisateur » / « fait par oOTA ». Bug corrigé au passage : le motif de chemin avalait toute la suite de la phrase (les chemins peuvent contenir des espaces), on regarde maintenant autour du chemin RACCOURCI.
- Carnet : le message d'origine de l'utilisateur a été réappris par `localiser.ps1 -Apprendre` → `C:\<ancien-PC>\programation` et `jeux du serpent.html` = « à l'utilisateur ». Copie d'avant : `sauvegardes\lieux.json.avant-proprietaire`.
- Vérifié : motifs sur 9 phrases (toutes justes) et carnet. oOTA pas relancée en test. Problème n°76.

### 13/11/2026 (21 h 15) : oOTA ne promet plus sans agir ; plus de « tu as confiance en moi ? »
- **Signalé par l'utilisateur** (conversation de 19 h 50 à 20 h 57) : « Je vais immédiatement vérifier… », « Je vais immédiatement chercher… Je te promets de retrouver la bonne version », puis rien. Et « Tu as confiance en moi, n'est-ce pas ? » à la fin des réponses : « ça sert à rien ».
- **Cause 1** : `$rePromesseVide` n'acceptait qu'une liste figée d'adverbes (« immédiatement », « t'aider à », « je te promets de » passaient). → motif général : « je vais / je te promets de » + jusqu'à 3 petits mots + un verbe d'action (`$reVerbeAction`) ; présent « je vérifie tout de suite » ; « laisse-moi vérifier ». « Je vais t'expliquer / te montrer » et « je vais bien » ne comptent pas.
- **Cause 2** : le filet était COUPÉ quand la question parlait d'oOTA (« le jeu que tu as créé ») : exactement les deux messages. → exception retirée.
- **Cause 3** : relayée à Goose, une demande sur ce qu'oOTA a fait recevait la fiche « enquête sur le PC » (→ identité Windows). → pas de fiche d'enquête dans ce cas ; Goose reçoit les 4 dernières réalisations d'oOTA (noms de fichiers).
- **« Tu as confiance en moi ? »** : aucune consigne ne le demandait, le 8B l'inventait puis le recopiait depuis l'historique. → `Repondre` affiche la réponse phrase par phrase et retire les phrases `$rePhraseInutile` (confiance, « compte sur moi »), à l'écran ET dans l'historique ; nettoyées aussi dans la conversation rechargée.
- Vérifié : motifs seulement (7 promesses / non-promesses et 3 phrases réelles : tous justes). oOTA pas relancée en test (l'utilisateur : tests plus tard). Problème n°75.
- **Remarqué, pas corrigé** : « aide-moi à relancer le jeu du serpent » → l'outil `localiser` a ouvert le jeu que l'utilisateur a fait lui-même, pas celui d'oOTA.

### 13/11/2026 (19 h 15) : une question simple sur ce qu'oOTA a fait ne part plus en enquête Goose
- **Signalé par l'utilisateur** (conversation de 18 h 31 à 18 h 51) : « hier pendant la nuit tu as travaillé sur un sujet, tu t'en souviens ? » → Goose a lancé une enquête sur l'identité Windows ; « tu as travaillé sur le sujet du jeu du serpent ? » → Goose a lu la fiche du tableau de bord et dit « fichier introuvable ». Long et hors sujet. (Ces deux demandes sont parties avec l'ANCIEN code : la fenêtre oOTA n'avait pas été relancée.)
- **Cause 1** : le correcteur de fautes (`Corriger`) a AJOUTÉ « le jeu du serpent que j'ai lancé à C:\…\oota_jeu_serpent_….html », pris dans la demande précédente, malgré sa consigne « n'ajoute rien ». → garde-fous sans IA : une correction qui ajoute un chemin, un fichier ou un lien, ou qui rallonge la phrase de plus de 50 % (+ 25 caractères), est refusée (on garde la phrase d'origine).
- **Cause 2** : « tu as travaillé », « tu t'en souviens », « hier / cette nuit tu as… » n'étaient pas reconnus comme des questions SUR oOTA (`$reSurOota`) → l'aiguilleur IA les envoyait chez Goose. → ajoutés : réponse directe avec la liste des réalisations (quelques secondes, plus d'enquête).
- La liste des réalisations note maintenant l'heure (`dd/MM/yyyy à HH:mm`) pour répondre à « cette nuit », « ce matin ».
- **Pas testé** (l'utilisateur : tests plus tard). Problème n°74.

### 13/11/2026 (18 h 50) : oOTA garde le sujet de la conversation (et n'invente plus ce qu'elle a fait)
- **Signalé par l'utilisateur** (conversation de 18 h 16) : oOTA « part dans des délires ». « Lance le jeu » puis « tu as pu voir ? » → elle reparlait des dépôts Git ; la question « les dernières améliorations que tu as faites dessus ? » a été coupée.
- **Cause 1** : Goose reprenait (`--resume`) toujours la MÊME session, rechargée même le lendemain depuis `memoire_conversation.json`. Elle accumulait toutes les vieilles demandes et, après une compaction, le 4B y répondait de nouveau. → `Lancer-Goose` : **session neuve à chaque demande** ; oOTA lui donne un fil court (`Fil-Conversation`, 4 messages) marqué « déjà traité, n'en parle pas » + « réponds UNIQUEMENT à cette demande ».
- **Cause 2** : une suite (« dessus », « là-bas », « ça ») ou une relance n'était réécrite (`Question-Autonome`) que pour Internet. → réécriture faite **avant le tri**, pour toutes les voies (`$reSuite`, sauf bavardage et compliments). Les **relances** (« tu as pu voir ? », « tu ne m'as pas répondu », « alors c'est fait ? », `$reRelance`) reprennent la dernière vraie demande **sans IA** : le 4B choisissait une demande plus ancienne malgré 2 consignes différentes.
- **Cause 3** : « améliorations que tu as faites » : `$reSurOota` ne reconnaissait pas « faites » → partait sur Internet. Terminaisons ajoutées ; `Besoin-Info` sait qu'une question sur ce qu'oOTA a fait = « aucun ».
- **Cause 4** : le 8B a inventé ses améliorations (menu, niveaux, son…), même avec une règle « n'invente pas ». La liste des réalisations ne disait pas CE QUI avait changé. → nouvelle voie mesurée `changements-realisation` (sans IA, 8 s au lieu de 35) : compare les 2 dernières versions de la page (`Fonctions-Page` : vies, pause, record, score, niveaux, vitesse, son, tactile) et cite les vraies demandes. Chaque page enregistrée note désormais sa demande (220 caractères) et son contenu vérifié.
- **Trouvé en testant (pré-existant)** : « ajoute une pause au jeu que tu as fait » → discussion → « j'ai ajouté une pause » (faux). `$reAgirFort` ne connaissait pas ajoute / améliore / enlève / retire / intègre / refais → ajoutés : la demande part maintenant vers l'action. Puis (19 h) : un ordre de modifier SA page (« ajoute… au jeu que tu as fait », « corrige ton serpent ») cite elle-même sa page du Bureau (celle de « lance le jeu ») et part en **mode modification de l'expert** (blocs AVANT / APRÈS testés), plus chez Goose `creer-page-web` qui réécrivait tout. **Pas encore testé** (à la demande de l'utilisateur : tests plus tard), ni la session Goose neuve en vrai.
- Vérifié (`-Test`, copie de la conversation) : relance « <ancien-PC> » → bonne demande ; « alors c'est fait ? » (photos) → bonne demande ; « dernières améliorations… dessus » → réponse mesurée exacte ; « sinon comment ça va ? », « pourquoi le ciel est bleu ? », « merci pour tes améliorations », « qu'est-ce que tu as fait aujourd'hui ? » : aiguillage inchangé. Problèmes n°71 à 73.

### 13/11/2026 (17 h 00) : oOTA répond plus vite (consigne courte, préchauffage du tri) ; PR sur GitHub
- **Mesure** (`OOTA_CHRONO=<fichier>` : chaque appel d'IA est noté avec l'étape, le modèle, le temps de lecture et d'écriture) : pour une vraie question, le 8B passait 14 s à LIRE sa consigne (3 200 tokens : identité, profil, réalisations) pour écrire 100 tokens, et le tri (4B) rechargeait le modèle et relisait 2 450 tokens à chaque question.
- **Consigne courte** pour une question qui ne parle ni de l'utilisateur, ni d'oOTA, ni du projet : réponse du 8B 33 → 15-19 s.
- **Préchauffage du tri** (idée de l'utilisateur, « chaque IA son tour ») : après chaque réponse, pendant que l'utilisateur lit, oOTA recharge le 4B en arrière-plan et lui fait lire la consigne du tri (`Prechauffer-Tri`, `Consigne-Classer`). Tri suivant : 11-14 s → 3 s. En session : ~50 s → ~20-25 s par vraie question.
- Vérifié : aiguillage 90/90, outils 23/23, conversations 6/6, réponses 61/63 puis relances (« bonne nuit » OK ; « Bravo, j'ai réussi mon examen ! » réussit une fois sur deux : le 8B répond parfois « merci, j'en suis fier », pré-existant, consigne complète).
- **GitHub** : `publier-github.ps1` (accord de l'utilisateur) exclut `memoire_conversation.json` (conversations) et masque le dossier de l'ancien PC et le surnom ; le fichier des consignes s'appelle maintenant `CONSIGNES.md` (son ancien nom contenait le prénom). PR : https://github.com/<compte-github>/oota-assistant-ia-locale/pull/3 (branche `vitesse-equipe-code`, non fusionnée : à l'utilisateur de décider).

### 13/11/2026 (14 h 50) : 8B compressé pour les questions de tous les jours : mesuré, pas adopté
- `assistant.ps1` : `OOTA_MODELE_RAPIDE` et `OOTA_MODELE_8B` (variables d'environnement) permettent de MESURER un autre modèle sans rien changer ; par défaut, rien ne change (qwen3.5:4b et qwen3:8b). Copie : `sauvegardes\assistant.ps1.bak-8b`.
- Banc des 63 questions : 8B normal 63/63, moyenne 21,5 s ; **qwen3:8b-q3 à la place du 8B : 63/63, aucun gain** (questions passant par le 8B : 38,1 s → 39,7 s).
- **Cause mesurée** : le 4B (tri) et le 8B (réponse) ne tiennent pas ensemble dans 6 Go ; chaque changement de modèle coûte **7 à 19 s de chargement**, et une vraie question en fait deux.
- Essai « un seul modèle pour tout » (qwen3:8b-q3 trie ET répond, plus aucun échange) : 63/63, vraies questions plus rapides (38,1 → 27,5 s) mais questions simples bien plus lentes (20,6 → 57,3 s : 4 à 5 appels d'IA par question, chacun plus lent avec un 8B) ; moyenne 25,7 → 38,1 s. **Pas adopté.**
- Piste suivante : réduire le NOMBRE d'appels d'IA par question (tri, correction, besoin d'info, juge) plutôt que changer de modèle.

### 13/11/2026 (12 h 15) : équipe de code « 8B compressé d'abord, phi4 en renfort » ; Ollama se débloque seul
- **Demande de l'utilisateur** : « phi4 est lent, propose mieux ». Accord pour installer qwen2.5-coder:7b et une version compressée du 8B (noté dans `CONSIGNES.md`).
- **Installés** : `qwen2.5-coder:7b` (4,7 Go) et `hf.co/unsloth/Qwen3-8B-GGUF:Q3_K_M` (4,1 Go), copié sous le nom court **`qwen3:8b-q3`** (`ollama cp`, sans place en plus).
- **Nouveau banc** `amelioration\banc-code.ps1` : les 6 vraies pages cassées de la nuit (`amelioration\banc-code\`), avec la vraie consigne, la vraie fonction `Appliquer-Modifs` et le testeur d'oOTA. Rapports `amelioration\rapports\code-*.md`. Résultats (page réparée sans fonction perdue) :

| Modèle | Réparées | Temps total | Vitesse |
|---|---|---|---|
| phi4:14b (1 correction) | 3/6 | 76 min | 2,5 tokens/s |
| qwen3:8b (1 correction) | 1/6 | 16 min | 5,7 tokens/s |
| qwen2.5-coder:7b (3 corrections) | 1/6 | 43 min | 13 tokens/s (réécrit toute la page) |
| qwen3:8b-q3 (3 corrections) | 3/6 | 11 min | 12 tokens/s |
| **qwen3:8b-q3 puis phi4 (équipe)** | **5/6** | 50 min | |

- **Branché dans oOTA** : `experts.json` (expert code : `"modif": "qwen3:8b-q3"`) ; en mode modification, le 8B compressé fait les 3 premières réponses, puis phi4 reprend la page là où elle en est (ou plus tôt s'il n'y a pas de progrès). Copie : `sauvegardes\experts.json.bak-equipe`.
- **Ollama coincé (3e fois)** : une demande attendait sans fin, le modèle n'était jamais chargé. `Repondre` surveille maintenant l'attente : si après 2 min 30 le modèle demandé n'est pas dans `/api/ps`, oOTA redémarre Ollama et renvoie la demande (une fois).
- **Testeur** : une erreur de syntaxe donne maintenant la ligne fautive, ses voisines et le compte des accolades (3 corrections perdues à chercher à l'aveugle).
- **Mesure réelle (13 h 30)** : oOTA en vrai (`assistant.ps1 -Question`, une demande par page) sur les 6 pages du banc : **4/6 réparées en 64 min** (1,3 à 15 min par page réparée). Avant l'équipe : phi4 seul 3/6 en 76 min sur le banc, et 64 à 98 min par essai la nuit. Deux réglages ont été nécessaires : consigne courte pour l'expert en mode modification (sans identité, profil ni heure), et phi4 seulement après les 3 réponses du 8B compressé. Restent ratées : « touche autre qu'une flèche » et « écouteurs qui s'accumulent ».
- Bancs : aiguillage 90/90, outils 23/23. qwen2.5-coder:7b n'apporte rien : **supprimé** avec l'accord de l'utilisateur (13/11, 13 h 45, 4,7 Go libérés).

### 13/11/2026 : carnet des lieux, entrée JDR retirée
- L'utilisateur a fait supprimer le dossier `JDR\` (jeu « Passe des Loups », envoyé à la corbeille). Son entrée a été retirée de `connaissances\lieux.json` pour qu'oOTA n'indique plus un dossier disparu. JSON vérifié.

### 13/11/2026 (7 h 20) : tâche G terminée, le serpent d'oOTA est fini
- **Essai 6** (6 h 14 à 6 h 44, 30 min) : vies, « Vie perdue », remise au centre et pause corrigées par petites modifications. 3 corrections perdues à cause de **mon testeur** : il prenait « Vie perdue » pour « Game Over » (mot « perdu »). Corrigé.
- Deux défauts réels restaient (vus en rejouant la page dans ma tête) : le meilleur score lu une seule fois (`const`), qui pouvait baisser ; « Vies : 0 » affiché au début de la nouvelle partie. Le testeur les repère maintenant, sans fausse alerte sur 60 pages de l'utilisateur.
- **Essai 7** (6 h 50 à 7 h 11, 21 min) : **réussi**. Même fichier mis à jour (`oota_jeu_serpent_20261113_0644.html`, ancienne version dans `sauvegardes\pages\`). Le jeu a : 5 vies, la pause (Espace / Échap), le score, le meilleur score gardé, la vitesse qui augmente, rien ne bouge avant une flèche. Tous les tests et parties rejouées passent.
- **Application des blocs améliorée** (`Appliquer-Modifs`) : phi4 écrit ses blocs AVANT de mémoire (commentaires sautés, passages éloignés collés, lignes omises). oOTA ignore maintenant les commentaires, applique un bloc paragraphe par paragraphe, et à défaut remplace seulement les lignes qui changent (chacune trouvée une seule fois). Un passage seulement « ressemblant » a été essayé puis refusé (accolade perdue). Rejouée sur la vraie 1re réponse de l'essai 7 : 2 blocs sur 2 au lieu de 0, page juste dès la 1re réponse (~9 min au lieu de 21).
- Bilan de la tâche G : essais 1 à 4 (tout réécrire) de 64 à 98 min sans finir ; essais 5 à 7 (petites modifications) de 21 à 30 min, jeu fini. Bancs : 90/90, 23/23.

### 13/11/2026 (7 h 30) : oOTA trouve elle-même les lieux et les retient (outil localiser)
- **Demande de l'utilisateur** : « depuis le début, oOTA me dit "je n'arrive pas à aller là-bas", et Claude lui donne juste le lien. Il faut trouver pourquoi elle ne trouve pas les chemins, pourquoi elle n'enregistre pas l'info, pourquoi elle ne cherche pas sur Internet, et faire une correction globale. » Règle ajoutée dans `All projects\CLAUDE.md` et `CONSIGNES.md` : une erreur d'oOTA se corrige à la cause, jamais par un correctif local.
- **Causes trouvées** (journaux de conversations) : 1) aucune mémoire des lieux : un chemin donné ou trouvé était perdu (conversation effacée après 24 h ; seuls quelques chemins écrits à la main par Claude dans `.goosehints`) ; 2) recherche faible : la carte du PC ne connaît que les programmes, et Goose 4B tapait un Get-ChildItem avec le mot mal écrit puis abandonnait (« Pourriez-vous me dire le chemin du dossier où se trouvent vos jeux ? », 10/11) ; 3) Internet jamais utilisé pour trouver un site ; 4) aucun filet contre une réponse qui demande le chemin.
- **Correction globale** :
  - `outils\localiser.ps1` : cherche dans l'ordre le **carnet des lieux** (`connaissances\lieux.json`), l'**index Windows** (< 1 s), un **index de tout le disque** (`connaissances\index_disque.txt`, ~300 000 chemins, refait en arrière-plan s'il a plus d'un jour, ~1 min), la carte du PC, puis **Internet** (si c'est un site ou si rien de bon sur le PC). Tolère les fautes (accents, lettres doublées : « programation »). Le meilleur résultat net est **retenu** dans le carnet. Options : `-Action ouvrir` (dossier, document ou site ; jamais un programme ou un script), `-Retenir`, `-Apprendre`, `-Liste`, `-Indexer`.
  - Carnet rempli au départ : Bureau, Documents, Téléchargements, Images, Musique, Vidéos, projet oOTA, All projects, fiches, `C:\<ancien-PC>`, `C:\<ancien-PC>\programation`, JDR (12 lieux) + les chemins déjà donnés dans les anciennes conversations.
  - `assistant.ps1` : tout chemin ou lien écrit par l'utilisateur est retenu (`Apprendre-Lieux`) ; tri rapide « où est / va dans / le chemin / le lien / retrouve mon dossier… » → outil `localiser` ; la règle « où est ton jeu » ne prend plus « mes jeux » ; filet `$reDemandeLieu` : une réponse directe qui demande un chemin ou dit « je ne trouve pas » part chez Goose avec la fiche `localiser`, et si Goose finit ainsi, oOTA lance elle-même `localiser.ps1` et relance Goose une fois avec les emplacements trouvés.
  - `outils.json` : outil `localiser` ; fiche `localiser` ; `.goosehints` : la règle « ne demande jamais » pointe vers `localiser.ps1`.
- **Vérifié** : « mes jeux du serpent dans programation » → `C:\<ancien-PC>\programation\pro jeu\jeux du serpent.html` (+ les 3 de `jeux programer`) en 22 s ; « mon cours sur l'élocution » → `C:\<ancien-PC>\Cours Elocutions` ; « site de la caf » → https://www.caf.fr/ ; aiguillage de 7 phrases correct. Banc d'aiguillage : 87/90, les 3 ratés = l'aiguilleur IA bloqué 120 s par Ollama (phi4 coincé en « Stopping… » dans une autre session) ; refaits ensuite : 3/3 → 90/90.
- **Testé de bout en bout** (après fermeture de l'ancienne fenêtre oOTA qui bloquait Ollama) : « ou sont mes jeux du serpent dans programation ? » → outil localiser, réponse juste en 24 s, sans demander de chemin ; « le lien du site de la caf » → https://www.caf.fr/ en 20 s. Défaut trouvé et corrigé : oOTA disait « j'ai retenu ces liens » alors que rien n'était enregistré → le script écrit maintenant toujours « RETENU » ou « PAS retenu, ne dis pas que tu l'as retenu », et un site demandé est retenu (2e recherche : trouvé dans le carnet). Action « chercher » renommée « trouver » (le mot était masqué à l'écran et l'outil passait pour « modifie le PC »).

### 13/11/2026 (6 h 40) : consignes de l'utilisateur notées à la racine, oOTA corrige par petites modifications
- **Remarque de l'utilisateur** : depuis la veille, Claude Code gardait une méthode qui ne marchait pas (oOTA réécrivait tout son jeu à chaque essai, 30 à 98 min, et les erreurs se déplaçaient). « Il faut avancer, et qu'oOTA soit performante à la fin du mois. »
- **Nouveau** : `CONSIGNES.md` (les consignes importantes, datées) et `CLAUDE.md` à la racine du projet, qui demande de les lire à chaque session et d'en ajouter (ou de demander s'il faut les noter).
- **Mode modification** (`assistant.ps1`, branche expert) : pour corriger ou améliorer une page qui existe, l'expert écrit seulement des blocs AVANT / APRÈS ; oOTA les applique (`Appliquer-Modifs`), reteste, et renvoie seulement les défauts restants (4 corrections au plus). Fichier incomplet (« ... ») refusé ; même défaut qui revient = alerte à l'expert ; réussite = même fichier mis à jour, ancienne version dans `sauvegardes\pages\`. Essai 5 : **24 min au lieu de 64 à 98**, 6 modifications sur 6 appliquées.
- Testeur : messages plus clairs (« à CHAQUE mort, même quand il reste des vies »), « Game Over » avec des vies restantes, vies négatives. Bancs : 90/90, 23/23. Essai 6 en cours.

### 13/11/2026 (5 h 30) : tâche G, essais 3 et 4 : le testeur apprend à jouer des parties entières
- **Essai 3** (2 h 30 à 3 h 36, 64 min, même demande qu'à l'essai 2) : oOTA lit enfin les bons fichiers (sa page de 0 h 44 et tes 2 jeux). 1er test raté (« la boucle ne tourne jamais »), corrigé par phi4 à la 1re correction : `oota_jeu_serpent_20261113_0336.html`, test **réussi**, page ouverte. Pause et meilleur score repris. **Mais**, en jouant la partie dans ma tête : les vies ne baissent plus, après une mort la flèche relance le serpent contre le même mur, et Espace deux fois avant de jouer = Game Over.
- **oOTA améliorée** : `tester_web.js` rejoue des parties **à neuf** (un 2e passage du testeur par partie) : « pause puis reprise avant de jouer » et « foncer dans le mur, puis rejouer, jusqu'à la fin des vies ». Il voit maintenant : vies qui ne baissent pas, serpent pas remis au départ, vies remises à 5 à chaque mort, écouteurs ajoutés à chaque mort. Aucune fausse alerte sur ton jeu de 2022 ni sur la page de 0 h 44 (vies justes). Aiguillage : un nom de fichier seul + « vérifie / corrige » → expert code (cas ajouté, **90/90**).
- **Essai 4** (3 h 42 à 5 h 14, 92 min) : « Vérifie ton serpent (…0336.html) et corrige-le s'il a des défauts. Garde les vies, la pause et le meilleur score. » Le nouveau testeur a trouvé les défauts, phi4 en a corrigé une partie, puis qwen3:14b a fait la dernière correction : test réussi (`…0514.html`), mais encore des erreurs : `gridRow起点` (caractères chinois dans le code), vies remises à 5 à chaque mort.
- **oOTA améliorée** : le testeur repère les caractères chinois ou japonais dans le code ; tous les défauts sont donnés à l'expert d'un coup ; **une page citée est testée AVANT d'être donnée à l'expert** (il sait tout de suite ce qui ne va pas) ; pour une page web, moins de défauts = progrès (avant, qwen3:14b reprenait toujours la dernière correction, même quand phi4 avançait). Fiche `creer-page-web` : leçon sur les vies et la pause.
- Bancs : aiguillage 90/90, outils 23/23. **Essai 5 lancé à 5 h 30.**

### 13/11/2026 (2 h 35) : tâche G, essai 2 raté, 3 causes corrigées dans oOTA
- **Essai 2** (0 h 47 à 2 h 25, 98 min) : « Ton serpent marche bien, mais une touche qui n'est pas une flèche me fait perdre une vie, et tu n'as pas repris la pause ni le meilleur score de mes jeux. Corrige ton jeu. » Résultat : `oota_jeu_serpent_20261113_0225.html`, **raté** (3 tests ratés, page enregistrée mais pas ouverte). Le jeu ne démarre plus, les vies ont disparu, `checkBestScore()` n'existe pas.
- **Cause 1 : mauvais fichiers lus.** oOTA a lu `jquery.storageapi.js`, `jquery.color.js`, `list.js` (projet d'arabe, dossier « vocabjs retouche » : le mot « touche » de la question) au lieu de tes deux jeux, et pas sa propre page (nom sans chemin, et lue en dernier, après la limite de 30 Ko). Corrigé dans `Fichiers-Cites` (problème n°67). Vérifié : la même question lit maintenant sa page `…0044.html`, `jeu du serpent.js`, `jeu du serpent1.html`, `jeux du serpent.html`, `serpent.css` (23 Ko).
- **Cause 2 : le testeur ne voyait pas ces erreurs** et restait bloqué 30 s. `tester_web.js` repère maintenant les écouteurs qui s'accumulent, une fonction appelée mais jamais écrite, une boucle de jeu qui ne démarre jamais (les 3 défauts de la page de 2 h 25, en 70 ms). Aucune fausse alerte sur 63 pages et scripts (Bureau et `C:\<ancien-PC>\programation`). `tester_code.py` : un blocage devient un échec expliqué (problème n°68).
- **Cause 3 : la correction réécrivait tout le jeu.** La demande de correction dit maintenant à l'expert ce que sa page contient déjà (vies, pause, meilleur score…) et de les garder. Fiche `creer-page-web` : 2 leçons (écouteurs une seule fois ; fonctions écrites et boucle vraiment lancée).
- Bancs : aiguillage 89/89, outils 23/23. Copies : `sauvegardes\*.bak-nuit2-G2`. **Essai 3 lancé à 2 h 30** (même demande).
- À noter pour l'utilisateur : l'expert phi4:14b a mis **35 min** pour sa première réponse (prompt d'environ 10 000 tokens, en grande partie sur le processeur). C'est le point faible pour les gros travaux de code.

### 13/11/2026 (1 h 15) : tâche G, oOTA améliore son serpent elle-même
- **Essai 1** (0 h 20 à 0 h 44) : ta demande de 22 h 05, redonnée mot pour mot à oOTA, en vrai. Aiguillage → expert code (phi4:14b). oOTA lit 5 fichiers (23 Ko). Réponse en **1 427 s** (contexte de 16k, 14B à moitié sur le processeur), test du faux navigateur réussi. Page enregistrée et ouverte : `Bureau\oota_jeu_serpent_20261113_0044.html`. Elle a repris les **vies** (ton jeu de 2022) et ajouté une **vitesse qui augmente**. Elle n'a pas repris la **pause** (tes 2 jeux) ni le **meilleur score** (ton jeu de 2019).
- **Erreur trouvée en relisant** (Claude Code n'a pas touché au jeu) : une touche qui n'est pas une flèche (Maj, Espace) lance la partie avec un serpent immobile qui « se mord » → une vie perdue sans rien faire. L'ancien `Jeu du serpent (oOTA).html` avait déjà ce défaut (fin de partie).
- **oOTA améliorée pour ne plus refaire cette erreur** :
  - `equipe\tester_web.js` (copie `sauvegardes\tester_web.js.bak-nuit2`) : nouvelle étape 6 a. Au départ, il appuie sur Maj et laisse tourner 4 tours. Il surveille le compteur de vies (« Vies : 4 ») et le message de fin. Vérifié : il voit maintenant le défaut dans les 2 serpents d'oOTA, et ton jeu de 2022 passe toujours.
  - Fiche `creer-page-web`, « Leçons apprises » (lues par l'expert) : seules les flèches démarrent le jeu, rien ne bouge tant que la direction vaut 0,0 ; s'inspirer d'autres jeux = lister leurs bonnes idées (vies, pause, meilleur score…) puis dire lesquelles on reprend.
- **Essai 2** (1 h 15) : oOTA reçoit la remarque comme l'utilisateur la ferait (« quand j'appuie sur une touche qui n'est pas une flèche, je perds une vie ; tu n'as pas repris la pause ni le meilleur score de mes jeux »), sans indication de code.

### 13/11/2026 (0 h 15) : nuit de tests, 3e lot : oOTA lit les fichiers qu'on lui montre (tâche G)
Banc des réponses après les 2 premiers lots : **63/63** (54/59 au départ, 4 cas ajoutés). Météo lente : 177 s.
Tâche de l'utilisateur retrouvée (22 h 05) : « va voir C:\<ancien-PC>\programation, mes deux jeux du serpent, inspire-t'en pour améliorer celui que tu as créé ». oOTA avait répondu « je vais y jeter un œil, je reviens tout de suite » sans rien lire, 2 fois (problème n°63).
- **`Fichiers-Cites`** (lecture seule) : retrouve les chemins cités, même avec des espaces (« C:\<ancien-PC>\… »). Dans un dossier, elle choisit les fichiers texte ou code dont le chemin contient les mots de la question (« serpent »), sans polices ni fichiers .min. Elle ajoute la page d'oOTA pour « améliorer celui que tu as créé ». 6 fichiers et 30 Ko au plus, 12 Ko par fichier. Pour la tâche : `pro jeu\jeux du serpent.html`, `pro jeu\serpent.css`, `jeux programer\jeu du serpent.js`, `jeu du serpent1.html` et `Jeu du serpent (oOTA).html` (23 Ko).
- **Aiguillage** : chemin cité + code, jeu ou page + inspirer, améliorer, analyser, corriger… → expert code, qui reçoit les fichiers. Contexte de l'expert passé à 16k pour cette fois (`$script:ctxExpert`, remis à zéro à chaque demande). L'historique ne garde qu'un résumé (« oOTA a lu : … »).
- **`$rePromesseVide`** : « je vais aller jeter un œil / je reviens tout de suite / j'y vais / je m'en occupe… » sans outil → oOTA passe la main à Goose, comme `$reBaisseLesBras`.
- Bancs : aiguillage 89/89, outils 23/23.

### 12/11/2026 (23 h 55) : nuit de tests, 2e lot (conversations, messages incompréhensibles)
- **Messages incompréhensibles** (piste de l'autre session : « tu peut oi » → 125 s puis une réponse vide) : `Est-Incomprehensible`. Message de 4 mots maximum, sans verbe d'action ni mot de question, avec un mot inconnu du correcteur Windows (`OotaOrtho`), et qui n'est ni une réponse à une question d'oOTA ni le nom d'un programme de la carte du PC → réponse immédiate « je n'ai pas compris « … ». Tu peux reformuler ? ». Vérifié : « tu peut oi », « qsdf », « hmm », « jsp » → reformuler ; « vlc », « lance steam », « bof », « pas mal », « d'accord » → inchangés.
- **Nouveau banc des conversations** (`amelioration\banc-conversations.ps1`, 6 scénarios en plusieurs tours dans une même fenêtre) : 5/6 → **6/6**.
  - `Question-Autonome` : une question de SUITE qui part sur Internet est d'abord réécrite pour se comprendre seule. « Et combien d'habitants elle a ? » → « Combien d'habitants Rome a-t-elle ? » : 181 s → 41 s, et la bonne recherche.
  - « Je voulais dire : … », « en fait… », « plutôt… », « pardon, … » sont retirés avant le tri : « je voulais dire : quelle heure est-il ? » → l'heure en 4 s, au lieu d'Internet.
- **Juge** : règle sûre contre le vouvoiement (vous, votre, souhaitez, voulez… hors citations) → le 8B reprend. Pas visible en simulation, où le juge des compliments est coupé.
- **Vitesse du 8B** : `ollama ps` le montre à 30 % sur le processeur (6,0 Go pour 6 Go de carte graphique). Avec num_ctx 4096 : 11,5 tokens/s au lieu de 10,6, donc rien changé. Piste pour l'utilisateur : une version plus compressée du 8B (installation, pas faite la nuit).
- **Bancs** : aiguillage **89/89**, outils 23/23, conversations 6/6.

### 12/11/2026 (23 h 40) : nuit de tests, 1er lot (PLAN_NUIT_2.md)
Scores de départ (22 h 22 à 23 h 06) : aiguillage 78/78, outils 23/23, **Goose 11/14**, juge 61/62, nouveau **banc des réponses 54/59** (`amelioration\banc-reponses.ps1` + `.json` : 59 vraies questions en simulation, mots attendus, vouvoiement, « mon capitaine », temps).
- **Heures** (« je pars à 14 h, le trajet dure 2 h 45 ») : l'expert maths deepseek-r1:14b répondait **17 h 45** en 89 s. Nouvelle fonction `Calculer-Heure` : sujet `mesure` `heure`, calcul par le PC (arrivée, fin, départ « à quelle heure partir », lendemain). Vérifié sur 5 cas (16 h 45, 22 h 45, 16 h 40, 8 h 30 le lendemain, 9 h 45).
- **Matériel** : « quelle est ma carte graphique ? », « combien de RAM j'ai ? », « quel processeur j'ai ? » partaient en enquête Goose (environ 40 s). Nouveau sujet `mesure` `materiel` (`$reMateriel`) : modèle du PC, processeur, RAM totale, carte graphique avec sa mémoire (nvidia-smi), Windows, en environ 1 s. « Est-ce que ma carte graphique suffit pour jouer à… » reste une enquête. **Décision prise sans l'utilisateur**, à confirmer : le banc attendait une enquête Goose pour ces 2 questions (choix du 11/11), il attend maintenant la mesure.
- **Questions de cours** (`$reQuestionCours` : « différence entre », « c'est quoi la… », « à quoi sert »…) : plus d'enquête sur le PC. « Différence entre la RAM et le disque dur » → réponse directe du 8B.
- Libellé « Réponse directe » : le bavardage affichait « qwen3:8b » alors que le 4B répondait (il utilise maintenant `$estBavardage`).
- **Goose** (`.goosehints`, copie `sauvegardes\goosehints.bak-nuit2`) : Goose 1.58 ajoute une section « # Skills » d'environ 4 270 tokens (ses fiches + les 13 skills en anglais de Claude dans `~\.claude\skills`), même avec l'extension Skills désactivée, et le 4B appelait le nom d'une fiche comme un outil (« outil inexistant »). Une règle en tête de `.goosehints` dit maintenant quels sont ses vrais outils et qu'une fiche se lit avec `load_skill`. Les skills de Claude sont signalés comme « pas pour toi ». page-web et jeux-seul passent ; processeur rate encore parfois (Goose se rattrape au tour suivant).
- **Bancs après** : aiguillage **87/87** (9 cas ajoutés), outils 23/23.

### 12/11/2026 (22 h 20) : vraies questions rejouées, étape 4 mesurée
Demande de l'utilisateur : tester oOTA avec de vraies questions et faire l'étape 4 de `PLAN_DEBROUILLARDE.md` (retirer les règles de mots-clés).
- **Étape 4 mesurée puis abandonnée** : `OOTA_SANS_MOTS_CLES=1` (nouvel interrupteur au début de `Trier-Rapide`) coupe toutes les règles. Banc d'aiguillage : **60/78** sans elles, contre **78/78** avec, et ~3,3 s de tri au lieu de 0 s. Ratés sans règles : heure, date, calculs, disque, batterie, RAM, lenteur, création de jeux, maths, « comment je m'apèlle ». Les règles sont utiles : on les garde.
- **Vraies questions de la journée rejouées** (`-Simuler`) : « salut tu peut me lancer le jeux » → ouvre le jeu, 3 s ; « Quelle jeu tu as créé ? » et « Tu as créé un jeu aujourd'hui… » → réponse juste du premier coup, 33 s ; météo de Marseille → Internet, 27 s.
- **Corrigé** : « sinon comment ça va ? » prenait 38 s (8B) et proposait « approfondis ». `$bavardage` / `$estBavardage` acceptent un petit mot devant (sinon, et, bon, alors, ben, du coup) ; la ligne « approfondis » ne s'affiche plus pour « comment ça va / comment tu vas ». **Vérifié** : 11 s, sans la ligne ; banc 78/78.
- **Reste** : « tu peut oi » (message incompréhensible) met 125 s pour une réponse polie mais vide ; mieux vaudrait demander tout de suite de reformuler.

### 12/11/2026 (21 h 50) : llama2:13b supprimé, sauvegardes rangées
Accord de l'utilisateur sur l'étape 3 de `PLAN_DEBROUILLARDE.md` (il l'avait refusée le 11/11).
- **`llama2:13b` supprimé** (`ollama rm`) : 42,5 → 49,4 Go libres sur C:. L'agent **Critique** de l'équipe est maintenant **`gemma4:12b`** (`equipe\roles.json`). Test `--tester-modele gemma4:12b` : répond en français, 4,2 tokens/s (llama2 : 3 à 3,6). Aussi retiré de `equipe\installer_modeles.ps1`, `INSTALLATION.md`, `equipe\LISEZ-MOI.md`. **Pas testé** : une mission `!equipe` complète avec la nouvelle critique.
- **Sauvegardes** : les 15 fichiers `*.bak*` de la racine du projet (10 d'`assistant.ps1`, plus `experts.json`, `outils.json`, `oota_identite.md`, `IDEES_AMELIORATIONS.md`) déplacés dans **`sauvegardes\`**. `publier-github.ps1` exclut ce dossier (sinon il serait parti sur GitHub). Les `.bak` de `equipe\` n'ont pas bougé.

### 12/11/2026 (22 h 20) : code qui plante → expert code ; questions pratiques → 8B
- **`Trier-Rapide`**, au début : un script, du code ou un langage (python, powershell…) + plante / bug / erreur / crash / ne marche pas → expert code. Avant, « mon script python plante au démarrage » partait chez Goose (fiche lenteur du PC). « Steam plante au démarrage » va toujours chez Goose.
- **`Trier-Rapide`**, en dernier : `$rePratique`, question pratique courte (« quel est le meilleur moment pour… », « quand faut-il… », « comment enlever / nettoyer / cuire… », « combien de temps faut-il… »), sans avis, comparaison, détail, prix, actualité ni sujet PC → réponse directe (8B), sans tri IA. Même garde-fou après l'aiguilleur IA (expert → simple). Avant, « meilleur moment pour planter des tomates » → expert 14B (plusieurs minutes).
- Les tomates partent quand même sur Internet : l'étape « Débrouillarde » (`Besoin-Info`, ajoutée par une autre session) juge que la réponse dépend de la région. C'est voulu, pas touché.
- **Vérifié** : banc d'aiguillage **78/78** ; « comment enlever une tache de vin sur un tapis ? » et « combien de temps pour cuire un œuf dur ? » → 8B (0,03 s de tri) ; « comment faire une capture d'écran ? » → Goose ; « que penses-tu du télétravail ? » et « compare Python et JavaScript » → toujours l'expert.

### 12/11/2026 (21 h 35) : oOTA débrouillarde, analyse du projet et « approfondis »
Demande de l'utilisateur : « on s'est éloigné de ce que je voulais : une IA débrouillarde qui va chercher l'information ; pourquoi on n'utilise presque jamais les autres modèles ? ». Analyse + plan dans **`PLAN_DEBROUILLARDE.md`** (problème n°65).
- **Analyse** : par défaut, une vraie question recevait une réponse directe SANS aucun outil (elle n'allait chercher que sur des mots-clés précis ou si le modèle écrivait `[AGIR]`) ; 64 problèmes corrigés presque tous par une règle de mots-clés de plus ; les modèles 14B répondent à moins de 10 % des demandes, car sur 6 Go de carte graphique ils tournent à 3 ou 4 mots/s (2 à 5 min par réponse) et ne sont appelés que par des mots précis.
- **`assistant.ps1`**, `Besoin-Info` : avant une réponse directe (sauf bavardage, compliment, question sur oOTA, `!simple` / `!modele`), le 4B décide en JSON : `aucun` / `internet` (→ type `recent`) / `pc` (→ Goose, `enqueter-sur-le-pc`) / `action` (→ Goose). Consigne « dans le doute, internet ».
- `$reBaisseLesBras` : une réponse directe qui dit « je n'ai pas accès », « je ne peux pas voir », « en tant qu'IA »… n'est pas donnée, Goose enquête à la place.
- **« approfondis »** (ou « développe », « plus de détails », « va plus loin ») : la question d'avant repart chez l'expert 14B du bon sujet (`!expert`). Ligne grise qui le propose après un « pourquoi / comment / explique ». `-Question` recharge et sauve la conversation quand `OOTA_CONVERSATION` est défini (pour tester une suite).
- **Vérifié** : président de la France, Coupe du monde 2026, âge de Penélope Cruz → Internet ; capitale du Japon, pattes d'araignée, blague → réponse directe ; « tu peux voir mes photos de vacances ? » → outil chercher_documents ; « tu connais mes projets ? » → Goose. « Pourquoi le ciel est bleu ? » puis « approfondis » → qwen3:14b, 148 s, diffusion de Rayleigh bien expliquée. **Pas testé** : le filet « je n'ai pas accès » (aucune réponse ne l'a déclenché).
- **En attente de l'accord de l'utilisateur** : supprimer `llama2:13b` (7,4 Go, 2023) et ranger les 10 `assistant.ps1.bak*`.

### 12/11/2026 (22 h) : juge seulement pour le 4B, plus d'échelle jusqu'au 14B
Décision de l'utilisateur : « moins de juge, pas un plus gros » (un juge 8B aurait coûté environ +15 à 25 s par question simple, car le 4B et le 8B ne tiennent pas ensemble dans les 6 Go de la carte graphique).
- **`assistant.ps1`** : réponses du 8B → plus de juge (12/12 sans juge au comparatif). Réponses du 4B (questions simples) → juge 4B. S'il refuse ou doute d'un fait, le 8B reprend UNE fois et sa réponse est gardée : plus de montée au 14B, ni de vérification Internet par le juge.
- Mode silencieux (brouillons cachés) gardé seulement pour les réponses jugées du 4B : la réponse du 8B s'affiche au fil de l'eau.
- `$reCode` : `plant` → `\bplant(e|es|ent|ait|age)\b` (« planter des tomates » partait chez l'expert code phi4, 146 s ; « ça plante » reste du code).
- **Vérifié** : tour Eiffel 34 s / 48 s (repris une fois par le 8B, sans erreur), araignée 23 s, « pourquoi le ciel est bleu ? » 43 s, affichée au fil de l'eau. Les temps varient selon le modèle déjà chargé.
- **Reste** (déjà là avant) : « Quel est le meilleur moment pour planter des tomates ? » → l'aiguilleur IA choisit l'expert 14B (minutes) au lieu du 8B ; « mon script python plante au démarrage » → Goose diagnostic-lenteur-pc au lieu de l'expert code.

### 12/11/2026 (21 h 45) : garde-fou de simplicité, question hyper simple → 4B
Demande de l'utilisateur : une question hyper simple au 4B, dès que c'est un peu plus compliqué au 8B.
- **`assistant.ps1`** : fonction `Est-Simple`, par règles (0 s, sans IA). Elle accepte une question de 70 caractères maximum, une seule, qui commence par qui / quel / où / quand / c'est quoi / qu'est-ce qu'un / combien de. Elle refuse : pourquoi, comment, explique, compare, meilleur, conseil, écris, résume, calcul, un chiffre, « si je… », une suite de conversation (« et… », « ça »), et tout ce qui parle de l'utilisateur, d'oOTA ou de la conversation.
- Question simple → 4B avec une consigne COURTE (une seule phrase, sans détail autour), sans le long message système. C'est ce message qui le perdait : « araignée » → « changer l'heure du PC ». Fait douteux ou refus du juge → le 8B reprend avec le message complet (plus de vérification Internet faite par le 4B, qui donnait un texte confus et au vouvoiement).
- **Vérifié** : aiguillage 19/19 comme voulu (8 simples → 4B, 11 autres → 8B). Réponses : araignée 8 pattes (14 s), Victor Hugo (11 s), Pacifique (10 s), Canberra (8-14 s), trou noir (14 s), volcan (21 s). « Quand est mort Napoléon ? » → recherche Internet (aiguilleur), 5 mai 1821.
- **Reste à régler** : le juge (4B) est maintenant le point faible. « Où se trouve la tour Eiffel ? » : 2 refus → 14B, 108 s, et la réponse finale dit « rive droite » (faux, c'est la rive gauche).

### 12/11/2026 (21 h 10) : oOTA voit les dépôts GitHub
Constat de l'utilisateur sur la conversation de 20 h 58 à 21 h 03 : « bonjour tu vois mon git » → « je vois ton git ! 🚀 » (inventé, rien regardé), puis « Tu as accès à mon dépôt sur GitHub » → « je n'ai pas accès à ton dépôt sur GitHub » (faux) (problème n°64). En réalité, `gh` est installé et connecté (droit `repo`), 4 dépôts privés visibles. Cause : aucune règle de tri pour git / GitHub, donc réponse directe SANS outil.
- **Nouvelle fiche `github-mes-depots`** (lecture seule) : `gh auth status`, `gh repo list`, `gh repo view`, `gh api …/commits`, `gh pr list`, `git -C …\depot-github log`. Ajoutée à l'index de `.goosehints`.
- **`assistant.ps1`**, `Trier-Rapide` : git / GitHub / dépôt / repo + « mon, ma, mes, tu vois, accès » → Goose + `github-mes-depots` ; envoyer / publier le projet oOTA → `sauvegarder-oota-github`. Les questions générales (« comment marche git ? », « dépôt de bilan ») ne sont pas concernées.
- **Vérifié** : les 3 phrases de l'utilisateur → fiche `github-mes-depots` ; « comment marche git ? » → expert ; essai réel → « Oui, mon capitaine : j'ai accès à ton GitHub » + les 4 dépôts. Erreur vue pendant l'essai : un dépôt privé était annoncé « public », d'où la règle « recopie la visibilité telle quelle » ajoutée à la fiche (pas retesté).

### 12/11/2026 (21 h 15) : les vraies questions passent au 8B
Demande de l'utilisateur : « le petit modèle est trop con ». Comparatif sur 12 questions, avec `!modele` donc sans juge, dont celles ratées aujourd'hui (script `comparer-modeles.ps1`, dossier temporaire) :
- **qwen3.5:4b : 6/12** réponses justes et propres, **7 s** en moyenne. Ratés : « combien de pattes a une araignée ? » → parle de changer l'heure du PC ; *Les Misérables* « commencé en 1830 » (faux) ; « 16 h 45 (dix-sept heures quatorze-vingt-cinq) » ; message d'anniversaire adressé à la mauvaise personne ; vouvoiement 2 fois.
- **qwen3:8b : 12/12**, **35 s** en moyenne (NVIDIA 6 Go, 6 Go : le 8B y tient tout juste).
- **`assistant.ps1`** : la réponse directe aux vraies questions utilise `qwen3:8b` (variable `$modeleReponse`, le 4B si le 8B n'est pas installé). L'échelle du juge ne propose plus le modèle qui vient de répondre (8B → 14B). Le 4B garde le tri, le bavardage, les compliments et le juge. Libellé « Réponse directe (qwen3:8b) ».
- **Vérifié** : « combien de pattes a une araignée ? » → 8 pattes (46 s avec le juge) ; « salut ça va ? » → 4B, 5 s. Fait par-dessus le mode `-Silencieux` ajouté à 20 h 50 par une autre session (réponse affichée seulement après le juge).

### 12/11/2026 (20 h 55) : une seule réponse à l'écran
Constat de l'utilisateur sur la conversation de 20 h 40 (« conjour tu bois mon depot git toi ? ») : oOTA répond « Bien sûr… », puis enchaîne avec d'autres réponses (problème n°63). Cause : en réponse directe, la réponse s'affichait pendant qu'elle s'écrivait, PUIS le juge la relisait ; à chaque refus, le modèle au-dessus (8B, puis 14B) réécrivait une nouvelle réponse en dessous. Résultat : 3 réponses à la suite.
- **`assistant.ps1`** : `Repondre -Silencieux` renvoie le texte sans l'afficher. Dans le cas `simple`, quand le juge va relire (`$muet`), les brouillons restent cachés et **seule la réponse finale s'affiche** (après le juge, la reprise et la vérification Internet). À l'écran : « (je réfléchis…) », « (je peaufine ma réponse…) », « (je vérifie sur Internet…) » en gris, puis une réponse. Une réponse qui part chez Goose ([AGIR]) n'est plus affichée avant.
- Pas changé : `!modele` / `!simple` forcé (pas de juge, affichage au fil de l'eau) et les experts (la correction de code reste visible).
- **Vérifié** (`-Simuler`) : « conjour tu bois mon depot git toi ? » → 1 seule réponse après une reprise ; « salut ça va ? » et « capitale du Japon » → 1 réponse.

### 12/11/2026 (20 h 50) : oOTA garde la conversation et reprend après une erreur
Constat de l'utilisateur : après une erreur, oOTA a tout arrêté et, une fois relancée, ne se rappelait plus ce qu'elle faisait (problème n°62). Cause : l'historique n'existait qu'en mémoire vive ; l'erreur venait d'Ollama coincé, puis redémarré à 20 h 10.
- **`assistant.ps1`** : `memoire_conversation.json` (dossier du projet) garde les 30 derniers messages, la session Goose et la demande en cours. Il est écrit avant et après chaque demande, et rechargé au lancement s'il a moins de 24 h (« je me souviens de notre conversation de HH:mm »). `nouveau` efface le fichier. Variable `OOTA_CONVERSATION` = autre fichier, pour les tests.
- Demande coupée (erreur, ou fenêtre fermée en plein travail) : oOTA l'annonce au lancement ; **« continue »** (ou « reprends », « vas-y », « réessaie ») la relance. Erreur de liaison avec Ollama : oOTA attend jusqu'à 60 s qu'Ollama revienne et réessaie toute seule une fois.
- « De quoi on parlait ? », « tu te souviens… », « ce que je t'ai dit » : ajoutées à `$reSurOota` (pas de juge, qui ne voit pas l'historique : il avait lancé une recherche Internet sur le Titanic).
- **Vérifié** : fenêtre 1 « idée de garniture pour un gâteau au chocolat », fenêtre 2 relancée « de quoi on parlait ? » → elle cite les 3 garnitures ; demande coupée « 17 fois 23 » → annoncée au lancement, « continue » → 391, demande effacée ensuite. **Pas testé** : la nouvelle tentative automatique après une vraie coupure d'Ollama.

### 12/11/2026 (20 h 30) : oOTA reconnaît ses erreurs et lance son jeu
Constat de l'utilisateur sur la conversation de 19 h 55 à 20 h 15 : « il y a eu un problème et il me dit qu'il n'y en a pas » (problèmes n°60 et 61).
- « Tu as créé un jeu aujourd'hui… » (fenêtre lancée AVANT la correction de 20 h) → recherche Internet → « la première réponse est fausse, aucun jeu sur le Bureau ». Réglé par la correction de 20 h, mais il faut relancer oOTA pour qu'elle s'applique. **Vérifié** : la réponse est juste du premier coup.
- **« salut tu peut me lancer le jeux »** → bavardage → « je ne peux pas lancer de jeu, je suis une IA textuelle ». `$bavardage` exclut maintenant les verbes d'action (`$reAgirFort`). Nouvelle règle de `Trier-Rapide` : « lance / ouvre le jeu » sans nom → `ouvrir-realisation`.
- **« Pourquoi es-tu bloqué et quelle est cette erreur ? »** → « je ne suis pas bloqué, aucune erreur » (Ollama était coincé). Nouveau sujet `mesure` `etat-technique`, sans IA : oOTA donne sa dernière erreur réelle (`$script:derniereErreur`, enregistrée par la boucle principale, ajoutée à l'historique et notée « erreur ») et l'état de `ollama ps` (« Stopping… » = redémarrer Ollama). Fonction `Etat-Technique` ajoutée aussi au message système de la réponse directe, en secours.
- **Vérifié** (`-Test`) : « lance-moi le jeu », « salut tu peut me lancer le jeux » → ouvrir-realisation ; « lance Steam », « lance le jeu No Man's Sky » → ouvrir_sur_pc ; « pourquoi es-tu bloqué… », « tu réponds plus ? », « c'est quoi l'erreur ? » → etat-technique ; « j'ai une erreur dans mon code python » → expert code ; « quelle erreur courante en orthographe ? » → réponse directe.

### 12/11/2026 (20 h 15) : 3 fiches illisibles pour Goose + Ollama bloqué
- **Fiches `parametres-windows`, `powertoys`, `tableau-de-bord-oota`** : leur `description` contenait « : » sans guillemets, ce qui est invalide en YAML. Goose les ignorait (« Failed to parse skill frontmatter », 3 fois à chaque tour). « : » est remplacé par « — ». **Vérifié** : session Goose de test → 0 avertissement.
- **Ollama bloqué** : `phi4:14b` restait en « Stopping… » (déchargement après l'expert code) et plus aucun modèle ne pouvait se charger. Goose et oOTA attendaient sans fin. Ollama a été redémarré (`ollama app.exe`), puis Goose a répondu en 35 s (problème n°59).

### 12/11/2026 (20 h) : plus de boucle du juge sur « qu'as-tu fait ? »
Constat de l'utilisateur : « oOTA me fait une boucle ». Conversation de 19 h 48 : une seule question (« Tu as créé un jeu aujourd'hui, peux-tu me dire ce que tu as fait ? ») → juge-refus (4B), juge-refus (8B), juge-verif (14B) puis recherche Internet, 3 min en tout, alors que les 3 réponses étaient justes (problème n°58).
- **`assistant.ps1`** : `$reSurOota` reconnaît aussi « tu as créé / fait / codé / écrit… », « qu'as-tu fait », « qu'est-ce que tu as fait », « ce que tu as fait ». Une question sur ce qu'oOTA a fait n'est plus jugée (le juge ne connaît pas `oota_realisations.md`) ni vérifiée sur Internet.
- **Vérifié** : la question de 19 h 48, « Qu'as-tu fait aujourd'hui ? », « Quelle jeu tu as créé ? » → reconnues ; « capitale du Japon », « 3 fois 4 » → toujours jugées. Script chargé sans erreur, UTF-8 avec BOM conservé.

### 12/11/2026 (19 h 30) : « ouvre ton jeu » ouvre vraiment le jeu d'oOTA
Demande de l'utilisateur : supprimer SerpentVite, parce qu'oOTA l'ouvrait à la place de son propre jeu (problème n°57).
- `SerpentVite.html` mis à la corbeille (récupérable) ; retiré de `oota_realisations.md`.
- **`assistant.ps1`** : fonction `Pages-Oota` (pages du Bureau, nom avec « oOTA » d'abord) ; nouveau sujet `ouvrir-realisation` (ouverture directe, sans IA, rien en mode simulation) ; la liste « où est… » utilise la même fonction.
- **Fiche `creer-page-web`** : étape 0 « modifier un jeu existant » (le lire, garder tout, changer seulement les lignes utiles, même nom de fichier).
- **Vérifié** (`-Test`) : « ouvre ton jeu », « lance le jeu du serpent », « tu peux lancer le jeu que tu as fait ? » → ouvrir-realisation ; « lance Steam », « lance le jeu No Man's Sky », « ouvre la calculatrice » → toujours l'outil ouvrir_sur_pc.

### 12/11/2026 (19 h 15) : « où est le jeu ? » ne relance plus sa fabrication
Constat de l'utilisateur : « j'ai demandé de coder un jeu pour tester tes capacités de codeur, où est-il ? » → oOTA a refait le jeu du serpent (problème n°56).
- **`assistant.ps1`** (`Trier-Rapide`) : nouvelle règle AVANT la création de code. Une question « où est / il est où / je ne le trouve pas » sur un jeu, une page ou un fichier → `mesure` sujet `realisations` : oOTA liste elle-même ses pages `oota_*.html` du Bureau (les plus récentes d'abord ; seulement celles du serpent si on parle du serpent).
- Compliments (`Est-Compliment`) aiguillés par mots-clés : 0 s au lieu de ~30 s de tri IA.
- **Vérifié** (`-Test`) : les 2 questions « où est… » → realisations ; « Crée-moi un jeu du serpent en HTML » → toujours l'expert code ; « Combien de jeux j'ai » → toujours l'outil jeux.

### 12/11/2026 (19 h) : oOTA sait quand on parle d'ELLE (compliments, réalisations)
Constat de l'utilisateur : oOTA confond « je » et « tu ». Conversation de 18 h 19 : « Félicitations pour avoir créé le jeu du serpent » → « C'est génial que tu aies créé le jeu », puis [AGIR] → Goose « Tu as créé le jeu du serpent ? » (problème n°55).
- **`oota_identite.md`** (copie `.bak-qui-parle`) : règle « QUI PARLE À QUI » (je/moi = l'utilisateur, tu/toi = oOTA) et « un compliment sans sujet s'adresse à TOI », avec exemple.
- **Nouveau `oota_realisations.md`** : ce qu'oOTA a fait elle-même (jeu du serpent pour commencer). Injecté dans les réponses directes et expertes ; une ligne est ajoutée automatiquement quand une page web passe le test et est enregistrée sur le Bureau.
- **`assistant.ps1`** (copie `.bak-qui-parle`) : `Est-Compliment` (félicitations, bravo, merci, chapeau… sans « je / j'ai / moi » ni question) → réponse courte dédiée avec note « ce message s'adresse à TOI », sans juge et sans passage à Goose.
- **Vérifié** : syntaxe OK ; 3 compliments testés sur qwen3.5:4b → « Merci, mon capitaine ! J'en suis fier… » ; « Bravo, j'ai réussi mon examen » et « merci, peux-tu me dire l'heure ? » ne sont pas pris pour des compliments.

### 12/11/2026 (19 h 55) : PR n° 2 sur GitHub
Publication par `publier-github.ps1 -Branche tableau-de-bord-et-juge`. La vérification d'anonymat est OK, et une recherche manuelle (prénoms de la famille, compte, adresse, modèle du PC) ne trouve rien. Pull request : https://github.com/<compte-github>/oota-assistant-ia-locale/pull/2 (tableau de bord, bouton « Tout arrêter », juge, gardien de Goose, testeur web, ainsi que le travail de l'autre session : téléphone, réalisations, identité). **publier-github.ps1** : le `git push` réussi était pris pour une erreur (message normal de git sur stderr sous PowerShell 5.1) → on juge maintenant sur le code de retour.

### 12/11/2026 (19 h 45) : bouton « Tout arrêter » dans le tableau de bord
Demande de l'utilisateur : un bouton qui arrête tout ce que fait oOTA, dans les moindres détails.
- **tableau-de-bord\serveur.ps1** : `Tout-Arreter` + route `POST /arreter`, acceptée seulement avec l'en-tête `X-oOTA: tout-arreter` (une page web malveillante ne peut pas l'envoyer). Elle arrête :
  - goose.exe ;
  - les fenêtres oOTA (`assistant.ps1`) ;
  - tous les scripts d'oOTA (ligne de commande contenant « Assistant oOTA », le shell `\oOTA\shell\`, les gardiens) ;
  - tous leurs sous-programmes, en descendant de parent en enfant (les commandes lancées par Goose, par exemple).
  Elle décharge ensuite les modèles d'Ollama (`keep_alive: 0`). Ne touche pas : le tableau de bord, le service Ollama, Edge, les consoles. `?essai=1` = liste sans rien arrêter. Chaque arrêt est noté dans `tableau-de-bord\arrets.log`.
- **page.html** : bouton rouge dans l'en-tête. 1er clic → « Confirmer : tout arrêter ? » (4 s) ; 2e clic → arrêt. Puis un compte rendu : nombre de Goose, fenêtres, scripts, sous-programmes et modèles déchargés, Go libérés sur la carte graphique, et le détail programme par programme.
- Bug corrigé en route : `[ordered]@{}` indexé par un numéro de programme lisait une POSITION (« index hors limites ») → `@{}`.
- Vérifié : refus sans l'en-tête et en GET (403) ; vrai test sur un faux script d'oOTA avec un sous-programme → les 2 arrêtés, 0 échec, tableau de bord toujours en marche ; qwen3.5:4b déchargé (3,1 Go libérés). Fiche `tableau-de-bord-oota` complétée.

### 12/11/2026 (19 h 30) : le juge sait « qui parle à qui » et juge aussi les compliments
Cause trouvée dans `oota-reponses.jsonl` : à 17 h 19, le juge n'avait PAS été consulté. « Salut, félicitations… » est passé en bavardage (jamais jugé) → « c'est génial que TU aies créé le jeu » ; « Félicitations d'avoir créé le jeu » → réponse avec `[AGIR]` (jamais jugée) → Goose lancé pour rien. **assistant.ps1** :
- `Juger-Reponse` : règles sûres sans IA (compliment adressé à oOTA + réponse qui félicite l'utilisateur → refus ; réponse « Merci… » sans code → acceptée ; « j'ai réussi / fini… » + oOTA qui se l'attribue → refus, le texte cité entre guillemets ne compte pas). Règle « QUI PARLE » ajoutée à la consigne du juge SEULEMENT pour une remarque, un merci ou un compliment (sans « ? ») : ajoutée partout, elle embrouillait le 4B (« Victor Hugo, pas l'utilisateur » : 4 faux refus).
- Les réponses aux compliments et au bavardage passent maintenant par le juge ; si elles sont refusées, qwen3:8b reprend une fois.
- `[AGIR]` ignoré pour un bavardage ou un éloge (« ton … est super ») : jamais Goose quand rien n'est demandé.
- **amelioration\juge-jeu.json** (copie `.bak-qui-parle`) : 11 cas « qui-parle » (dont les vraies réponses de 17 h 19). Banc du juge : **62/62** (0 faux refus, 0 erreur non vue, 0 hors-sujet non vu). Test réel des 4 phrases : bonnes réponses finales (2 réponses ratées rattrapées par le juge et qwen3:8b).

### 12/11/2026 (18 h 50) : l'expert code reçoit les « Leçons apprises » de la fiche creer-page-web
À 17 h 33, phi4 avait refait de zéro un serpent avec les erreurs du matin (départ tout seul, rechargement de la page) : il ne lit pas la fiche, seul Goose la lit. **assistant.ps1** : pour une demande de code qui parle de jeu, de page, de HTML, de JavaScript, de navigateur ou de site, la section « Leçons apprises » de `creer-page-web\SKILL.md` est ajoutée à la consigne de l'expert (méthode générale, sans code). Syntaxe OK. Test d'un nouveau serpent lancé puis **arrêté à la demande de l'utilisateur** (il ne veut plus de création de jeu du serpent) : pas encore vérifié en vrai.

### 12/11/2026 (18 h 40) : Bureau rangé, essais du serpent conservés pour le testeur
Les 11 fichiers du serpent (essais ratés + `jeu_serpent.html` de référence + version finale) sont déplacés du Bureau vers `equipe\tests_web\serpent\` : ce sont les exemples qui servent à vérifier `tester_web.js` (chaque version ratée doit échouer, la référence et la finale doivent passer). Sur le Bureau, il ne reste que `Jeu du serpent (oOTA).html` (copie de la version finale de 17 h 09, test ok).

### 12/11/2026 (18 h 30) : tableau de bord d'oOTA (fenêtre à part, avec graphiques)
Demande de l'utilisateur : une interface qui s'ouvre dans une autre fenêtre quand on lance oOTA, avec la place prise par le projet, le nombre de sessions, la RAM et les cœurs utilisés, en graphiques, au design du site oOTA-v2.
- **Nouveau dossier `tableau-de-bord\`** : `serveur.ps1` (UTF-8 avec BOM ; HttpListener sur `http://localhost:8766`, sans droits administrateur, refuse tout autre en-tête Host) et `page.html`.
  - Mesure toutes les 2 s, avec 6 min d'historique : fenêtres oOTA (`assistant.ps1`), Goose, Ollama (modèles chargés via `/api/ps`), scripts d'équipe/mémoire/tests (ligne de commande contenant « Assistant oOTA »), RAM, cœurs (delta de `TotalProcessorTime`), carte graphique (`nvidia-smi` : mémoire, calcul, température).
  - Place sur le disque calculée à part toutes les 5 min : modèles Ollama (54 Go), sauvegardes, Goose, projet (détail par dossier), fiches, AppData\oOTA, disque C:.
  - Une seule copie : si le port est pris, il ouvre seulement la fenêtre. S'arrête 60 s après la fermeture de la fenêtre. Lecture seule.
- **Page** : couleurs, polices (Fraunces, Manrope), dégradé « signature » et arrondis en feuille du site oOTA-v2 ; clair, sombre ou auto. Graphiques SVG faits maison (un seul axe, légende, étiquettes directes, bulle au survol), palette validée avec le validateur dataviz (turquoise oOTA, violet PC entier, corail carte graphique).
- **assistant.ps1** : au démarrage en conversation, lance `serveur.ps1 -Ouvrir` (fenêtre Edge en mode application), sauf si la fenêtre est déjà ouverte, avec `-Question`, `-Test`, `-Simuler`, ou `OOTA_SANS_TABLEAU=1`.
- **Raccourci** `Bureau\Tableau de bord oOTA.lnk` (icône du logo). **Fiche** `tableau-de-bord-oota` ajoutée à `.goosehints`.
- Bugs corrigés en route : `[math]::Max(0, x)` arrondissait à un entier (tout le processeur à 0) → `Max(0.0, x)` ; objet venant d'une autre tâche (runspace) qui bloquait la réponse JSON → tailles rangées en texte JSON.
- Vérifié : lancement par `Bureau\oOTA.lnk` → la fenêtre s'ouvre seule et se met à jour (capture d'écran).

### 12/11/2026 (18 h) : Goose ne peut plus tourner en rond pendant des heures
Cause : une demande avec toute une page HTML, plus la fiche, plus l'historique de la session, dépassait le contexte de Goose 4B (16k). Il a « compacté » sa mémoire puis n'a plus rien fait pendant 3 h. **assistant.ps1** (copie `.bak-garde-goose`) :
- **Prévention** (aiguillage) : une demande d'action de plus de 2 500 caractères contenant du code ou une page web (`<html`, `<script`, ```` ``` ````, `function`, `const`, `.html`) part chez l'expert code, pas chez Goose.
- **Gardien** (`Demarrer-Gardien`, dans `Lancer-Goose`) : un PowerShell caché arrête le goose.exe lancé par CETTE fenêtre (filtre `ParentProcessId`, jamais celui d'une autre session) après 10 min (15 min avec un plan du chef), ou 4 min après une ligne « auto-compact ». Commande passée en `-EncodedCommand` (guillemets).
- **Escalade** : Goose arrêté → relance une fois avec qwen3:8b dans une session NEUVE ; 2e arrêt → message « demande trop longue, raccourcis-la ou !expert ».
- Variable `OOTA_GOOSE_LIMITE` (secondes) : uniquement pour tester. Test réel avec 20 s : 4B arrêté → 8B arrêté → message, aucun goose ni gardien restant (42 s). Tâche normale : 279 fichiers comptés en 35 s, pas coupée. La question bloquante de l'après-midi part maintenant chez l'expert code.
- Banc : aiguillage 78/78, outils 23/23, Goose 12/14 (jeux-seul et processeur : le 4B invente un nom d'outil, hasard du modèle, sans lien avec le gardien).

### 12/11/2026 (soir) : téléphone sans bouton marche, bloqué sur le lapin
- Téléphone de l'utilisateur (Redmi Note 5 « whyred », MIUI 11) bloqué en Fastboot, bouton marche cassé. Windows le voyait (`USB\VID_18D1&PID_D00D`) mais **sans pilote (code 28)**. Pilote USB Google r13 (signé Google LLC, vérifié) rangé dans `%LOCALAPPDATA%\Android\usb_driver` ; il ne connaît pas `PID_D00D` → l'utilisateur doit le choisir à la main (« Android Bootloader Interface »). Pièges : câble / port avec faux contact (« périphérique USB inconnu »), le téléphone repartait seul en boucle.
- Cause des boucles trouvée par adb : `sys.boot.reason = shutdown,thermal,battery` (arrêt pour surchauffe) ; batterie à 48 °C, plus chaude que le processeur (38-41 °C) → batterie usée ; bouton marche PAS coincé (aucun KEY_ en 6 s).
- Nouveau **`outils\allumer-telephone.ps1`** (UTF-8 avec BOM) + raccourci Bureau « Allumer mon téléphone » : attend le téléphone sur le lapin et envoie `fastboot reboot`. Nouvelle fiche **`telephone-sans-bouton`** (dans l'index de `.goosehints`).
- Allumage programmé MIUI réglé à 8 h (écran ouvert par adb : `com.miui.securitycenter/com.miui.powercenter.bootshutdown.PowerShutdownOnTime`). Essai de `fastboot oem off-mode-charge 0` (démarrer au branchement) : non envoyé, le PC n'a pas vu le téléphone sur le lapin ; il en est ressorti seul après ~13 min.
- **Deux défauts d'oOTA corrigés** en lui faisant retenir ces informations :
  1. `assistant.ps1` (copie `.bak-retiens`) : `!retiens` ne marchait que dans la fenêtre interactive ; avec `-Question`, il partait comme une question normale (Goose). Fonction `Retenir`, utilisée dans les deux cas.
  2. `equipe\memoire.py` (copie `.bak-retiens`), fonction `decider` : (a) le 4B répondait « déjà connu » en désignant la ligne « mon capitaine » pour une info sur le téléphone → « rien » accepté seulement si le souvenir désigné reprend ≥ 50 % des mots de la nouvelle info ; (b) ses « mises à jour » réécrivaient la ligne en effaçant l'ancienne info → acceptées seulement si le texte garde ≥ 60 % des mots de l'ancienne ligne ET de la nouvelle info, sinon ajout à part. Testé sur une copie du profil (capitaine reconnu, café ajouté / corrigé, téléphone ajouté sans écraser).
- oOTA a retenu (profil) : batterie + bouton à réparer (surchauffe), allumage programmé à 8 h, façon d'allumer le téléphone éteint. Vérifié : « Comment j'allume mon téléphone s'il est éteint ? » → bonne méthode, fiche telephone-sans-bouton.

### 12/11/2026 (après-midi) : oOTA refait son jeu du serpent elle-même (essais 1 à 9)
Règle de l'utilisateur : oOTA corrige ELLE-MÊME ; Claude teste, lui dit seulement ses erreurs et améliore ses outils de vérification, sans jamais lui donner la solution.
- **Blocage** : une question contenant toute une page HTML est partie chez Goose 4B (fiche creer-page-web) ; contexte dépassé, Goose a « compacté » en boucle pendant près de 3 h. Arrêté. Depuis : `!expert` et page seulement quand l'expert en a besoin (il ne lit pas les fichiers du Bureau).
- **experts.json** : `num_predict` de l'expert code 1100 → 2800 (pages coupées).
- **assistant.ps1** (copie `.bak-essai5`) : `Sujet-Expert` renvoie `code` dès que la question parle d'un `.html` ou de `</html>` (« renvoie la page » partait chez l'expert « explication », sans test ni enregistrement). Banc : aiguillage 78/78, outils 23/23, Goose 13/14 (jeux-seul, sans rapport).
- **equipe\tester_web.js** (copies `.bak-essai2`, `.bak-essai7`) : page coupée ; tour exact de la fin de partie et « le jeu avance tout seul » ; jeu trop rapide (requestAnimationFrame sans mesure du temps) ; « Game Over » écrit à l'écran (fillText, textContent) et pas seulement par alert ; partie finie dès la 1re flèche ; horloge simulée (+150 ms par tour, Date/performance.now/rAF). Détecte les 7 versions ratées du jour ; `Bureau\jeu_serpent.html` (référence) passe toujours.
- **Fiche creer-page-web** : leçons générales ajoutées (rejouer la partie sans clavier, vitesse humaine, pas de 2e boucle, consigne au joueur, la tête ne se compare pas à elle-même, murs = bords visibles, ne pas transformer une erreur en fonction, corriger seulement les lignes fautives).
- **Résultat** : essai 8 (`Bureau\oota_jeu_serpent_20261112_1646.html`) = premier jeu jouable fait par oOTA, en corrigeant seulement 2 lignes. Essai 9 (`oota_jeu_serpent_20261112_1709.html`) : les 3 petits défauts signalés (reprise après Game Over, serpent invisible au départ, score) corrigés en ne touchant qu'aux lignes utiles, après une auto-correction grâce au testeur. Reste un détail : le score est remis à 0 au Game Over avant que le joueur l'ait vu.

### 12/11/2026 (soir) : installation automatique et première PR sur GitHub
- **`installer.ps1`** (UTF-8 avec BOM) : installe oOTA sur un autre PC, sans administrateur, en reprenant le guide de la section 5 : vérifie disque / carte NVIDIA / pilote ; Python (winget) + pypdf ; Goose 1.58.0 (empreinte SHA256 comparée à celle de l'API GitHub, fichier refusé si elle diffère) ; Ollama 0.40.16 (signature « Ollama Inc. » vérifiée, installation silencieuse) ; adb ; compile le lanceur UTF-8 ; variables Ollama / Goose ; relance Ollama ; **sauvegarde la config Goose existante** puis copie config + fiches en remplaçant `C:\Users\<utilisateur>`, le dossier du projet et le chemin de Python ; modèles ; raccourci oOTA avec logo. Options `-Essai` (n'installe rien, écrit la config adaptée dans `%TEMP%\oota-installation-essai`), `-AvecEquipe`, `-AvecIndex`, `-SansModeles`, `-SansAndroid`. Relançable sans risque.
- **Testé** en `-Essai` depuis la copie anonymisée (comme un vrai clone GitHub) : la config produite est identique à celle de ce PC, à part les deux retouches voulues de l'anonymisation (un exemple de ville, un nom de fichier).
- **`INSTALLATION.md`** (prérequis, étapes, options, vérification, désinstallation, problèmes courants) et section « Installation rapide » dans `README.md`.
- `amelioration\entretien.ps1` : Python pris dans le PATH au lieu de `C:\Python314` en dur.
- **`publier-github.ps1 -Branche <nom>`** : publie sur une branche pour une PR, en partant toujours de la dernière version de `main` sur GitHub. Fiche `sauvegarder-oota-github` complétée (PR, ne jamais fusionner soi-même).
- PR « installation-automatique » ouverte sur le dépôt privé (contient aussi les idées 10 et 11, pas encore publiées) ; à fusionner par l'utilisateur.

### 12/11/2026 (soir, suite) : idée n°11, second tri ; fichiers d'identifiants exclus de l'index
- **Identifiants exclus** (demande de l'utilisateur) : `connaissances.py` n'indexe plus les petits fichiers de notes (≤ 3 000 caractères) qui contiennent « login / mot de passe / identifiant : valeur », un lien d'administration (wp-admin, cpanel, webmail…) ou un mail + une chaîne qui ressemble à un mot de passe ; dans les gros fichiers, les passages « password: » + valeur de ce genre sont retirés. Testé à blanc d'abord : 6 fichiers écartés (les 5 notes d'identifiants du Bureau + un CSV d'exemple de la boutique), aucune fausse alerte sur les autres (journaux de jeux, licences, modèles de mails). Le nom des fichiers écartés n'est jamais affiché. Les fichiers eux-mêmes ne sont pas touchés.
- **Second tri** (`retrier`) : la recherche hybride donne 15 candidats (au plus 2 par fichier ; mesuré : la bonne réponse la plus lointaine du banc était 15e), qwen3.5:4b (`think` false, `num_ctx` 16384 comme partout, température 0, JSON imposé) renvoie les numéros des plus utiles dans l'ordre ; les autres suivent dans l'ordre d'origine. Si Ollama ne répond pas ou si la liste est vide : ordre hybride inchangé. `chercher(…, tri=False)` pour s'en passer.
- **Banc** (`banc-documents.py 0.4 --les-deux`, une question visant les fichiers d'identifiants remplacée) : top 1 11/16 → **13/16**, top 5 15/16 → **16/16**, MRR 0,78 → 0,87. L'attestation d'hébergement (jamais trouvée avant) passe 1re. Coût : ~7 s de plus par recherche (2,7 → 10,2 s).
- **Test de bout en bout** : `assistant.ps1 -Question "Retrouve dans mes documents le papier où quelqu'un certifie héberger…"` → outil chercher_documents, bonnes attestations, 33 s. Défaut restant : le résumé du 4B mélange des noms entre plusieurs attestations proches (problème de résumé, pas de recherche).
- **Conflit** : pendant le banc, `phi4:14b` (tests d'une autre session Claude) restait sur « Stopping… » et bloquait Ollama plus de 5 min (délai dépassé sur l'embedding). Réglé en prévenant l'autre session (SendMessage) ; elle a déchargé phi4 et attendu. Rappel du problème n°12.

### 12/11/2026 (soir) : idée n°10, recherche hybride dans les documents
- **Banc d'essai d'abord** : `amelioration\banc-documents.py` + `donnees\banc-documents.json` (16 questions sur les vrais documents : 8 « mots exacts » — numéros de facture, vol, codes — et 8 « par le sens » ; fichier local, jamais publié). Mesure le rang du bon fichier dans les 5 passages renvoyés.
- **`connaissances.py`** (copie `.bak-idee10`) : recherche par mots exacts BM25 (minuscules, sans accents, mots vides retirés, index gardé en mémoire tant que l'index ne change pas), mélangée au sens : chaque partie ramenée entre 0 et 1 (sens : médiane = 0, meilleur = 1 ; mots : meilleur = 1), puis 60 % / 40 %. Découpage coupé en fin de ligne / phrase, chevauchement qui commence en début de phrase. Dossiers `vendor` exclus (150 fichiers de bibliothèques PHP en moins). `VERSION_INDEX = 2` force une réindexation complète quand le découpage change. Variable `OOTA_CONNAISSANCES_DIR` pour construire un index de test à côté.
- **Mesures** (mêmes 347 fichiers) : sens seul top 1 10/16, top 5 11/16 → hybride 40 % : **top 1 12/16, top 5 15/16**, mots exacts 8/8. Morceaux de ~500 tokens (ce que proposait l'idée) : top 5 14/16, top 1 10/16 → **non retenus**, gardé ~250 tokens (1000 caractères, 150 de chevauchement). 30 % de mots : 11/16 en top 1 ; 50 % : comme 40 %.
- Le chiffre « pertinence » affiché reste la ressemblance de sens brute (le format `[n] chemin (pertinence x)` est lu par `oota_equipe.py`, vérifié) ; nouvelle marque `[mots exacts trouvés]` au début de l'extrait. Fiche `chercher-documents` réécrite : juger l'extrait, pas le chiffre (problème n°54).
- Index reconstruit (2 909 morceaux, ~21 min) ; l'ancien est gardé dans `%LOCALAPPDATA%\GooseConnaissances-ancien-20261112`. Piège : un script de test sans `sys.stdout.reconfigure(encoding="utf-8")` plante sur un nom de fichier en arabe, et l'index n'est écrit qu'à la fin (20 min perdues).
- Remarque : l'index contient aussi des fichiers texte du Bureau avec des mots de passe ; signalé à l'utilisateur, rien n'a été exclu sans son accord.

### 12/11/2026 (après-midi) : le projet sur GitHub
- Dépôt Git créé dans `Assistant oOTA` et envoyé sur GitHub, en **privé** : `<compte-github>/oota-assistant-ia-locale` (branche `main`). Sans lien avec les dépôts `oOTA` / `oOTA-v2` (sites Symfony).
- `.gitignore` : exclut les sauvegardes `.bak*`, `__pycache__`, raccourcis `.lnk`, et toutes les données personnelles (mémoire de l'équipe, conversations, rapports, journaux de missions, bac à sable, carte de la machine, `profil_utilisateur.md`, `dossier-perso`). Vérifié avant l'envoi : aucun mot de passe ni clé dans les fichiers suivis.
- `README.md` ajouté (présentation pour GitHub). `core.autocrlf false` (fichiers envoyés tels quels) ; `http.sslBackend schannel` (MinGit ne trouvait pas ses certificats).
- Nouvelle fiche `sauvegarder-oota-github` (commit + push) ajoutée à l'index de `.goosehints`.
- **Puis copie anonymisée** (demande de l'utilisateur : retirer toute mention de lui et de sa machine). Nouveau script `publier-github.ps1` (UTF-8 avec BOM, lui-même jamais publié) : copie le projet sans les données personnelles dans `%LOCALAPPDATA%\oOTA\depot-github`, remplace prénom / nom / compte GitHub / `C:\Users\…` (→ `<utilisateur>`) / modèle du PC / villes des questions de test / détails de l'incident du 09/11, puis **vérifie** qu'il ne reste rien (sinon arrêt, rien n'est envoyé), et fait commit + push. `-SansEnvoi` = préparer et vérifier seulement. Les fichiers du dossier `Assistant oOTA` ne sont pas touchés : oOTA marche comme avant.
- L'ancien historique (non anonymisé) a été remplacé sur GitHub par un seul commit anonymisé (`push --force`) ; le dépôt git du dossier `Assistant oOTA` a été supprimé (seul le script envoie). Le surnom « mon capitaine » est gardé (il fait partie de la personnalité d'oOTA et des tests du juge). Fiche `sauvegarder-oota-github` réécrite pour utiliser le script.

### 12/11/2026 (11 h 15) : test du jeu du serpent, failles corrigées
- Test de l'utilisateur : le jeu du serpent créé par oOTA le 11/11 (`Bureau\jeu_serpent.html`) ne marchait pas. Relancé avec `assistant.ps1 -Question "!expert …"` : phi4:14b a trouvé 2 bugs sur 3 (pas les `\"`, qu'il a corrigés sans les voir), en a inventé un (score), en a laissé un (le serpent grandit de 2) ; 1 135 s au total.
- **Jeu refait** (`Bureau\jeu_serpent.html`) : départ à l'arrêt, demi-tour impossible (même en tapant vite), nourriture jamais sur le serpent, +1 case par repas, accélération, pause (Espace), rejouer (Entrée), record, touches ZQSD. 14 tests de règles sur 14.
- **Nouveau** `equipe\tester_web.js` (Node) branché dans `tester_code.py` : les pages web de l'expert sont testées dans un faux navigateur. Il repère les 3 versions cassées et accepte la bonne.
- `assistant.ps1` : consigne code (page = un bloc html, pas de test Python, rien ne bouge avant une touche), message de correction web, comparaison du code html/js, détecteur de fausse action élargi (« le fichier a déjà été créé »). Syntaxe vérifiée (0 erreur).
- `.goosehints` : règle « jamais `\"` pour écrire un fichier » + fiche `creer-page-web` dans l'index. Problèmes n°51 et 52.
- Test de contrôle : « crée-moi un jeu du serpent en HTML et JavaScript » partait chez l'expert **explication** (qwen3:14b, 326 s, aucun test). Ajout de `$reCreerWeb` (créer / faire un jeu, une page web, un site → expert code) dans `Trier-Rapide` et `Sujet-Expert` ; `$reCode` connaît html, css, page web. « combien de jeux », « lance le jeu », « installe le jeu » ne changent pas. Banc d'aiguillage 76/76 → 78/78 (2 cas ajoutés).
- Une page web testée est maintenant **enregistrée sur le Bureau** (`oota_jeu_serpent_<date>.html`) et **ouverte seulement si elle a passé le test** (pas en `-Simuler`). Problème n°53.
- Test de bout en bout (11 h 31) : « … qui s'ouvre dans le navigateur » échappait encore à la règle (le mot « ouvre » était exclu) → Goose + fiche `creer-page-web` : fichier propre, testé « ok », ouvert en 148 s, MAIS jeu faux (touches inversées `!== 0`, départ contre le mur, traînée). Exclusion limitée à « lance / ouvre / joue » en début de phrase → expert code ; banc 78/78. Le testeur et la fiche ont été complétés en parallèle par une autre session (touches inversées, clic sur « Commencer »).

### 12/11/2026 (10 h 30) : logo d'oOTA
- Demande de l'utilisateur : reprendre le logo de son site Symfony `oOTA-v2` (dépôt GitHub privé, projet SANS lien avec l'assistant) pour l'assistant. Le logo est une feuille crème → turquoise avec un bocal, un œil et deux bulles (SVG, `assets/images/favicon.svg`).
- Nouveau dossier `Assistant oOTA\image\` : `logo-oota.svg`, `logo-oota-512.png`, `logo-oota-256.png`, `logo-oota.ico` (16 à 256 px, fond transparent). Le PNG est rendu par Edge sans fenêtre (`msedge --headless=new --default-background-color=00000000 --screenshot`), puis l'icône est faite par Pillow.
- Icône appliquée aux raccourcis `Bureau\oOTA.lnk`, `oOTA (super IA).lnk` et `Équipe IA.lnk` (avant : shell32.dll,43 et imageres.dll,74).
- `equipe\interface.html` (copie `.bak-logo`) : logo dans l'onglet (favicon SVG intégré) et dans l'en-tête ; l'œil bouge un peu au survol.
- **Logo au démarrage d'oOTA** (comme Claude Code) : `assistant.ps1` (copie `.bak-chef` de 8 h, puis modifié) a `Afficher-Logo`, qui dessine le logo en demi-blocs couleur (▀▄ avec couleurs 24 bits, 28 colonnes × 14 lignes), avec à côté « oOTA · ta super IA locale », « Bonjour mon capitaine ! », les modèles et le dossier. Le dessin vient de `image\logo-console.ans`, généré depuis `image\logo-oota-console.svg`, une version aux traits plus épais (sinon les contours disparaissent en 28 px). `Activer-Couleurs` active les séquences VT si la console ne les gère pas (SetConsoleMode). Le logo ne s'affiche qu'en mode conversation : avec `-Question` (bancs), l'ancienne ligne de titre reste.
- **4e version (11 h 15, « retire le flou, garde le pixel, rétrécis »)** : 32 px (16 lignes), vrai pixel art SANS couleur de mélange. Rendu géant ×8 lissé, puis `image\reduire-pixels.py` classe chaque bloc en trait / blanc / remplissage : le trait gagne s'il domine, le blanc s'il bat le remplissage, et le remplissage prend la couleur MÉDIANE (pas la moyenne, qui salissait les bords). Ensuite, les pixels de trait « en cul-de-sac » sont retirés (plus d'encoches). Dessin retouché pour cette taille : reflet de la pupille recentré (37,4 ; 35,6), sinon il faisait un « Pac-Man » ; petite bulle plus basse et qui monte moins (elle se collait au contour) ; bulles visibles ou non, sans demi-transparence (pixels gris). Une tentative « remplissage pur seulement » a rendu le turquoise violet : annulée. Vérifié en vrai à 11 h 13. `assistant.ps1` n'a pas changé (seuls les fichiers `image\logo-*.ans` ont changé).
- **3e version (11 h, « améliore un peu le pixel »)** : logo en 44 px (22 lignes × 44 colonnes). Rendu Edge 6 fois plus grand et lissé (`image\fabriquer-animation.py 264 … aa`), puis réduit par moyenne de blocs 6×6 (`Image.reduce(6)`, transparence ≥ 128). Les deux autres essais étaient moins bons : `crispEdges` en 48 px laissait des marches autour du bocal, et le choix « couleur dominante » (`image\reduire-pixels.py`) laissait des encoches aux 4 points cardinaux des cercles. Le texte est recentré à côté du logo (décalage `($h - 16) / 2`). Vérifié en vrai à 11 h 02 par le raccourci : net, et sans texte PowerShell grâce à `-NoLogo`. Bancs : 76/76 et 23/23.
- **2e version (10 h 45, « le logo a l'air flou »)** : pixel art 32 px rendu SANS lissage (`shape-rendering="crispEdges"`) avec un contour éclairci (`#4a3f8c` au lieu de `#1c1a2e`, invisible sur fond noir), donc 16 lignes. **Animation** reprise du CSS du site (`app.css` : `.brand:hover .logo-mark` rotate(-8deg) scale(1.08), `@keyframes bubble` -8 px et opacité 0, `@keyframes blink` scaleY) : apparition avec rebond, 2 montées de bulles, regard à droite, clignement, soit 34 images en ~2,7 s. Les images viennent d'un rendu Edge en une seule capture (toutes les frames côte à côte), puis sont converties en demi-blocs dans `image\logo-anim.ans` (frames séparées par `#`) ; l'image fixe reste dans `image\logo-console.ans`. Lecture : curseur caché, `ESC[16A` pour redessiner par-dessus, un seul `Write` par image. `OOTA_SANS_ANIMATION=1` donne le logo fixe. Vérifié en vrai à 10 h 59 en ouvrant le raccourci du Bureau (Windows Terminal) ; `-NoLogo` est ajouté aux raccourcis `oOTA.lnk` et `oOTA (super IA).lnk` pour retirer le texte « Windows PowerShell / Copyright » au-dessus du logo. L'accueil est revu : titre, trait, « Bonjour mon capitaine ! », modèles, date, puis les raccourcis en turquoise sur 2 lignes. Bancs : 76/76 et 23/23.

### 12/11/2026 (9 h 40) : idées n°8 (usages des souvenirs) et n°9 (mots exacts FTS5)
- `equipe\memoire.py` (copie `.bak-8-9`) et `oota_equipe.py`. Copie de la vraie base avant : `equipe\memoire\equipe.db.bak-20261112` (faite avec l'API de sauvegarde SQLite, à cause du mode WAL).
- **Mise à niveau automatique** à la 1re connexion (`_mettre_a_niveau`) : colonnes `utilisations` et `derniere_utilisation` dans `souvenirs`, index FTS5 `souvenirs_fts` / `missions_fts` (tokenize unicode61 remove_diacritics 2) tenus à jour par des déclencheurs, remplis avec l'existant. Vraie base mise à niveau à 9 h 35 : le souvenir « chameau bleu… Merzouga » est toujours retrouvé.
- **N°9** : `chercher` garde le score par le sens, plus : un résultat FTS qui contient un nombre / code de la question, ou au moins la moitié de ses mots, passe le seuil. Piège : « œ » n'est pas décomposé par NFD ni par FTS5 → « soeur » ne trouvait pas « sœur » ; corrigé (œ → oe côté Python, et les deux formes dans la requête FTS). Banc de 10 recherches : 10/10 contre 6/10 avec l'ancienne version (Clio, sœur, Inès, « quelle boisson j'aime ? » ratés avant ; Peugeot et couscous bien sans résultat).
- **N°8** : chaque souvenir renvoyé par `chercher` (missions) est compté ; +0,01 par usage (0,03 au maximum). `--memoire chercher` et le tri n°7 ne comptent pas (`compter=False`). `--memoire nettoyer [jours]` LISTE les souvenirs jamais utilisés depuis 90 jours, sans rien supprimer (décision laissée à l'utilisateur).
- Tri n°7 revérifié : 11/12, comme avant.

### 12/11/2026 (8 h 25) : idées n°6 (chef / exécutant) et n°7 (tri de la mémoire)
- **N°7** : `equipe\memoire.py` (copie `.bak-20261112`) a maintenant `decider` (qwen3.5:4b, JSON imposé, num_ctx 16384 : ajouter / mettre_a_jour / supprimer / rien), `trier_souvenir` et `trier_profil`, et une ligne de commande `--trier-profil`. Branché sur `!retiens` (assistant.ps1 ; sans Python : ajout tel quel comme avant), `oota_equipe.py --souvenir` et l'ajout depuis `interface.py` (copies `.bak-20261112`). Filets : « supprimer » seulement si la phrase dit d'oublier / que ce n'est plus vrai (sinon on remplace) ; presque les mêmes mots qu'un souvenir = doublon ; lignes « - ( » et « mon capitaine » du profil jamais modifiées ni effacées ; mots de passe refusés. Test sur une base d'essai : 11/12 (le 12e = mise à jour au lieu de « rien », sans dégât), profil : 5/5.
- **N°6** : Goose 1.58 n'a plus de mode lead/worker (aucune variable GOOSE_LEAD_* dans goose.exe). `assistant.ps1` (copie `.bak-chef`) : `Plan-Chef` demande à qwen3:14b (sinon qwen3:8b) un plan de 2 à 6 étapes {action, commande} avec `keep_alive = 0`, puis `Lancer-Goose -Plan` le passe au 4B. Se déclenche pour une tâche « complexe » SANS fiche, ou avec le préfixe `!chef` ; `!8b` garde l'ancien mode. Piège : avec une simple liste de textes, le 14B mettait la phrase et la commande dans 2 étapes → schéma objet. Plans de 48 à 118 s, 14B bien déchargé ensuite (`ollama ps`).
- **Tests réels (9 h 15, demandés par l'utilisateur)** : « !chef Prépare sur le Bureau un dossier Projet2027… » → réussi en 204 s, mais le 4B a mal recopié 2 commandes du plan (« $env:…\Projet2027 -New-Item », « [Text.Encoding]::UTF8 -OutFile ») avant de se corriger seul. Consigne ajoutée : « copie EXACTEMENT tout ce qui suit Commande : ». 2e essai (Projet2028) : 5 commandes sur 5 copiées sans erreur, vérification faite, 188 s. Tri des souvenirs en vrai via `--souvenir` (base d'essai) : ajouter → rien → mettre à jour → ajouter → oublier, tous justes. Les dossiers d'essai Projet2027 et Projet2028 sont restés sur le Bureau.
- Bancs : aiguillage 76/76, outils 23/23.

### 12/11/2026 (6 h 20) : décisions de l'utilisateur sur RAPPORT_NUIT.md (à distance)
- Veille sur secteur : l'utilisateur garde « jamais » (`powercfg /change standby-timeout-ac 0`, vérifié ; batterie : 10 min).
- Ouverture de programmes ou de pages sans demander : validée. Nom du Wi-Fi et IP locale dans la carte : gardés.
- Idée n°20 faite : `assistant.ps1`, bloc 'expert', décharge l'expert 14B (et le remplaçant s'il a corrigé) juste après la réponse (`/api/generate` avec `keep_alive = 0`). Copie `assistant.ps1.bak-20261112`. Bancs : 76/76 et 23/23.
- Abandonnés par l'utilisateur : tâche planifiée pour la carte (elle se refait seule après 7 jours) et vérification des catégories de logiciels (gardées telles quelles).

### 11/11/2026 (nuit, 23 h 05 → 23 h 50) : PLAN_NUIT tâches B, C et D (réflexes du 11/11, échecs passés, idées sans risque)
- **B.1, expert code (Luhn, phi4:14b, ~200 s par réponse)** : phi4 écrit bien 5 `assert`, et `tester_code.py` les lance et trouve les erreurs. Mais la correction automatique échouait : au 1er essai, phi4 a renvoyé EXACTEMENT le même code deux fois (2 tests réussis sur 5) ; au 2e essai, il hésitait entre doubler les positions paires ou impaires, et un de ses tests était faux (`1234567812345670` est valide). **Corrections** : oOTA compare le code ; s'il est identique, il le dit à l'expert et lui demande de calculer un test à la main. Si une correction ne gagne aucun test, la dernière correction passe au remplaçant (qwen3:14b), c'est l'escalade automatique. Accents du compte rendu (« test rat� ») : `python -I` ignore `PYTHONIOENCODING`, d'où `-X utf8` dans `bac_a_sable.py` et l'encodage réglé autour de l'appel dans `assistant.ps1`. 3e essai (23 h 41) : 5 tests sur 5 du premier coup, en 226 s ; tests revérifiés avec un vrai Luhn, tous justes. phi4 varie d'un essai à l'autre : l'escalade vers qwen3:14b n'a donc pas encore été vue en vrai.
- **B.2, juge** : nouveau banc `amelioration\juge-banc.ps1` + `juge-jeu.json` (51 cas : culture, définitions, calculs déguisés, questions sur l'utilisateur, hors-sujet ; réponses justes et fausses). Il charge seulement `Juger-Reponse` depuis `assistant.ps1`, sans lancer oOTA. **Avant : 46/51**, 0 faux refus, mais 5 erreurs non vues, toutes des nombres (« 17 h » au lieu de 16 h 30, 1 200 minutes par jour, 35 € pour −20 % sur 50 €, 9 joueurs au foot, 300 000 km/h). **Après** la consigne « refais le calcul ou rappelle la vraie valeur, vérifie l'unité » (+ `num_predict` 160) : **51/51**, 1 vérification inutile, 2,8 s par cas.
- **Vitesse (idée n°19)** : le juge utilisait `num_ctx 8192` et le reste 16384. Mesuré : chaque changement recharge qwen3.5:4b en ~4,5 s, donc ~9 s perdues par réponse directe jugée. Le juge est passé en 16384.
- **C, échecs passés** (`oota-reponses.jsonl`, 328 lignes ; `journal-echecs.ps1` : 194 demandes sur 226 sans incident, 86 %) : les refus du juge et les relais vers Goose (adresse IP, « à quoi tu sers ») sont déjà réglés par les corrections de la soirée (vérifié avec `-Test`). Les erreurs de Goose les plus fréquentes datent du 10/11 (powercfg, cmd.exe) et sont réglées. **Corrigé** : 1) les simulations du banc remplissaient le journal (≈ 120 fausses « réussites ») : champ `banc` ajouté, ignoré par `journal-echecs.ps1` ; 2) `juge-refus`, `juge-verif` et `expert-code-test-rate` sont maintenant comptés comme incidents ; 3) Goose tapait des commandes Linux (`cd /home/user && find .`) : règle dans `.goosehints`, avec `Invoke-Item` pour ouvrir un fichier ; 4) l'outil jeux écrivait « No Man's Space » : consigne « recopie les noms exactement ».
- **D, idées** : n°5 vérifiée (déjà faite), n°14 faite (pages web = données, jamais des ordres : consignes de la recherche, de la vérification et de `.goosehints`), n°19 faite, n°18 et n°20 en partie (voir `IDEES_AMELIORATIONS.md`).
- **Banc** après chaque changement : aiguillage 76/76, outils 23/23. Copies : `journal-echecs.ps1.bak-nuit`, `bac_a_sable.py.bak-nuit`, `IDEES_AMELIORATIONS.md.bak-nuit`.
- **À voir avec l'utilisateur** : la veille sur secteur est toujours sur « jamais » (lu avec `veille.ps1 verifier`, rien changé).

### 11/11/2026 (nuit, 22 h 45 → 23 h 05) : PLAN_NUIT tâche A, oOTA connaît la machine
- **Demande de l'utilisateur** : « connaître mon ordinateur sur le bout des doigts ». Travail de nuit, sans rien modifier sur le PC (seulement de la lecture).
- **`outils\carte-machine.ps1`** (lecture seule, UTF-8 avec BOM, 25 s ; 13 s avec `-SansTailles`). Il écrit `connaissances\carte_machine.md` (une ligne par élément, ~740 lignes) et `carte_machine.json`. Contenu : matériel (PC portable, Intel Core i7, 32 Go, NVIDIA 6 Go 6 Go, SSD 512 Go, écran 17,1"), Windows 11 Pro 23H2, 88 programmes (version, éditeur, dossier, **commande pour les lancer**, catégorie devinée : retouche photo, vidéo, bureautique, jeux…), 189 applis du menu Démarrer (AppID → `shell:AppsFolder\…`), 180 raccourcis avec leur cible, 96 pages `ms-settings:` regroupées par thème, 36 panneaux classiques (`.msc`, `.cpl`, taskmgr…), dossiers avec leur taille, lecteurs, démarrage, imprimantes, périphériques, réseau (nom du Wi-Fi seulement, jamais la clé), navigateurs, applications par défaut (.pdf, .mp4, http…). Aucun contenu de fichier, mot de passe, mail ni historique.
- **`outils\trouver-sur-pc.ps1 -Quoi "…" [-Ouvrir]`** : cherche dans la carte sans tenir compte des accents ni de la casse, avec des synonymes (« retoucher » → retouche, « réglages » → paramètres) et un classement (le nom compte plus que le thème). Il régénère la carte si elle a plus de 7 jours. Avec `-Ouvrir`, il lance le meilleur résultat par `Start-Process -FilePath` (jamais `Invoke-Expression`, car un nom de raccourci pourrait contenir du code). regedit, cmd, powershell et diskpart ne sont jamais ouverts tout seuls. Le premier résultat était juste pour 14 demandes sur 14. Vrai essai : la calculatrice s'est ouverte, puis a été refermée.
- **Fiches** `connaitre-ma-machine` et `ouvrir-programme-ou-parametre` (index `.goosehints`) ; `enqueter-sur-le-pc` cite la carte comme source de plus.
- **oOTA** : 2 outils sûrs dans `outils.json` : `ouvrir_sur_pc` (nouveau champ `ouvre_seulement` : simulé pendant le banc, affiché « ouvre seulement une fenêtre ») et `chercher_sur_pc` (lecture). Le tri rapide reconnaît « ouvre / lance X » et « quels logiciels j'ai pour… », ce qui donne 0 s au lieu de 3 à 5 s avec l'IA. Garde-fou : ouvrir un FICHIER précis (« ouvre rapport.docx ») va chez Goose sans fiche. La description de `parametres_windows` précise que « ouvre les paramètres X » veut dire `ouvrir X` : avant, « ouvre les paramètres Bluetooth » lisait seulement l'état du Bluetooth.
- **Pièges** : sous PowerShell 5.1, `Get-ChildItem -Recurse -Depth 0` fouille TOUT le dossier (plus de 10 min sur le Bureau) ; `String.Normalize()` plante sur un nom de programme au caractère Unicode cassé (SimCity) ; la catégorie d'une appli web Chrome venait de l'éditeur « Google\Chrome » (Gmail rangé dans les navigateurs) ; « (git 31056c6) » dans le nom de Krita le classait en développement.
- **Banc** (simulé) : avant 65/65 et 17/17 → après **76/76** (11 cas ajoutés) et **23/23** (6 cas ajoutés). Copies : `assistant.ps1.bak-nuit`, `outils.json.bak-nuit`, `banc-essai.json.bak-nuit`, `sauvegarde.ps1.bak-nuit`, `.goosehints.bak-20261112`. `sauvegarde.ps1` copie maintenant aussi `outils\*.ps1` dans `reconstruction\`.

### 11/11/2026 (22 h 30) : idées n°3, 4 et 13 (outils vérifiés, détecteur de boucle, garde-fou) + 2 bugs
- **Idée n°3** (`assistant.ps1`, `Verifier-Arguments` et `Appel-Dans-Texte`, utilisées par `Lancer-Outil`) : avant de lancer un outil, oOTA vérifie que les paramètres requis sont là et que les valeurs font partie de la liste permise (la casse est corrigée : « Luminosite » → « luminosite »). Si c'est faux, il redemande UNE fois au modèle en lui disant ce qui ne va pas. Si le modèle écrit l'appel comme du texte (`<tool_call>{…}`, `{…}`), oOTA le récupère. S'il n'appelle pas l'outil du tout, oOTA le redemande une fois avant de passer la main à Goose.
- **Idée n°4** : si le même appel revient 3 fois de suite avec les mêmes paramètres, oOTA ne le lance pas une 3e fois. Il demande au modèle de répondre avec ce qu'il a déjà.
- **Tests** (faux modèle, rien n'est lancé sur le PC) : 13/13. Banc après les changements : outils **17/17** (« veille cette nuit » et « VLC est installé ? » réussissent maintenant), aiguillage **65/65**.
- **Idée n°13** (`shell-utf8.cs` → `%LOCALAPPDATA%\oOTA\shell\powershell.exe`, le lanceur de toutes les commandes de Goose) : garde-fou EN DEHORS du modèle. Une commande qui peut détruire (suppression récursive ou avec `*`, `rd /s`, `del /s`, formatage, disques, `reg delete`, suppression dans le registre, arrêt ou redémarrage du PC, `vssadmin`/`bcdedit`/`cipher /w`, vidage de la corbeille, arrêt de processus système, commande cachée en base64) ouvre une fenêtre Oui/Non « oOTA - garde-fou ». Non par défaut ; sans réponse en 2 min = refus. En cas de refus, Goose reçoit « BLOQUÉ PAR LE GARDE-FOU D'oOTA… ». Décisions notées dans `%LOCALAPPDATA%\oOTA\garde-fou.log`. Désactivation possible avec `OOTA_GARDE_FOU=0` (déconseillé). Motifs testés sur 19 commandes dangereuses + 12 commandes normales : 31/31. Essai réel (`Remove-Item` récursif sur un dossier inexistant) : la fenêtre s'est ouverte, l'utilisateur a cliqué Oui, la décision est notée « AUTORISÉ » dans le journal.
- **22 h 20, garde-fou en français explicite** (demande de l'utilisateur) : la fenêtre dit maintenant en clair CE QUI va être fait et SUR QUOI. Exemples : « SUPPRIMER DÉFINITIVEMENT « C:\…\Projet », avec tous les sous-dossiers et fichiers qu'il y a dedans… », « FORMATER LE DISQUE « D: » », « les fichiers trouvés dans « Téléchargements » (seulement ceux du type « *.tmp ») », la clé du registre visée, « ÉTEINDRE LE PC »… Une phrase par danger (23 règles), la commande exacte en dessous pour information. L'explication est aussi notée dans `garde-fou.log` et renvoyée à Goose en cas de refus. Toujours 31/31 sur les exemples. Essai réel du refus : l'utilisateur a cliqué Non → « BLOQUÉ PAR LE GARDE-FOU », code de sortie 1, rien n'est lancé, « REFUSÉ » noté dans le journal. 22 h 28 : la même suppression n'apparaît plus en double (récursif + joker *), et une note signale les commandes avec `-WhatIf` (seulement simulées). 32/32 sur les exemples ; essai réel avec 2 dangers dans une commande (suppression + redémarrage, en -WhatIf) : 2 lignes affichées, refus correct. Limite : une commande volontairement déguisée peut passer, c'est un filet. Ancien lanceur gardé : `powershell.exe.bak-20261111`.
- **Bugs corrigés** (signalés par l'autre session) : n°42 (vérifier si un logiciel est installé partait à l'enquête sur le PC) et n°43 (sauvegarde bloquée par `equipe.db` ouverte). Sauvegarde testée : 177 fichiers, `equipe.db` copiée et intacte (`integrity_check` = ok).

### 11/11/2026 (20 h 50 → 22 h 10) : réflexes « mesurer et vérifier au lieu de deviner » (problèmes 40 et 41)
- **Demande de l'utilisateur** : comme pour la fiche d'enquête, oOTA doit aller chercher les réponses dans le PC par défaut. Les 7 réflexes proposés ont tous été cochés.
- **1. Heure et date** : nouveau type `mesure`, sujet `horloge` (`$reHorloge`), qui lit l'horloge du PC (~1 s au lieu de ~1 min). `Maintenant` ajoute la date et l'heure aux consignes des types simple, expert et du juge.
- **2. Calculs** : `Calculer` traduit la phrase en expression (fois, divisé par, plus, moins, %, au carré, racine carrée, virgule) ; seuls les chiffres et les opérateurs sont acceptés avant le calcul PowerShell. « 1234 fois 5678 » donne 7 006 652, « 15 % de 80 » donne 12, « racine carrée de 144 » donne 12.
- **3. État du PC** : `Mesurer-PC` mesure disque (place libre par lecteur), batterie (%, secteur ou batterie) et RAM utilisée (avec les 5 programmes qui en prennent le plus). « Combien de RAM j'ai » reste à `enqueter-sur-le-pc` (le matériel).
- **4. PC lent / chauffe / ventilateur** (seulement avec « mon », « j'ai », « en ce moment »… ; une question générale va à l'expert ; un virus va à `diagnostic-securite-windows`) : 2 s de mesure (processeur par programme, RAM, disque, place sur C:, dernier redémarrage), puis qwen3.5:4b explique à partir des chiffres et de repères (70 %, 85 %…). Nouvelle fiche Goose `diagnostic-lenteur-pc`.
- **5. Tester le code** : `equipe\tester_code.py` reprend `bac_a_sable.py` (mêmes règles de risque). Le Python de l'expert est lancé ; s'il échoue, l'expert corrige 2 fois au maximum. Un code sans assert est lancé pour vérifier qu'il ne plante pas. La consigne code demande maintenant 3 à 5 assert vérifiés à la main.
- **6. Vérifier les faits** : le juge écrit sa `raison` en premier, puis `fait_faux`, `repond` et `verifier`. Sans cet ordre, il écrivait « Canberra n'est pas la 2e ville » tout en disant que tout allait bien. Un fait douteux déclenche `Rechercher-Internet`, puis une réponse corrigée qui utilise uniquement les chiffres trouvés. Test : 8/8 sur le jeu du juge. « Canberra 407 000 habitants » a été corrigé en 466 566 (Wikipédia, 2023).
- **7. Ne rien inventer sur l'utilisateur** : `$regleSurToi` ajoutée aux types simple et expert. « Quelle est ma date de naissance ? » donne maintenant « pas trouvée dans le PC », au lieu d'une date inventée.
- **Problème 40** : `Lancer-Goose` ne fait plus rien avec `-Simuler` (VLC avait été vraiment installé pendant le banc).
- **Banc** : 11 cas ajoutés à `banc-essai.json`, type `mesure` reconnu par `banc-essai.ps1`. Résultat : aiguillage 65/65, outils 16/17. Le seul raté, « Est-ce que VLC est installé sur mon PC ? », part chez `enqueter-sur-le-pc` à cause de `$reInfoPC` (« mon PC ? ») ; il ne vient pas de ces changements.
- `sauvegarde.ps1` a échoué, car `equipe.db` est verrouillée par `interface.py` : la copie dans `reconstruction\` a été faite à la main (assistant.ps1, tester_code.py, fiche, .goosehints).

### 11/11/2026 (22 h 00) : liste d'idées (recherche Internet) + idée n°1, outils.json réécrit pour le 4B
- **Demande** : chercher sur Internet ce que font les autres qui se créent un assistant local, puis réaliser les idées une par une, une par jour.
- **Liste** : `IDEES_AMELIORATIONS.md` (25 idées, cases à cocher). Quand l'utilisateur dit « NOTE », Claude relit cette liste et propose la prochaine idée pas encore faite.
- **Idée n°1 faite** : descriptions de `outils.json` réécrites pour le petit modèle. Verbe d'action en tête, « N'utilise PAS cet outil pour… », exemples de phrase → valeur, description pour chaque paramètre. Les commandes ne changent pas. Sauvegarde : `outils.json.bak-20261111`.
- **Mesure** (premier appel d'outil seulement, rien n'est exécuté, qwen3.5:4b, température 0, les 15 demandes du banc qui ont des paramètres) : avant **13/15** (« Installe VLC » sans aucun appel ; « veille cette nuit » → verifier au lieu de desactiver), après **15/15**. Piège : des exemples trop généraux (« affiche / active X » -> on) ont fait tomber le score à 12/15. Il faut des exemples précis.
- **Bug trouvé pendant le banc** : avec `-Simuler`, quand l'outil échouait, Goose prenait quand même le relais pour de vrai. VLC 3.0.24 a ainsi été vraiment installé vers 21 h 43. L'autre session l'a corrigé dans `assistant.ps1` (Lancer-Goose s'arrête tout de suite avec -Simuler). À vérifier avec l'utilisateur : la veille sur secteur est sur « jamais », peut-être à cause du banc.

### 11/11/2026 (21 h 15) : identité d'oOTA approfondie + « mon capitaine »
- **Demande** : oOTA ne savait pas bien dire qui il est. Il doit savoir qu'il est un **assistant de bureau qui sait tout faire** et qui s'entraîne au fur et à mesure en notant tout ce qu'il peut. Il doit aussi toujours appeler l'utilisateur « mon capitaine » (surnom choisi par l'utilisateur).
- **`oota_identite.md` réécrit** : qui tu es, ta mission d'assistant de bureau (fichiers, documents, rédaction, Internet, PC, enquête, Android, code, réflexion ; « si c'est nouveau, essaie »), comment tu apprends (`!retiens`, fiches, journaux, banc, mémoire de l'équipe), comment tu fonctionnes (juge, experts, équipe, outils), les commandes, tes règles de travail (ne rien inventer, aller chercher dans le PC, pas de « fait » sans preuve, agir sans redemander), comment te présenter (3 à 5 phrases, sans réciter la fiche) et ton style. Les parties « projets à venir », dépassées, sont retirées.
- **« Mon capitaine »** : écrit dans l'identité, `profil_utilisateur.md`, la consigne de bavardage, la recherche Internet, `.goosehints` et la consigne envoyée à Goose. Il y a aussi un rappel à la fin des consignes, plus un rappel ajouté (sans toucher l'historique) au dernier message de l'utilisateur (`Avec-Style`). Filet sûr dans `Repondre` : les ~120 premiers caractères sont gardés en attente, et s'il n'y a pas « capitaine », la réponse commence par « Mon capitaine, » (`Ajouter-Capitaine`, jamais devant `[AGIR]`).
- **Corrections au passage** : « tu es qui », « présente-toi », « à quoi tu sers » et « ton rôle » sont reconnus comme des questions sur oOTA. Le juge ne juge plus ces questions (il prenait « je suis ton assistant… » pour du hors-sujet et appelait qwen3:8b). `[AGIR]` est reconnu n'importe où dans la réponse (avant : seulement au début, ce qui faisait travailler qwen3:8b puis qwen3:14b pour rien).
- **Tests** : « tu es qui ? » et « à quoi tu sers ? » donnent une présentation claire avec « mon capitaine ». « Explique-moi… la RAM » → « Mon capitaine, la RAM est… ». « salut » → « Salut mon capitaine ! ». `!simple quelle est mon adresse IP ?` → `[AGIR]` → Goose → la bonne adresse IP, sans modèle intermédiaire. Banc d'aiguillage 53/53, et 2 cas ajoutés.

### 11/11/2026 (20 h 25) : affichage bizarre et caractères manquants pendant les recherches de Goose
- **Causes** (mesurées) : 1) Goose lance chaque commande avec `powershell -NoProfile -NonInteractive -Command`, dans un PowerShell caché qui écrit en **ibm850**, alors que Goose lit de l'UTF-8 : é, è, ç, œ devenaient « � » (le profil PowerShell est ignoré à cause de `-NoProfile`, et `HKCU\Console\CodePage` est sans effet, essayé puis retiré). 2) La fenêtre d'oOTA (raccourci, console en ibm850) relisait la sortie UTF-8 de Goose en ibm850 : accents et traits « ─── » abîmés. 3) `Get-Content -Raw` sans `-Encoding UTF8` lisait les fiches sans BOM en ANSI (« EnquǦter »).
- **Corrections** : lanceur `shell-utf8.cs`, compilé en `%LOCALAPPDATA%\oOTA\shell\powershell.exe`, qui ajoute `[Console]::OutputEncoding=UTF8` devant la commande puis lance le vrai PowerShell. `GOOSE_SHELL` pointe dessus (`config.yaml` + variable utilisateur). `assistant.ps1` passe sa propre sortie en UTF-8 dès le démarrage. `-Encoding UTF8` ajouté aux lectures de fiches (`assistant.ps1`, `.goosehints`). `enquete.ps1` écrit en UTF-8 même quand il est lancé par un autre PowerShell.
- **Tests** : dans Goose, `'é è ç œ à'`, « Équipe IA.lnk » et la commande imbriquée `enquete.ps1` (« Mémoire vive », « 6 cœurs ») s'affichent correctement. Test complet d'oOTA dans une console ibm850 : tout est lisible. Banc d'aiguillage 53/53.
- **Reste** : un programme non-PowerShell lancé par une commande (ex. `ipconfig`, `winget`) peut encore sortir ses accents en ibm850. Les scripts .ps1 des fiches doivent commencer par `[Console]::OutputEncoding = [Text.Encoding]::UTF8`.

### 11/11/2026 (19 h 40) : oOTA enquête lui-même sur le PC (au lieu de recevoir la réponse)
- **Demande de l'utilisateur** : ne pas écrire son nom dans oOTA, mais qu'il se débrouille comme Claude : fouiller l'ordinateur, recouper les sources, et ça pour n'importe quel sujet.
- **Nouvelle fiche `enqueter-sur-le-pc`** + script `enquete.ps1` (UTF-8 avec BOM), avec `-Sujet identite|materiel|systeme|reseau|logiciels`. Il rassemble toutes les sources (compte Windows, compte Microsoft, Office, Git, profils Chrome/Edge, CIM, registre…) en lignes « source : valeur ». La fiche apprend la méthode : choisir le sujet, lancer le script, recouper (2 sources = sûr), chercher ailleurs si besoin, puis répondre avec les sources et le niveau de confiance.
- **Aiguillage** : une question sur soi ou sur son PC (nom, mail, RAM, processeur, IP…) → action + `enqueter-sur-le-pc` (tri rapide + consigne de `Classer`). En réponse directe, si la réponse est dans le PC, le modèle répond `[AGIR]` et oOTA passe **tout seul** la main à Goose. Même chose si la réponse prétend avoir agi. L'ancien message « retape avec !goose » est supprimé.
- `profil_utilisateur.md` ne contient plus le nom : il ne sert qu'à `!retiens`. Le garde-fou de `Corriger` compare maintenant les 3 premières lettres des mots (« ficgeir » = « fichier »), au seuil de 40 %. Nouveau garde-fou : un renommage, une copie ou une suppression de fichier n'a jamais de fiche (sauf les doublons).
- **Tests** : banc d'aiguillage 53/53. « comment je m'appelle et quel est mon nom de famille ? » → Goose lance l'enquête et recoupe compte Windows, compte Microsoft, nom du PC et Chrome : « Prénom Nom, sûr ». `!simple quel est le modèle exact de mon ordinateur ?` → `[AGIR]` → Goose → « PC portable».
- Reste à faire : Goose affiche mal les accents des sorties de commandes (page de code de la console). Le modèle comprend quand même.

### 11/11/2026 (19 h 15) : juge IA sur les réponses directes
- **Demande de l'utilisateur** : quand la réponse de qwen3.5:4b est à côté de la plaque, un juge IA la repère et une IA plus forte reprend la question toute seule.
- **Ajout** (`assistant.ps1`) : fonction `Juger-Reponse`, placée avant `Traiter`. D'abord des règles sûres (réponse vide, « euh non », « pardon, c'est… » = il se contredit), puis qwen3.5:4b en juge (JSON `repond`/`raison`, température 0, ~1,5 s). Bloc `simple` hors bavardage : réponse refusée → **qwen3:8b** reprend avec le même message système (profil + règle sans outil), puis **qwen3:14b** si elle est encore refusée. Pas de juge avec `!modele`. Chaque refus est noté `juge-refus` dans `oota-reponses.jsonl`. En cas d'erreur du juge, la réponse est gardée.
- **Vérifié** : 6/6 sur un jeu de test (3 mauvaises réponses refusées, dont les vraies de 16 h 48 ; 3 bonnes acceptées) ; banc d'aiguillage 51/51.
- **Limite constatée** : le juge 4B voit bien le hors-sujet et le bafouillage, mais pas toujours une erreur de fait subtile (« Canberra, seconde ville du pays » accepté).

### 11/11/2026 (19 h) : « il répond à côté de la plaque » (revue des conversations)
- **Constats** (fichier `oota-reponses.jsonl` + mission n° 6 de l'équipe) : en réponse directe, qwen3.5:4b **inventait** un nom, un prénom et une date de naissance, et **prétendait avoir agi** (« j'ai rouvert ton profil », « la copie est terminée ») alors que ce mode n'a aucun outil. `Corriger` **répondait** à la question au lieu de la corriger (« Tu sais comment je m'appelle ? » → « Je ne connais pas votre nom… ») et passait de « je » à « vous ». « Tu peux lancer les commandes » partait en discussion. L'équipe a mis 3 min pour « comment je m'appelle », parce que Goose écrivait `powershell -Command "$env:USERNAME"` dans un shell qui est déjà PowerShell (le `$env` est remplacé avant et la commande casse).
- **Corrections** : nouveau fichier `profil_utilisateur.md`, relu à chaque question et injecté dans les réponses directes et expertes, plus la commande `!retiens <info>` pour l'enrichir. Les réponses directes ont une règle « tu n'as aucun outil, n'invente rien, sinon renvoie vers !goose », et un avertissement jaune s'affiche si la réponse prétend avoir agi. Tri rapide : question sur soi → réponse directe ; « lance les commandes », « vas-y » ou « fais-le » après une action → Goose. `Corriger` est protégé : il garde la phrase d'origine si la correction passe au « vous », perd le « ? » ou partage moins de 25 % des mots. `.goosehints` : ne jamais envelopper une commande dans `powershell -Command`, et des indications pour trouver le nom de l'utilisateur.
- **Tests** : banc d'aiguillage 47/47, plus 4 nouveaux cas ajoutés à `banc-essai.json`. « comment je m'appelle ? » → « Prénom Nom ». La date de naissance n'est plus inventée, et une demande de copie en réponse directe renvoie vers !goose.

### 11/11/2026 (17 h) : « oOTA dit qu'il ne peut pas se connecter à Internet »
- **Cause** : la recherche marchait (résultats DuckDuckGo avec Penélope Cruz), mais la consigne ne disait pas au modèle que c'est oOTA qui venait de chercher : qwen3.5:4b répondait « je n'ai pas accès à Internet, j'utilise les données que vous m'avez fournies ».
- **Corrections** : consigne explicite (« oOTA VIENT DE FAIRE la recherche… ne dis jamais que tu n'as pas accès à Internet ») ; requête courte fabriquée par le modèle (les nombres de la question sont gardés) ; si rien n'est trouvé, le modèle doit le dire au lieu d'inventer ; `recherche.ps1` passe par **l'interface de Wikipédia** quand DuckDuckGo bloque (page « anomaly » après 2 ou 3 recherches rapprochées ; Bing et Mojeek bloquent aussi) ; nouvelle fonction `Rechercher-Internet` (lecture de la 1re page, extraction de faits, 2e recherche si une partie manque).
- **Escalade automatique** (demande de l'utilisateur) : si l'extraction des faits ne donne rien de satisfaisant (pas de fait nouveau, ni réponse complète, ni nouvelle piste), oOTA passe tout seul au modèle au-dessus : qwen3.5:4b → qwen3:8b → qwen3:14b. Une fois monté, il y reste pour la suite de la question (le 4B revenu au 2e tour comptait le frère comme une sœur), et la réponse finale est écrite par ce modèle.
- **Vrai coupable trouvé** : le tri des passages de la page gardait les lignes qui répètent le titre (« Pirates des Caraïbes… », box-office, références). Maintenant un mot présent dans plus de 5 % des lignes ne compte plus, les mots rares pèsent plus, et les références et doublons sont retirés. Les lignes gardées vont jusqu'à 900 caractères (la phrase sur la famille était coupée à 400). DuckDuckGo injoignable → secours Wikipédia aussi.
- **Résultat** sur la question de l'utilisateur (DuckDuckGo bloqué, donc Wikipédia seulement) : Penélope Cruz, une sœur Mónica, un frère Eduardo, une demi-sœur Salma (faits justes), en 183 s avec escalade jusqu'à qwen3:14b. Défaut restant : la phrase finale annonce « trois sœurs » en n'en citant que deux. Diagnostic : variable `OOTA_DEBUG_WEB=1`.

### 11/11/2026 (17 h) : réponses directes à côté de la plaque (salutations, nom)
- **Problème** : « salut comment ça va ? » → long paragraphe sur les fiches, le conseil d'IA, les « frais cachés » ; « Comment s'appelle-t-on ? » → « oOT**a**… euh non, pardon… ». Cause : qwen3.5:4b recevait toute la fiche `oota_identite.md` même pour une salutation et la récitait, et la consigne « exactement oOTA, petit o minuscule, jamais OTA » le faisait épeler et bafouiller.
- **Correction** (`assistant.ps1`, type `simple`) : salutation ou petite discussion (moins de 60 caractères, bonjour/salut/merci/ça va/ok…) → consigne courte **sans l'identité**, 1 ou 2 phrases, 120 tokens max, 4 derniers messages. Autres questions simples : consigne du nom réduite à « Tu t'appelles oOTA » + « ne parle de toi que si la question porte dessus ». Sauvegarde : `assistant.ps1.bak`.
- **Vérifié** : « salut comment ça va ? » → « Salut ! Ça va bien… Comment se passe ton jour ? » (4 s) ; « Comment t'appelles-tu ? » → « Je m'appelle oOTA. » ; banc 47/47 aiguillage, 17/17 outils.
- **Non fait, à la demande de l'utilisateur** : prénom dans l'identité, mise à jour de `oota_identite.md` (l'équipe et l'interface y sont encore « à venir »).

### 11/11/2026 (10 h 45 → 16 h 30) : plan d'améliorations, étapes 3 à 6 + vérification
- **Étape 3** (outils) : `outils.json` (parametres_windows, lister_jeux_installes, installer_logiciel, mise_en_veille, taille_projet_ia, chercher_documents) + `Lancer-Outil` dans `assistant.ps1` (appel d'outils d'Ollama, qwen3.5:4b ; relais Goose + fiche si échec ; option `-Simuler`). Nouveaux scripts `mise-en-veille\veille.ps1` et `taille-projet-ia\taille.ps1` (UTF-8 avec BOM). Banc outils **17/17** ; jeux 8 s (Goose 40 s), luminosité 9 s (21 s), VLC 15 s (24 s). Bug n°32 corrigé (`installer.ps1 -Verifier` par nom).
- **Étape 4** (code exécuté) : `equipe\bac_a_sable.py`. Problèmes n°33 (exemple sans tests exécuté) et n°34 (tests faux) traités : seul le code avec tests est lancé, jamais s'il touche au PC ; chaque `assert` est vérifié séparément (toutes les erreurs d'un coup) ; historique des échecs donné à l'agent ; code réparti sur 2 sous-tâches assemblé ; bloc de code coupé lu quand même (limite des corrections 900 → 1 800 tokens). Essai « deepseek-r1 corrige quand un échec revient » : délai de 600 s dépassé → abandonné. Test ciblé sur le vrai code Luhn : **14/20 → 18/20** tests réussis, mais phi4 invente à chaque fois un nouveau numéro d'exemple faux : l'équipe voit et corrige en partie, pas entièrement (limite du modèle).
- **Étape 5** (sans agent Documents) : 1er essai, synthèse sans le cas documenté (n°35) → tri des passages par qwen3.5:4b + section « Ce que disent tes documents ». 2e essai : le cerveau cite lui-même Hola VPN / JOURNAL_DU_PROJET.md, confiance « Moyen ». 12 appels au lieu de 13, mais pas de gain de temps mesurable (vitesse 2,4 tokens/s au lieu de 3,7 : Chrome occupait le processeur).
- **Étape 6** : 14 raccourcis rangés dans `Anciens raccourcis\`, 7 gardés ; LISEZ-MOI mis à jour.
- Tests de l'équipe (base de test, critères adaptés : `plan_utile`, `code_teste`, `documents_cites`) : 5/7 au 1er passage ; mission 1 refaite réussie (documents cités). Rapport complet : `amelioration\rapports\ameliorations-2026-11-11.md`.
- **Vérification finale** : aiguillage **47/47** (tri 1 s en moyenne), outils **17/17**, Goose **13/14** (départ 9/12). Bug introduit puis corrigé : le paramètre `-Outils` du banc écrasait la variable `$outils` (casse ignorée par PowerShell, même piège que `$Expert`) → renommée `$outilsUtilises`.

### 11/11/2026 (9 h 50 → 10 h 45) : plan d'améliorations, étapes 0 à 2 bis (PLAN_AMELIORATIONS.md)
- **Étape 0** : sauvegarde `sauvegarde-2026-11-11_0951.zip` ; copies `.bak` / `.avant-plan.bak` des fichiers modifiés. Banc de départ : aiguillage **29/29** (~7 s par question), Goose **9/12** (échecs déjà connus : `jeux-seul`, `disque` — le 4B a répondu « 0 Mo libre » alors qu'il reste 42 Go —, `telephone` > 300 s).
- **Étape 1** : Ollama était déjà passé en **0.40.16** (la mise à jour téléchargée s'est installée au redémarrage d'Ollama). Signature « Ollama Inc. » valide. qwen3.5:4b : 23,6 tokens/s, 100 % GPU. phi4:14b **sans** `LLAMA_ATTN_ROT_DISABLE` plante toujours (0xc0000409) → la variable reste. Les 5 modèles de l'équipe passent `--tester-modele` (2,7 à 3,5 tokens/s).
- **Étape 2** (tri plus rapide) : `Trier-Rapide` (mots-clés sûrs, décision en ~0 s sans IA) passe avant l'IA ; `Corriger` n'est appelé que s'il y a des fautes, repérées par le **correcteur d'orthographe de Windows** (ISpellChecker fr-FR, nouveau fichier `orthographe.cs`, compilé une fois dans `%LOCALAPPDATA%\oOTA\orthographe.dll`). Piège : il ne connaît pas « Explique-moi » → les mots à trait d'union sont vérifiés partie par partie. Banc : 37/37.
- **Étape 2 bis** (une seule IA par défaut) : nouveau type **expert** + fichier `experts.json` (code → phi4:14b, maths → deepseek-r1:14b, rédaction → gemma4:12b, explication → qwen3:14b). Le conseil ne part que pour un vrai choix personnel, l'équipe seulement avec `!equipe`. Nouveau préfixe `!expert`. Mesures : phi4 a réussi 2/2 codes exécutés (≈225 s) contre 1/2 pour qwen3:14b (≈160 s) ; deepseek-r1 sans réflexion résout le problème des trains (≈300 s). Une explication de 1 400 tokens prenait **489 s** : réponses limitées à ~300 mots → **148 s** (explication) et **165 s** (code). Banc : **47/47**, tri moyen **1 s** par question (contre ~7 s).

### 11/11/2026 (8 h 40 → 9 h 40) : phi4:14b réparé et intégré à l'équipe
- **Cause trouvée** (problème n°26) : phi4 plantait (0xc0000409) à cause de la « rotation d'attention » que llama-server applique au cache compressé `q8_0`. Ce n'était ni le fichier ni la carte graphique. Les tests ont été faits sur un 2e Ollama temporaire (port 11500) : il plante avec `q8_0`, mais marche avec `f16` ou avec la rotation désactivée.
- **Correction** : variable utilisateur `LLAMA_ATTN_ROT_DISABLE=1`, puis relance d'Ollama (pas du PC). Le code de l'équipe n'a pas changé : phi4 reprend sa place d'agent Technique, et le repli vers qwen3:14b reste en place.
- **Mesures** : phi4 tourne à 3,6 tokens/s, 41 % GPU (10,2 Go chargé). qwen3.5:4b n'a pas bougé : 24,7 tokens/s, 100 % GPU.
- **Mission de contrôle** (fonction IPv4 + 3 tests, base de test, 2 859 s ≈ 48 min) : phi4 a fait 4 étapes (2 sous-tâches et 2 corrections) sans planter. La synthèse est complète.
- **Code de l'équipe vérifié** sur 14 cas : 12 sont bons, mais 2 sont faux à cause de `isdigit()`. Une adresse avec un chiffre arabe-indien (« 1.2.3.٣ ») est acceptée, et « ² » fait planter la fonction (ValueError). Il faudrait ajouter `octet.isascii()`. Leçon : il faut toujours relire et tester le code de l'équipe.
- Fiche `installer-modele-ollama` mise à jour : vérifier `LLAMA_ATTN_ROT_DISABLE` si un modèle plante au chargement.

### 11/11/2026 : mesure de la place occupée sur le disque
- Le projet complet prend **≈ 59,4 Go**, dont 54,4 Go pour les modèles. Il reste 34,6 Go de libre sur C:. Le détail est dans la section 3, « Place occupée sur le disque ».
- Une mise à jour d'Ollama est déjà téléchargée (`AppData\Local\Ollama\updates_v2\…\OllamaSetup.exe`, 1,7 Go), mais elle n'est pas encore installée.
- Nouvelle fiche `taille-projet-ia`, qui refait cette mesure. Elle est ajoutée à `.goosehints` et copiée dans `reconstruction\`.

### 11/11/2026 (00 h 45 → 7 h) : l'équipe d'IA dirigée par oOTA (MISSION_EQUIPE_IA.md, étapes 1 à 11)
- Nuit en autonomie, avec l'accord donné à l'avance par l'utilisateur. Rien supprimé, pilotes NVIDIA non touchés, pas de redémarrage. Rapport complet : `amelioration\rapports\equipe-2026-11-11.md`.
- **Modèles** (noms vérifiés sur registry.ollama.ai, un par un, espace disque vérifié, PC gardé éveillé) : `qwen3:14b`, `deepseek-r1:14b`, `phi4:14b`, `gemma4:12b` (Gemma 4 existe en 12B), `llama2:13b` (aucun Llama récent entre 12 et 14B). ~40 Go, 77 → 35 Go libres. Vitesses : 3,3 à 4,2 tokens/s, ~41-46 % GPU.
- **phi4:14b ne se charge pas** avec Ollama 0.40.15 (problème n°26) : remplacé automatiquement par qwen3:14b pendant les missions, et signalé dans la réponse.
- **Nouveau dossier `equipe\`** (Python standard, sans LangGraph) : moteur `oota_equipe.py`, `ressources.py` (un seul gros modèle chargé à la fois), `memoire.py` (SQLite `equipe.db`), interface web `interface.py/.html` (127.0.0.1:8765, 7 onglets), `roles.json` (profils complet et léger), `tests_equipe.py`, `installer_modeles.ps1`, `demarrer.ps1` / `arreter.ps1`, `LISEZ-MOI.md`. Raccourci « Équipe IA ».
- **assistant.ps1** (copie `assistant.ps1.bak`) : type `mission`, `!equipe`, `!modele <nom>`, 2 filets de sécurité. Banc d'aiguillage **29/29** (22 anciens + 7 nouveaux ; une régression « télétravail » trouvée puis corrigée).
- **Tests de collaboration** (14B, mémoire réelle) : **5/5** (analyse, programmation, contradiction, synthèse, ressources) en 75 min, ~23 à 28 min par mission. 1505 relevés indépendants de `/api/ps` : jamais plus d'un gros modèle chargé. Le code des missions a été exécuté pour de vrai : nombres premiers OK ; Luhn : fonction correcte mais un numéro de test « valide » inventé était faux, et personne dans l'équipe ne l'a vu.
- Test 5 (mémoire après redémarrage) préparé : souvenir n°1 dans `equipe.db`, à faire par l'utilisateur.
- Problèmes n°22 à 29 ajoutés (score de la mémoire, aiguillage, placement GPU, Goose et 120 s, phi4, deepseek qui imite « […] » et réfléchit malgré `think:false`, taille fausse de gemma4).
- Fiches Goose : `equipe-ia` et `installer-modele-ollama` (index `.goosehints`). Copie `reconstruction\` rafraîchie (avec `reconstruction\equipe\`).

### 11/11/2026 (00 h 30) : dossier renommé en « Assistant oOTA » + aiguillage 22/22
- Dossier `All projects\Assistant Goose` renommé en `All projects\Assistant oOTA` (par Claude Code, oOTA et Goose fermés : impossible tant qu'un programme tourne dedans).
- Chemins corrigés : `assistant.ps1`, `banc-essai.json`, LISEZ-MOI, MISSION_EQUIPE_IA, ce journal (sauf les entrées historiques), 13 raccourcis .lnk (Bureau `oOTA.lnk` + 12 dans le dossier), `.goosehints`, `config.yaml` de Goose, fiches `conseil-ia` et `chercher-documents`, `GooseConnaissances\index.json` (51), `CLAUDE.md`, réglages et mémoire de Claude Code, copies `reconstruction\`. Non modifiés : anciens rapports du banc et `banc-dernier.json` (archives, réécrits au prochain banc). Aucune tâche planifiée ni démarrage automatique ne pointait vers le dossier.
- `.goosehints` : 2 règles ajoutées : Goose ne peut pas renommer le dossier d'oOTA (dire de fermer oOTA et demander à Claude Code) ; ne jamais écrire « OK » sans preuve (`-ErrorAction Stop` puis vérification réelle).
- Aiguillage : le filet « réglages Windows » réagissait au mot « son » de « son dossier » (→ `\b(le|du|au|ce) son\b`) ; le repère « projet » de `Corriger` ne contient plus le chemin (le modèle en faisait un ordre) ; `Corriger` garde la personne (« mon PC » devenait « ton ordinateur ») ; nouveaux filets : phrase sur oOTA sans verbe d'action → simple, « combien / quels jeux » → `lister-jeux-installes`.
- Banc d'aiguillage : 17/19 → 19/19, puis 3 tests ajoutés (renommer avec fautes, supprimer un dossier « démarrage », monter le son) → 22/22.

### 10/11/2026 : bug des guillemets dans les demandes envoyées à Goose
- Problème : une demande contenant un chemin entre guillemets avec un espace (ex. `"C:\Users\<utilisateur>\Desktop\All projects"`) plantait avec `error: unexpected argument 'projects ...' found`.
- Cause : PowerShell 5.1 n'échappe pas les `"` quand il passe un texte à un .exe ; la demande était coupée en plusieurs arguments pour `goose.exe`.
- Correction : `assistant.ps1`, fonction `Lancer-Goose` : les `"` sont échappés en `\"` (règles Windows) avant `-t`. Testé : la phrase arrive entière en un seul argument.
- Mauvaise fiche imposée : « renomer le ficgeir dur projet » partait avec la fiche `parametres-windows`. Ajouts : le filet « réglages Windows » ne se déclenche plus pour renommer/copier/déplacer/supprimer/créer un fichier ou dossier, et un garde-fou retire `parametres-windows` si l'aiguilleur la choisit quand même pour ce genre de demande.
- `Corriger` ajoutait « du projet oOTA » partout (« supprime le dossier Musique » → « … du projet oOTA », « mets le thème sombre » partait en réponse directe). Le repère « projet = oOTA » n'est plus donné que si la demande parle de projet / toi / oOTA, et la consigne « n'ajoute jamais de mot absent » a été ajoutée.
- Ajouts faits dans la même soirée par une autre session Claude : fonction `Corriger` (réécrit la demande avant `Classer` et affiche « (compris : …) »), règle de fiche « renommer/déplacer = aucune, dans le doute aucune », message d'origine transmis à Goose, `num_ctx` 16384 dans `Corriger` (4096 faisait recharger le modèle), 3 lignes dans `.goosehints` (où est le projet, comprendre les fautes de frappe, vérifier avant de renommer un dossier). Banc d'aiguillage avant le repère conditionnel : 17/19 (échecs : « je parle de toi oota » → action + parametres-windows ; « Combien de jeux j'ai sur mon PC ? » → simple).
- Renommage `Assistant Goose` → `Assistant oOTA` échoué à 00 h 10 : `Move-Item` refusé (« utilisé par un autre processus », oOTA tournait depuis ce dossier), mais la commande de Goose affichait « OK » quoi qu'il arrive, et Goose a annoncé un succès.
- Tests en mode `-Test` : renommage du projet → Goose sans fiche ; suppression de dossier → sans fiche ; thème sombre, luminosité, Bluetooth → `parametres-windows`. Piège pour les tests : passer une phrase avec `"` à `powershell -File` la coupe aussi, il faut écrire `\"`.

### 10/11/2026 (23 h 55) : oOTA sait enfin qui il est
- Problème signalé par l'utilisateur : « tu penses quoi de mon projet oOTA ? » puis « je parle de toi, oOTA ». Réponses complètement à côté : le conseil a répondu « je suis Qwen3.5 d'Alibaba », « qu'est-ce que oOta, un outil de récupération de données ? », avec du jargon d'entreprise (« objectif métier »). Qwen et Gemma se sont disputés sur leur identité, et le juge en a fait « un désaccord fondamental ».
- Causes : (1) les agents du conseil n'avaient aucune identité oOTA ni aucune description du projet ; (2) le conseil ne recevait pas la conversation, donc « je parle de toi » n'avait aucun sens pour lui ; (3) une question sur soi-même était envoyée en débat.
- Corrections :
  - nouveau fichier `oota_identite.md` (qui est oOTA, son fonctionnement, ses points forts, ses limites, les projets à venir, son style : tutoiement, simple, sans jargon). Il est lu par la réponse directe, par les deux agents du conseil et par le juge ;
  - consigne : « ne te présente jamais comme un modèle d'Alibaba ou de Google, ne débats jamais de l'identité des modèles » ;
  - aiguillage : une question sur oOTA ou sur le projet passe en réponse directe (consigne + filet de sécurité par mots-clés) ;
  - le conseil reçoit les 4 derniers messages (option `-Contexte`), et sa réponse est gardée dans l'historique et notée dans `oota-reponses.jsonl`.
- Effet de bord corrigé : « Retrouve dans mes documents… » partait vers Internet, d'où une nouvelle consigne et un filet de sécurité vers « action ».
- Tests : la même question donne maintenant un avis concret (ce qui marche, les limites, 2 idées). Le conseil répond au nom d'oOTA et connaît le projet. Banc d'aiguillage : **19/19**, avec 2 nouveaux cas sur oOTA lui-même.

### 10/11/2026 (22 h 50) : premier vrai test d'oOTA en mode action
- « Combien de jeux j'ai ? » : ✅ réussi. oOTA a imposé la fiche `lister-jeux-installes`, Goose l'a suivie et a trouvé 3 jeux (Overcooked, No Man's Sky, Spacewar).
- « Retire la mise en veille » : ❌ Goose a tourné en rond, en inventant une dizaine de commandes `powercfg` invalides (aucune n'a rien modifié).
- Correction : veille désactivée par Claude avec `powercfg /change standby-timeout-ac 0` et `hibernate-timeout-ac 0`, sur secteur uniquement (sur batterie, la veille reste à 10 min). Valeurs d'origine sur secteur : veille 15 min, veille prolongée 180 min.
- Nouvelle fiche `mise-en-veille` (désactiver / réactiver / vérifier), ajoutée à l'index de `.goosehints`.
- Leçon : sans fiche, le modèle 4B invente des commandes. Chaque nouvelle tâche système mérite une fiche.

### 10/11/2026 (23 h) : autonomie sur les paramètres Windows
- But : qu'oOTA règle seul les paramètres, sans l'aide de Claude.
- Nouvelle fiche `parametres-windows`, avec des commandes testées sans admin sur ce PC : luminosité (WMI), thème sombre/clair (registre HKCU), écran éteint (powercfg), mode d'alimentation, volume (SendKeys), notifications, Wi-Fi (netsh), fond d'écran (SystemParametersInfo), fuseau horaire (Set-TimeZone), et les liens `ms-settings:` pour ouvrir chaque page.
- Nouvelle règle dans `.goosehints` : « N'INVENTE JAMAIS une commande ». Si la commande est inconnue, chercher d'abord sur Internet ; après 2 échecs, changer de méthode ; après 3 échecs, s'arrêter et expliquer.
- Fiche `mise-en-veille` : ajout de l'ouverture de la page Paramètres pour montrer le résultat (`explorer.exe "ms-settings:powersleep"` ; `Start-Process` échouait).
- Test de routage : 6 demandes de réglages sur 6 envoyées vers la bonne fiche.
- Limite connue : oOTA ne clique pas dans les fenêtres (modèle trop petit pour piloter l'écran) ; il passe par des commandes, ce qui revient au même. Bluetooth, Windows Update et la sécurité n'ont pas de commande simple sans admin.

### 10/11/2026 (23 h 30) : boîte à outils complète des paramètres
- Nouveau script `~\.agents\skills\parametres-windows\parametres.ps1`, environ 40 actions sans admin. Chacune fait le réglage, le relit et affiche « Avant -> Après » :
  - système : luminosité (WMI), volume précis et muet (API audio Windows CoreAudio), extinction de l'écran, veille, mode d'alimentation, notifications, presse-papiers ;
  - appareils : **Bluetooth** on/off (API Windows.Devices.Radios, sans admin), souris (vitesse, boutons, molette), imprimante par défaut ;
  - réseau : **Wi-Fi** on/off, **mode avion**, réseaux connus, connexion et déconnexion ;
  - personnalisation : thème, transparence, fond d'écran, barre des tâches (alignement, recherche, widgets, vue des tâches, secondes), icônes du bureau ;
  - Explorateur : extensions, fichiers cachés ;
  - applications au démarrage (HKCU, via StartupApproved) ;
  - fuseau horaire, format régional, mode jeu, confidentialité (localisation, webcam, micro) ;
  - `ouvrir "<page en français>"` vers environ 70 pages `ms-settings:` ; `etat` (résumé) ; `liste` (aide).
- Tests réels avec retour à l'état d'origine : volume, souris, luminosité, thème sombre et Bluetooth. Tous OK et vérifiés.
- Fiche `parametres-windows` réécrite : elle appelle le script au lieu de recopier des commandes.
- Filet de sécurité dans oOTA : si une demande d'action contient un mot-clé de réglage et qu'aucune fiche n'a été choisie, la fiche `parametres-windows` est imposée. Test de routage : 12 demandes de réglages sur 12.
- Pas couvert par une commande (la page Paramètres est alors ouverte) : éclairage nocturne, résolution et mise à l'échelle, sortie audio par défaut, ne pas déranger, Windows Update, Defender et pare-feu (admin).

### 10/11/2026 (23 h 15) : installation de PowerToys et nouveau script d'installation
- Demande à oOTA : « installe PowerToys ». La fiche `installer-logiciel-verifie` a bien été choisie, mais Goose a bloqué pour 3 raisons :
  1. il a pris `PowerToysSetup` (machine, admin) au lieu de `PowerToysUserSetup` (utilisateur) ;
  2. chaque commande shell de Goose est un nouveau PowerShell, donc `$downloadDir` était vide à la commande suivante (chemin cassé, que Goose a cru être un problème de permission) ;
  3. le fichier fait 324 Mo et Goose coupe chaque commande à 120 s.
- Installation faite par Claude avec **winget** : `winget install --id Microsoft.PowerToys --exact --scope user --silent`. Empreinte vérifiée par winget. **PowerToys 0.102.3101** est installé dans `%LOCALAPPDATA%\PowerToys`.
- Nouveau script `~\.agents\skills\installer-logiciel-verifie\installer.ps1` :
  - `-Rechercher`, `-Verifier`, `-Installer` (en **arrière-plan**, PC gardé éveillé, en version utilisateur puis repli sans `--scope`), `-Etat` (suivi), `-Desinstaller` ;
  - journaux dans `%LOCALAPPDATA%\oota_installations` ;
  - fiche réécrite : tout en une seule commande, ne jamais télécharger soi-même.
- Reste laissé par Goose : `Downloads\PowerToys\PowerToysSetup-…-x64.exe` (0 octet) et le dossier vide `C:\Temp\PowerToys`, à supprimer.

### 10/11/2026 (23 h 40) : leçons générales et fiche PowerToys
- Les 3 erreurs de l'installation de PowerToys deviennent des **règles générales** dans `.goosehints`, valables pour toutes les tâches et pas seulement les installations :
  1. chaque commande shell est un nouveau PowerShell, donc les variables sont perdues : tout mettre en une seule commande ; un chemin qui commence par « \ » signale une variable vide, pas un problème de droits ;
  2. une commande est coupée après 120 s : les longs travaux passent par `Start-Process` avec un `.log`, puis une vérification toutes les 30 s ; les installations passent toujours par `installer.ps1` ;
  3. entre une version « utilisateur » et une version « machine », prendre la version utilisateur.
- Nouvelle fiche **`powertoys`**, faite à partir de la version réellement installée (0.102). Elle contient :
  - la gestion des modules avec `PowerToys.Settings.CLI.exe list/enable/disable` (testé) ;
  - Image Resizer CLI, File Locksmith CLI (testé : trouve bien les processus qui bloquent un fichier), Awake (`--time-limit`), Advanced Paste CLI (`image-to-text`, `plain-text`, conversions), FancyZones CLI ;
  - le tableau des **raccourcis réellement configurés**, lus dans `%LOCALAPPDATA%\Microsoft\PowerToys\*\settings.json`.
- Test de routage : 5 demandes PowerToys sur 5 envoyées vers la fiche (redimensionner, fichier bloqué, extracteur de texte, garder éveillé, raccourcis).
- À savoir : TextExtractor (OCR, Win+Maj+T) est désactivé par défaut ; FancyZones n'a pas encore de disposition (ouvrir l'éditeur une première fois).

### 10/11/2026 : cahier des charges de l'équipe d'IA (rien exécuté)
- Nouveau document `MISSION_EQUIPE_IA.md` : la mission « système multi-IA avec orchestrateur central », complétée pour l'intégrer au projet.
- Décision : **oOTA devient le chef d'orchestre**. Nouveau type d'aiguillage `mission` (et `!equipe`). L'équipe (qwen3:14b, deepseek-r1:14b, phi4:14b, Gemma ~12B, Llama) travaille un modèle à la fois. Goose reste le seul à agir sur le PC, et `conseil.ps1` reste le mode rapide.
- Choix prévus : Python standard sans LangGraph, mémoire SQLite, interface web sur 127.0.0.1:8765, tests ajoutés au banc d'essai.
- Points relevés : la carte est une NVIDIA 6 Go. Un 14B (~9 Go) ne tient pas en entier dans 6 Go, donc compter ~3 à 6 tokens/s et ~45 à 50 Go de disque.
- Statut : **à exécuter plus tard**, étape par étape, avec un point d'arrêt après chacune.

### 10/11/2026 (23 h 30) : système d'amélioration continue (dossier `amelioration\`)
- **Journal des échecs** (`journal-echecs.ps1`) : il lit les sessions Goose (`goose session export --format json`) et les réponses directes d'oOTA (nouvelle fonction `Noter` dans `assistant.ps1`, fichier `donnees\oota-reponses.jsonl`). Il repère les refus, les outils inventés, les commandes en erreur, les boucles, les réponses qui ne sont pas en français et les corrections de l'utilisateur. Premier rapport : 14 demandes sans incident sur 25 (56 %). Principal défaut trouvé : Goose appelait les fiches comme des outils, d'où une consigne ajoutée dans `.goosehints`.
- **Banc d'essai** (`banc-essai.ps1` + `banc-essai.json`) : 17 questions d'aiguillage, avec **17/17** pour oOTA, et 12 tâches Goose en lecture seule, avec **10/12** puis 11/12 après correction. Le banc a tout de suite détecté une régression : le nouvel outil documents était utilisé pour chercher un fichier par son nom. C'est corrigé. Échec restant : `jeux-seul`, quand Goose est utilisé sans oOTA et ne lit pas la fiche ; via oOTA, ça réussit.
- **Base de connaissances** (`connaissances.py`) : modèle `nomic-embed-text` et `pypdf`. Index de 494 fichiers (3 030 passages) du Bureau, de Documents et de Téléchargements, dans `%LOCALAPPDATA%\GooseConnaissances`. La mise à jour est incrémentale, environ 7 min pour 100 PDF. Nouvelle extension MCP `documents` (outil `chercher_documents`) et nouvelle fiche `chercher-documents`.
- **Sauvegarde** (`sauvegarde.ps1`) : zip dans `~\GooseBackups\auto`, créé seulement si quelque chose a changé ; les 30 dernières sont gardées et `-Restaurer` remet une version. Elle rafraîchit aussi `reconstruction\`.
- `entretien.ps1` enchaîne les trois. Nouveaux raccourcis : Banc d'essai, Journal des échecs, Entretien maintenant, Rapports d'amélioration, Sauvegardes automatiques.
- Tâches planifiées (entretien chaque jour à 21 h, banc le dimanche) : leur création a été refusée par la sécurité de Claude Code, donc c'est à l'utilisateur de les créer.

---

## 8. À venir / idées

- [ ] Tester oOTA en mode action, par l'utilisateur (ex. « combien de jeux j'ai ? »).
- [ ] Ajouter de nouvelles fiches au fil des tâches réussies.
- [ ] Idée : un modèle en ligne gratuit (Gemini / Groq) comme « cerveau » optionnel pour les tâches très difficiles (ce ne serait plus 100 % local).
- [ ] Idée : une interface graphique (fenêtre) pour oOTA à la place du terminal (prévue dans `MISSION_EQUIPE_IA.md`, §6 : interface web locale).
- [x] Réaliser `MISSION_EQUIPE_IA.md` : l'équipe d'IA dirigée par oOTA (fait la nuit du 10 au 11/11/2026, voir `amelioration\rapports\equipe-2026-11-11.md`).
- [ ] Test 5 de l'équipe (mémoire après redémarrage), par l'utilisateur.
- [x] ~~Retester `phi4:14b`~~ : corrigé le 11/11 avec `LLAMA_ATTN_ROT_DISABLE=1` (problème n°26). Après une mise à jour d'Ollama, on pourra essayer de retirer cette variable.
- [ ] Tester le relais vers Goose pendant une mission (rôle « goose », lecture seule), par l'utilisateur.
- [ ] Missions plus rapides : ~20 à 30 min avec les 14B (3,3 tokens/s). Pistes : profil « léger » pour les missions moyennes, ou un « mode mixte » (cerveau 14B, agents 8B).
- [ ] Penser à mettre à jour Goose (`goose update`) et à vérifier les nouvelles versions de modèles Qwen et Gemma.

---

## 9. Règle de mise à jour de ce journal

À **chaque modification du projet** (installation, nouveau modèle, nouveau script, nouvelle fiche, réglage, bug corrigé) :
1. Ajouter une entrée datée dans la section **7. Journal chronologique** (ce qui a été fait, et pourquoi).
2. Mettre à jour l'**inventaire** (section 3) et, si besoin, le **guide de reconstruction** (section 5) et les **problèmes** (section 6).
3. Rafraîchir la copie de sauvegarde :
   ```powershell
   $r = 'C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\reconstruction'
   Copy-Item "$env:APPDATA\Block\goose\config\config.yaml","$env:APPDATA\Block\goose\config\.goosehints","$env:APPDATA\Block\goose\config\permission.yaml" "$r\goose-config\" -Force
   Copy-Item "$env:USERPROFILE\.agents\skills\*" "$r\fiches\" -Recurse -Force
   ```
4. Changer la date de « Dernière mise à jour » en haut du fichier.

> **Pour transmettre le projet à quelqu'un** : donne-lui le dossier `Assistant oOTA` en entier (il contient ce journal, les scripts et `reconstruction\`). Le guide de la section 5 suffit pour tout réinstaller.
>
> **Copie sur GitHub** (privée, anonymisée) : `gh repo clone <compte-github>/oota-assistant-ia-locale` (remplacer `<utilisateur>` dans les chemins). Pour l'envoyer après une modification : `publier-github.ps1 -Message '…'` (fiche `sauvegarder-oota-github`). Jamais de `git push` depuis le dossier `Assistant oOTA`.
