# Mission : l'équipe d'IA locale dirigée par oOTA

> **Statut : cahier des charges, à NE PAS exécuter pour l'instant.**
> Ce document décrit le travail à faire plus tard. Il complète la mission d'origine pour qu'elle s'intègre au projet existant **oOTA** (voir `JOURNAL_DU_PROJET.md`).
> Rédigé le 10/11/2026.

---

# 0. Contexte : ce qui existe déjà et ce qui change

Le projet n'est pas un nouveau projet. Il **prolonge oOTA**, qui fonctionne déjà :

| Brique existante | Fichier | Rôle actuel | Rôle dans la nouvelle mission |
|---|---|---|---|
| **oOTA** | `assistant.ps1` | Aiguilleur : simple / récent / important / action | **Devient le chef d'orchestre** de toute l'équipe |
| Conseil d'IA | `conseil.ps1` | Qwen 3.5 + Gemma 4 débattent, un juge fusionne | Reste le **mode rapide** (2 agents légers, ~2 min) |
| Goose | `goose.exe` + fiches | Agit sur le PC (fichiers, commandes, adb…) | Reste **le seul à agir sur le PC**. L'équipe réfléchit, Goose exécute |
| Base de connaissances | `amelioration\connaissances.py` | Recherche dans les documents par le sens (`nomic-embed-text`) | Sert de **mémoire documentaire** à l'agent Gemma |
| Banc d'essai | `amelioration\banc-essai.ps1` | Mesure l'aiguillage et Goose | Accueille les **tests de collaboration** (section 7) |
| Journaux | `conseil_logs\`, `amelioration\donnees\` | Trace des débats et réponses | Même principe pour les missions d'équipe |

### Le principe clé : oOTA est le chef d'orchestre

- **oOTA** n'est pas un modèle de plus : c'est **le programme qui dirige**. Il reçoit la demande, décide, distribue le travail, surveille la machine et rend le résultat.
- Pour réfléchir à son plan, oOTA utilise un **« cerveau »** configurable (par défaut `qwen3:14b` en mode équipe, `qwen3.5:4b` pour l'aiguillage rapide).
- Les autres modèles sont **ses agents** : il les appelle un par un, leur donne un rôle, récupère leur travail et les fait se critiquer.
- L'utilisateur ne parle **qu'à oOTA**. Il ne choisit un modèle à la main que s'il le veut (`!modele ...`).

```
                        Toi
                         │
                         ▼
        ┌──────────────────────────────────┐
        │  oOTA  (chef d'orchestre)         │
        │  aiguillage → plan → distribution │
        │  surveillance RAM / VRAM / CPU     │
        │  mémoire commune (SQLite)          │
        └───┬───────────┬───────────┬───────┘
            │           │           │
  simple / récent   conseil rapide   MISSION D'ÉQUIPE (nouveau)      action
  (déjà existant)   (conseil.ps1)    un agent à la fois :            → Goose + fiche
                                     DeepSeek → Phi-4 → Gemma →       (déjà existant)
                                     Llama (critique) → Qwen (synthèse)
                         └──────── Ollama (127.0.0.1:11434) ────────┘
```

### Nouveau type d'aiguillage : « mission »

L'aiguilleur d'`assistant.ps1` gagne un 5ᵉ type :

| Type | Quand | Qui travaille |
|---|---|---|
| `simple` | inchangé | réponse directe |
| `recent` | inchangé | recherche web + réponse |
| `important` | question de réflexion courte | conseil rapide (Qwen 3.5 + Gemma 4) |
| **`mission`** | tâche complexe en plusieurs étapes : analyse de bug, étude, comparaison approfondie, écriture + relecture de code, projet | **équipe complète dirigée par oOTA** |
| `action` | inchangé | Goose + fiche |

- Préfixe pour forcer : `!equipe ...` (et `!modele <nom> ...` pour imposer un modèle).
- Si une mission a besoin d'**agir sur le PC** (lire un fichier, lancer un test), oOTA ne le fait pas faire aux agents : il prépare la consigne et la **confie à Goose**, avec la fiche adaptée, puis réinjecte le résultat dans la mission.

---

# 1. Configuration de l'ordinateur

| Élément | Valeur connue (journal) | À revérifier au moment de l'exécution |
|---|---|---|
| Système | Windows 11 Pro 23H2 (22631) | — |
| Processeur | Intel Core i7, 6 cœurs / 12 threads | charge au repos |
| RAM | 32 Go | RAM libre réelle |
| Carte graphique | **NVIDIA 6 Go**, **6 Go**, Pascal 6.1, pilote 573.71 | `nvidia-smi` |
| Ollama | 0.40.15 | `ollama --version` |
| Python | 3.14 (`C:\Python314`) | `python --version` |

Commandes de diagnostic à lancer (lecture seule) :

```powershell
nvidia-smi --query-gpu=name,memory.total,memory.used,driver_version --format=csv
Get-CimInstance Win32_OperatingSystem | Select-Object @{n='RAM libre (Go)';e={[math]::Round($_.FreePhysicalMemory/1MB,1)}}
Get-PSDrive C | Select-Object @{n='Libre (Go)';e={[math]::Round($_.Free/1GB,1)}}
ollama --version; ollama list; ollama ps
python --version
```

**Présenter les résultats à l'utilisateur avant toute modification.**

---

# 2. Les modèles de l'équipe

### Réalité matérielle à garder en tête

- Un modèle **14B en Q4 pèse environ 8 à 10 Go**. Il **ne tient pas** dans les 6 Go de la carte graphique : environ 50 à 60 % sur la carte, le reste sur le processeur.
- Vitesse attendue : **environ 3 à 6 tokens/s** (contre ~22 pour `qwen3.5:4b`). Une mission d'équipe complète prendra donc **plusieurs minutes (5 à 20 min)**. C'est normal et doit être affiché à l'utilisateur.
- Espace disque nécessaire : **environ 45 à 50 Go** pour les 5 modèles. Vérifier avant chaque téléchargement.

### Modèles à installer (noms et tailles à vérifier sur https://ollama.com/library avant chaque `pull`)

| Rôle dans l'équipe | Modèle demandé | Taille approx. (Q4) | Remarques |
|---|---|---|---|
| Cerveau d'oOTA + synthèse | `qwen3:14b` | ~9 Go | Mode réflexion à couper (`think:false`) sauf pour le plan |
| Raisonnement | `deepseek-r1:14b` | ~9 Go | Modèle « qui réfléchit » : garder sa réflexion dans le journal, ne montrer que sa conclusion |
| Technique / code | `phi4:14b` | ~9 Go | Ne connaît pas le paramètre `think` : réutiliser le repli de `conseil.ps1` |
| Documents | Gemma intermédiaire : chercher une version 12B (Gemma 4 si elle existe dans cette taille, sinon `gemma3:12b`) | ~8 Go | Utilise la base de connaissances (`connaissances.py`) |
| Critique / relecture | Llama : pas de Llama récent connu entre 12B et 14B → vérifier ; sinon `llama2:13b` | ~7 Go | `llama2:13b` est ancien (2023) : à garder comme **comparaison historique**, pas comme juge fiable |

Modèles **déjà installés, à conserver** (ne rien supprimer) : `qwen3.5:4b`, `gemma4:e2b-it-qat`, `qwen3:8b`, `qwen3:4b-instruct-2507-q4_K_M`, `nomic-embed-text`.

Règles d'installation (reprises des problèmes déjà rencontrés, voir journal §6) :
1. Un seul `ollama pull` à la fois, et seulement après accord de l'utilisateur.
2. PC gardé éveillé pendant le téléchargement (`SetThreadExecutionState`, problème n°7).
3. Après chaque modèle : test individuel (une question simple, mesure des tokens/s et du placement avec `ollama ps`), résultat noté dans le journal.

---

# 3. oOTA, chef d'orchestre central

### Choix technique

- **Langage : Python 3.14, bibliothèque standard uniquement** (`urllib`, `sqlite3`, `http.server`, `json`, `threading`). Aucun nouveau logiciel à installer.
- **LangGraph : étudié mais écarté par défaut.** Il ajoute des dizaines de dépendances pour un besoin (enchaîner des appels un par un) que 300 lignes de Python couvrent. À reconsidérer seulement si le graphe de tâches devient très complexe.
- `assistant.ps1` reste le point d'entrée (raccourci oOTA du Bureau). Pour une mission, il appelle le moteur Python :
  `python -I "<projet>\equipe\oota_equipe.py" --mission "<demande>"`
  ou envoie la mission à l'interface web si elle est lancée.

### Responsabilités d'oOTA (les 11 demandées)

| # | Responsabilité | Comment oOTA le fait |
|---|---|---|
| 1 | Recevoir la demande | terminal oOTA ou interface web |
| 2 | Comprendre la tâche | aiguilleur `qwen3.5:4b` (JSON imposé, déjà en place) |
| 3 | Décomposer | le cerveau (`qwen3:14b`) produit un **plan JSON** : liste de sous-tâches avec `id`, `consigne`, `role`, `depend_de` |
| 4 | Choisir les agents | table des rôles (`equipe\roles.json`), modifiable ; le plan peut proposer un autre modèle si plus adapté |
| 5 | Transmettre consigne + contexte | chaque agent reçoit : la demande, sa sous-tâche, les résultats utiles des agents précédents, les souvenirs trouvés dans la mémoire |
| 6 | Récupérer les réponses | stockées dans la mémoire commune (table `echanges`) |
| 7 | Comparer | un passage de comparaison liste les **points d'accord** et les **points de désaccord** |
| 8 | Demander une vérification | s'il y a désaccord : chaque agent concerné reçoit l'argument opposé et doit **justifier ou corriger** (1 tour, 2 au maximum) |
| 9 | Critique croisée | l'agent critique (Llama, ou un autre si plus adapté) relit le travail des autres et note les erreurs |
| 10 | Réunir | tous les résultats + critiques + justifications sont transmis à la synthèse |
| 11 | Réponse finale | Qwen écrit la synthèse : conclusion, désaccords restants, niveau de confiance |

### Rôles par défaut (configurables dans `equipe\roles.json`)

```json
{
  "cerveau":   { "modele": "qwen3:14b",       "mission": "planifier et synthétiser" },
  "raisonnement": { "modele": "deepseek-r1:14b", "mission": "causes possibles, logique, problèmes complexes" },
  "technique": { "modele": "phi4:14b",        "mission": "code, analyse technique" },
  "documents": { "modele": "gemma3:12b",      "mission": "chercher et résumer les documents disponibles" },
  "critique":  { "modele": "llama2:13b",      "mission": "relire, vérifier, contredire" },
  "secours":   { "modele": "qwen3:8b",        "mission": "remplace un agent indisponible" }
}
```

- Si un modèle n'est pas installé, oOTA prend le `secours` et **le dit** dans la réponse.
- Mode léger possible : la même équipe avec les modèles déjà installés (4B / 8B), pour tester toute la mécanique avant de télécharger les 14B.

### Exemple : « Analyse ce bug et trouve son origine »

1. oOTA (aiguilleur) : type `mission`. Le cerveau écrit le plan.
2. Si un fichier doit être lu, oOTA le fait lire **par Goose** (fiche imposée), puis garde le contenu comme contexte.
3. DeepSeek : causes possibles, classées par probabilité.
4. Phi-4 : analyse technique du code, en tenant compte des causes de DeepSeek (il peut les contester).
5. Gemma : ce que disent les documents et la mémoire (bugs proches déjà vus).
6. Llama : critique de 3 à 5 points sur les conclusions des trois autres.
7. Si désaccord (ex. DeepSeek et Phi-4 n'accusent pas la même cause) : chacun reçoit l'argument de l'autre et répond « je maintiens parce que… » ou « je corrige… ».
8. Qwen : synthèse finale qui cite les désaccords restants.

C'est cette chaîne (chaque agent **lit** le travail des précédents) qui garantit une vraie confrontation, et pas cinq réponses indépendantes.

---

# 4. Gestion des ressources

Fonctionnement obligatoire avec des 14B : **un seul gros modèle chargé à la fois.**

1. Avant chaque appel : lire la RAM libre (`Win32_OperatingSystem`), la VRAM (`nvidia-smi`) et `GET /api/ps` d'Ollama.
2. Si un autre modèle est chargé : le décharger (`POST /api/generate` avec `"keep_alive": 0`).
3. Charger le modèle, envoyer la tâche, récupérer la réponse.
4. Le décharger aussitôt (`keep_alive: 0`), sauf s'il est rappelé juste après.
5. Passer au suivant avec les résultats.

Règles chiffrées (à ajuster pendant les tests) :
- RAM libre < 12 Go → ne pas charger de 14B, prendre le modèle `secours`.
- `num_ctx` à 8192 pour les 14B (16384 coûterait trop de mémoire).
- `OLLAMA_MAX_LOADED_MODELS=2` reste réglé pour le conseil rapide ; en mode mission, oOTA décharge lui-même.
- Temps maximum par agent : 10 min ; au-delà, oOTA abandonne cet agent, le note et continue.
- Pas de mise en veille pendant une mission (même mécanisme que `conseil.ps1`).
- Ne jamais lancer une mission pendant qu'une autre fenêtre oOTA ou Goose travaille (problème n°12 : Ollama traite une demande à la fois).

Mesures enregistrées pour chaque appel : modèle, durée, tokens/s, RAM et VRAM avant/après, placement GPU/CPU. Elles alimentent l'interface et le banc d'essai.

---

# 5. Mémoire commune

**Base SQLite** : `equipe\memoire\equipe.db` (un seul fichier, persistant, sauvegardé par `sauvegarde.ps1`).

| Table | Contenu |
|---|---|
| `projets` | projets en cours (nom, description, état) |
| `missions` | chaque demande : date, plan, état, synthèse finale, durée |
| `echanges` | chaque réponse d'agent : mission, rôle, modèle, consigne, réponse, durée |
| `desaccords` | point contesté, positions de chaque agent, justification, résolu ou non |
| `decisions` | décisions prises et pourquoi |
| `souvenirs` | informations importantes à retenir (texte + vecteur `nomic-embed-text`) |

- **Documents de référence** : ils restent dans la base de connaissances existante (`connaissances.py`), on n'en crée pas une deuxième.
- **Retrouver le passé** : avant chaque mission, oOTA cherche par le sens dans `souvenirs` et `missions` (même méthode que `connaissances.py`) et donne les 3 à 5 résultats les plus proches aux agents.
- **Consulter / modifier / supprimer** : depuis l'interface web (onglet Mémoire) et en ligne de commande (`oota_equipe.py --memoire lister|chercher|modifier|supprimer`).
- Aucune donnée personnelle sensible (mot de passe, clé) ne doit être enregistrée.

---

# 6. Interface de pilotage

- **Serveur web local** en Python standard (`http.server`), adresse **`http://127.0.0.1:8765` uniquement** (jamais `0.0.0.0` : rien n'est accessible depuis le réseau ou Internet).
- Une seule page HTML, sans bibliothèque externe chargée depuis Internet.
- Onglets :
  1. **Discussion** avec oOTA (même aiguillage que le terminal).
  2. **Mission en cours** : plan, agent qui travaille, avancement, temps écoulé, RAM/VRAM.
  3. **Analyses** : la réponse de chaque agent.
  4. **Désaccords** : points contestés et justifications.
  5. **Synthèse** finale.
  6. **Mémoire** : consulter, modifier, supprimer.
  7. **Réglages** : rôles et modèles (édite `roles.json`), choix manuel d'un modèle pour une demande.
- Le terminal oOTA reste utilisable : l'interface est un plus, pas un remplacement.

---

# 7. Tests de collaboration

Ajoutés au banc d'essai (`amelioration\banc-essai.json`, nouvelle catégorie `equipe`). Chaque test est noté **réussi / échoué** avec la preuve (extrait du journal de mission). On ne prétend jamais qu'un agent a vérifié quelque chose s'il n'a pas été réellement appelé : le journal fait foi.

| Test | Demande | Critère de réussite |
|---|---|---|
| 0. Aiguillage | 10 demandes variées | les missions partent en `mission`, le reste ne change pas (les 12 anciens tests doivent toujours passer) |
| 1. Analyse | question complexe (ex. « pourquoi mon PC chauffe sans rien d'ouvert ? ») | le plan contient au moins 3 sous-tâches attribuées à des rôles différents |
| 2. Programmation | « écris une fonction Python qui… » | Phi-4 écrit, Llama ou DeepSeek trouve au moins une remarque, la version finale en tient compte |
| 3. Contradiction | problème à avis partagés | au moins un désaccord détecté, une justification demandée et visible dans `desaccords` |
| 4. Synthèse | reprendre le test 1 | la réponse finale cite les apports de chaque agent et les désaccords restants |
| 5. Mémoire | enregistrer une info, **redémarrer le PC**, la redemander | l'info est retrouvée |
| 6. Ressources | lancer une mission complète | jamais deux 14B chargés en même temps (`ollama ps`), Windows reste utilisable |

Résultats dans `amelioration\rapports\equipe-<date>.md`.

---

# 8. Organisation des fichiers

```
Assistant oOTA\
├── assistant.ps1          ← oOTA : + type « mission », + !equipe, appelle equipe\
├── conseil.ps1            ← inchangé (mode rapide)
├── equipe\                ← NOUVEAU
│   ├── oota_equipe.py     (moteur : plan, distribution, confrontation, synthèse)
│   ├── ressources.py      (RAM, VRAM, CPU, chargement/déchargement des modèles)
│   ├── memoire.py         (SQLite + recherche par le sens)
│   ├── interface.py       (serveur web 127.0.0.1:8765)
│   ├── interface.html
│   ├── roles.json         (rôles et modèles, modifiable)
│   ├── memoire\equipe.db
│   ├── missions_logs\     (une mission = un fichier .md lisible, comme conseil_logs)
│   ├── demarrer.ps1       (vérifie Ollama, lance l'interface, ouvre le navigateur)
│   ├── arreter.ps1        (arrête l'interface, décharge les modèles)
│   └── LISEZ-MOI.md       (installation, démarrage, mémoire, recommandations)
└── Équipe IA.lnk          ← raccourci : une seule commande pour tout démarrer
```

Commande unique de démarrage : le raccourci « Équipe IA » (ou `equipe\demarrer.ps1`). Le raccourci oOTA du Bureau continue de marcher seul.

---

# 9. Sécurité et règles du projet

Règles de la mission d'origine (toutes maintenues) :
- Ne supprimer aucun logiciel ni modèle existant. Ne pas toucher aux pilotes NVIDIA.
- Ne pas modifier les fichiers personnels.
- Vérifier l'espace disque avant chaque téléchargement.
- Demander l'autorisation avant toute modification importante.
- Interface jamais exposée sur le réseau. Aucune API externe.
- Ne jamais prétendre qu'une IA a vérifié ce qu'elle n'a pas vérifié.

Règles propres au projet oOTA (voir `CLAUDE.md` et journal) :
- Scripts `.ps1` en **UTF-8 avec BOM** ; fichiers Python en UTF-8.
- Python lancé avec `python -I` ; ajouter le dossier utilisateur à `sys.path` si besoin (problème n°17).
- Les agents de l'équipe **ne lancent aucune commande**. Toute action sur le PC passe par Goose et ses fiches.
- Après chaque étape réussie : entrée dans `JOURNAL_DU_PROJET.md` (§7), inventaire (§3), guide de reconstruction (§5), problèmes (§6), copie `reconstruction\`.
- Créer une fiche Goose `equipe-ia` (lancer une mission, consulter la mémoire) et l'ajouter à l'index de `.goosehints`.

---

# 10. Ordre de travail (pour plus tard)

Chaque étape se termine par un **point d'arrêt** : présenter le résultat, attendre l'accord avant la suivante.

1. Diagnostic complet du PC (section 1). ⏸
2. Vérification d'Ollama et des modèles déjà installés. ⏸
3. Vérification des noms et tailles exacts des modèles dans la bibliothèque Ollama + espace disque. ⏸
4. **Prototype de l'équipe avec les modèles déjà installés** (4B / 8B) : moteur, plan, confrontation, synthèse. Valider la mécanique sans rien télécharger. ⏸
5. Installation des 14B, **un par un**, avec test individuel après chacun. ⏸
6. Branchement des 14B dans `roles.json` et gestion des ressources (section 4). ⏸
7. Mémoire commune (section 5). ⏸
8. Intégration dans oOTA : type `mission`, `!equipe`, relais vers Goose. ⏸
9. Interface web (section 6). ⏸
10. Tests de collaboration (section 7). ⏸
11. Documentation, raccourci « Équipe IA », fiche Goose, journal. ✅

### Objectif final

Pouvoir dire à oOTA, comme à un assistant personnel : « Voici ma mission », et le laisser organiser seul le travail de toute son équipe : réfléchir avec les modèles, agir avec Goose, se souvenir avec la mémoire commune, et rendre un résultat unique, honnête sur ses doutes.
