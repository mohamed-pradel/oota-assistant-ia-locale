# Assistant oOTA — fiche récapitulative

Installé le 09/11/2026. Tout est gratuit et local, sans abonnement.

## Lancer l'assistant
- Double-clic sur **oOTA (super IA)** (ou le raccourci oOTA du Bureau) : c'est le point d'entrée unique,
- ou, pour parler directement à Goose, dans n'importe quel terminal PowerShell : `goose`

## Raccourcis de ce dossier (triés le 11/11/2026)
| Raccourci | Rôle |
|---|---|
| **oOTA (super IA)** | l'assistant : il choisit tout seul qui répond |
| **oOTA à la voix** | parler à oOTA au micro, réponse lue à voix haute, hors ligne : commencer la phrase par « oOTA » (16/11/2026). Dans un terminal : `oota-voix` (Entrée pour parler). **Depuis le 17/11, la conversation `oota` écoute aussi directement** : micro ouvert à chaque « Toi : », on parle ou on tape, sans dire « oOTA » ; `!micro` coupe / rouvre |
| **Entretien maintenant** | journal des échecs, index des documents, sauvegarde |
| **Banc d'essai** | mesurer oOTA, ses outils et Goose |
| **Journal des échecs** | ce qui a raté ces 7 derniers jours |
| **Rapports d'amélioration** | les rapports (banc, journal, tests) |
| **Fiches apprises** | les fiches de procédure (skills) |

Les anciens raccourcis (5 « Lancer Goose … », 3 « Conseil IA … », Configuration Goose, Journaux Goose, Modeles IA, Ollama, Android platform-tools, Sauvegardes automatiques) ont été archivés le 20/11/2026 dans `sauvegardes\rangement-20261120\Anciens raccourcis\` (décision de l'utilisateur). Les préfixes d'oOTA les remplacent :
`!goose` (Goose rapide), `!8b` (Goose plus intelligent), `!docs` (Word/PDF/Excel), `!web` (Internet), `!conseil` (débat d'IA), `!expert` (une seule IA experte).
Depuis le 21/11/2026, pas besoin de les retenir : dans oOTA, **`!`** ouvre le menu des commandes (↑↓ choisir, l'explication s'affiche pour le choix en cours, Tab compléter, Entrée valider) ; en écrivant une phrase, oOTA montre en gris où elle va l'envoyer (« → Internet ») et **Tab** permet de changer ; **F1** (ou `aide`) affiche toutes les commandes rangées par groupe. On peut en combiner autant qu'on veut, dans n'importe quel ordre (`!conseil !expert !web !docs …`) : oOTA choisit l'ordre (d'abord chercher, puis répondre du plus rapide au plus poussé, le conseil en dernier) ; dans le menu Tab, Espace coche plusieurs cases.

Commandes utiles dans une session Goose :
- `/mode auto` : autonomie totale, aucune confirmation (mode par défaut depuis le 10/11/2026)
- `/mode smart_approve` : redemander confirmation avant les actions sensibles
- `/exit` : quitter

## Ce qui est installé

| Élément | Version | Emplacement |
|---|---|---|
| Goose (CLI) | 1.58.0 | `C:\Users\<utilisateur>\.local\bin\goose.exe` |
| Ollama | 0.40.16 | `C:\Users\<utilisateur>\AppData\Local\Programs\Ollama` |
| Modèles IA | qwen3.5:4b (tri, petites questions), qwen3:8b-q3 (8B compressé, réponses courantes depuis le 23/11/2026), qwen3:8b (secours ; qwen3:4b-instruct-2507 retiré le 20/11/2026) | `C:\Users\<utilisateur>\.ollama\models` |
| adb / fastboot | 37.0.1 | `C:\Users\<utilisateur>\AppData\Local\Android\platform-tools` |

## Fichiers de configuration
- `config.yaml` : fournisseur (Ollama), modèle, mode, extensions → raccourci **Configuration Goose**
- `.goosehints` : règles permanentes (français, identité Goose, accès complet). Ancienne config sauvegardée dans `C:\Users\<utilisateur>\GooseBackups\config-20261110`

Variables d'environnement utilisateur (pour que le modèle tienne dans les 6 Go de la carte graphique) :
`OLLAMA_CONTEXT_LENGTH=16384`, `OLLAMA_FLASH_ATTENTION=1`, `OLLAMA_KV_CACHE_TYPE=q8_0`

## Performances mesurées (NVIDIA 6 Go, contexte 16k)

| Modèle | Placement | Vitesse | 1er chargement |
|---|---|---|---|
| qwen3.5:4b | 100 % carte graphique (3,4 Go) | ~22 tokens/s | ~17 s |
| qwen3:8b | 64 % carte graphique / 36 % processeur (6,7 Go) | ~6 tokens/s | ~70 s |

Dans Goose, il faut compter 20 à 30 s avant le début de la réponse (il lit d'abord ses instructions et ses outils), et davantage avec le 8b.

## Limites
- Un modèle 4B est petit : il convient pour les tâches simples et bien décrites, mais il se trompe parfois d'outil.
- Internet : extension locale « internet » (outils `recherche_internet` et `lire_page_web`, via DuckDuckGo, script `C:\Users\<utilisateur>\.agents\skills\recherche-web\mcp-web.ps1`). Goose ne pilote pas un navigateur. Si Goose dit « pas d'accès à Internet », écris-lui : « utilise recherche_internet ».
- Android : il faut activer le débogage USB sur le téléphone, puis accepter l'autorisation qui s'affiche.

## Apprentissage (fiches « skills »)
Après chaque tâche réussie, Claude écrit une fiche de procédure dans `C:\Users\<utilisateur>\.agents\skills\<nom>\SKILL.md` (raccourci **Fiches apprises (skills)**). Quand une demande correspond à une fiche, Goose la charge et suit ses étapes.
- Voir les fiches : `goose skills list`
- En forcer une dans une session : `/skills diagnostic-securite-windows`
- Pour chercher sur Internet : l'extension « internet » (voir Limites)

## Les modèles de Goose

| Raccourci | Modèle | Taille | Usage conseillé |
|---|---|---|---|
| **Lancer Goose** (par défaut) | qwen3.5:4b | 3,3 Go | Le meilleur équilibre : récent, lit aussi les images, démarre en ~20 s |
| ~~Lancer Goose - rapide~~ | qwen3:4b-instruct-2507 | 2,5 Go | modèle et raccourci supprimés le 20/11/2026 |
| **Lancer Goose - plus intelligent** | qwen3:8b | 5,2 Go | Missions plus complexes, plus lent (déborde un peu sur le processeur) |

En ligne de commande : `goose session --model qwen3:8b`
Pour changer le modèle par défaut : modifie la ligne `model:` dans `config.yaml`.

**Réflexion désactivée** (`GOOSE_THINKING_EFFORT: "off"`) : sans ce réglage, qwen3.5 peut réfléchir plusieurs minutes avant de répondre. Pour la réactiver juste pour une session difficile :
```powershell
$env:GOOSE_THINKING_EFFORT='medium'; goose session --model qwen3:8b
```

**Maintien en mémoire** : `OLLAMA_KEEP_ALIVE=15m` garde le modèle chargé 15 min après la dernière question (pas de rechargement de ~45 s), puis libère la carte graphique. Pour libérer tout de suite : `ollama stop qwen3.5:4b`.

**Liste de tâches** : l'extension Todo est activée, elle aide le modèle à suivre les étapes d'une mission longue.

## ★ oOTA : la super IA qui dirige les autres (à utiliser en priorité)
Raccourci **oOTA** sur le Bureau (ou **oOTA (super IA)** dans ce dossier, script `assistant.ps1`) : pose ta question, oOTA choisit qui répond.
**Tri (depuis le 11/11/2026)** : d'abord des mots-clés sûrs (décision immédiate, 0 s) ; la correction des fautes n'est faite que si le correcteur d'orthographe de Windows en trouve ; l'IA ne classe qu'en cas de doute (~3 s). Moyenne mesurée : 1 s par question.
**Par défaut, UNE seule IA répond** (la mieux placée). Le débat est l'exception.

| Ta demande | Qui répond | Durée |
|---|---|---|
| Question simple, calcul, traduction, discussion | qwen3.5 directement | 5 à 10 s |
| Code, script, bug | **Expert** phi4:14b (seul ; code testé, remis en forme et corrigé par oOTA) | 2 à 3 min |
| Maths, logique, problème pas à pas | **Expert** deepseek-r1:14b (seul) | 3 à 5 min |
| « Corrige-moi ça : <texte> » (ou « corrige ce que j'ai copié ») | **Correcteur rapide** : le 4B corrige, LanguageTool (Internet) contrôle, le code remet les mots justes ; texte copié | 2 à 10 s |
| « Extrais le texte de <image> », « qu'est-ce qui est écrit sur la dernière capture d'écran », « lis-moi … » ; résumé d'une photo ou d'un PDF scanné | Reconnaissance de texte de Windows (`outils\texte-image.ps1`), réponse écrite par le code ; texte copié | 1 à 5 s |
| Rédaction, résumé, lettre, SMS, reformuler un texte | **Expert** gemma4:12b (seul ; reste chargé pour la retouche qui suit) | 25 s à 1 min |
| Explication approfondie, comparaison, plan, avis, conseil | **Expert** qwen3:14b (seul) | 3 à 4 min |
| Météo d'une ville (`outils\meteo.ps1`, Open-Meteo) ; dates, jours fériés, « combien de jours avant… » (calendrier du PC) | Outil ou calcul, réponse écrite par le code | 3 à 5 s |
| Vrai choix personnel (« j'hésite entre… », « à ma place ? ») | Conseil Qwen + Gemma + juge | 1 à 2 min |
| Réglage Windows, jeux installés, installer un logiciel, veille, place du projet, retrouver un document | **Outil d'oOTA** (il lance lui-même le script sûr, `outils.json`) | 3 à 15 s |
| Autre action sur le PC (fichiers, commandes, téléphone…) | Goose (qwen3.5, ou qwen3:8b si complexe) | variable |
| Fichier Word / PDF / Excel | Goose + extension documents | variable |

Le tableau des experts est dans `experts.json` (modifiable sans toucher au script).
**L'équipe d'IA (5 agents) a été retirée le 16/11/2026** : au banc « grosses tâches », elle faisait moins bien qu'un seul expert sur le code et à peine mieux sur un conseil, en 4 à 8 fois plus de temps (`amelioration\rapports\banc-equipe-20261116_1436.md`). Un « deuxième avis » plus léger (un autre modèle relit, l'expert corrige) a été essayé ensuite : +1 point sur 30 pour 2,4 fois plus de temps (`banc-equipe-20261116_1617.md`), retiré aussi.
Forcer un choix en début de message : `!simple`, `!expert`, `!web`, `!conseil`, `!goose`, `!8b`, `!docs`, `!libre` (le modèle libre, passé par Heretic, répond sans refus de règles), `!modele <nom>`. Exemple : `!conseil quel téléphone acheter ?`
**Dans la fenêtre** (02/12/2026) :
- les réponses se replient entre deux mots, avec une marge ;
- pendant le travail, une seule ligne d'état se met à jour, et `!details` donne toutes les étapes ;
- la ligne au-dessus de « Toi » donne le modèle chargé, la voix et la durée de la dernière réponse ;
- **Ctrl+C** sur une ligne vide copie la dernière réponse, **Ctrl+L** efface l'écran, **Tab** complète un nom de fichier, **↑** retrouve aussi les demandes des jours d'avant ;
- **Ctrl+clic** sur un chemin l'ouvre ;
- une réponse plus longue que l'écran s'arrête : Entrée pour la suite, Échap pour tout le reste ;
- `!theme sombre | doux | contraste` change les couleurs.

**Me donner un fichier** (02/12/2026) : glisse-le sur la fenêtre, ou `!fichier` (fenêtre « Ouvrir »), ou **Alt+V** pour coller un fichier ou une image copiés (capture d'écran Win+Maj+S). Je dis ce que j'ai reçu et je propose quoi en faire (résumer, lire le texte, voix, fautes) ; tes questions suivantes portent sur lui.
**« Tu sais faire ça ? »** : je réponds oui ou non d'après ma liste (`capacites.json`) ; `!capacites` ou « qu'est-ce que tu sais faire ? » la montre en entier.
`!habitudes` (ou « qu'est-ce que je te demande le plus souvent ? ») : ce que tu redemandes souvent ; ces demandes vont plus vite (oOTA reprend ce qui a marché la dernière fois), et « la météo » sans ville prend ta ville habituelle.
Tape `nouveau` pour repartir de zéro, `quitter` pour fermer. L'assistant garde le fil de la conversation, et Goose reprend la même session d'une action à l'autre.

## Conseil d'IA : plusieurs agents qui travaillent ensemble
Dans oOTA : `!conseil …` (ou automatiquement pour un vrai choix personnel). Anciens raccourcis archivés dans `sauvegardes\rangement-20261120\Anciens raccourcis\`.

Comment ça marche (`conseil.ps1`) :
1. **Tour 1, en parallèle** : l'agent Qwen (qwen3.5:4b, sur la carte graphique) et l'agent Gemma (gemma4:e2b, de Google, sur le processeur) répondent chacun de leur côté, en même temps.
2. **Tour 2, le débat** : chacun lit la réponse de l'autre, relève ses erreurs et corrige sa propre réponse.
3. **Synthèse** : un juge (qwen3.5:4b, ou qwen3:8b en mode expert) fusionne le meilleur des deux en une seule réponse.

- Durée : 1 à 3 minutes par question, contre 20 à 30 s avec Goose seul. C'est fait pour les questions importantes, pas pour les petites.
- Chaque débat est enregistré dans `conseil_logs\` (réponses de chaque agent, tour par tour).
- Options en ligne de commande : `conseil.ps1 -Question "..." [-Web] [-Expert] [-Rapide] [-Details]` (`-Rapide` saute le débat, `-Details` affiche tout en direct).
- Goose peut aussi consulter le conseil tout seul (fiche `conseil-ia`), par exemple : « demande au conseil … ».
- Le PC ne se met pas en veille pendant que les agents travaillent.
- Deux modèles chargés en même temps : `OLLAMA_MAX_LOADED_MODELS=2` (un sur la carte graphique, un sur le processeur et la RAM).

## Optimisations de vitesse (10/11/2026)
- Les raccourcis passent par `lancer.ps1`, qui **précharge le modèle** pendant que tu tapes ta première question.
- Les instructions envoyées au modèle passent de 7 840 à environ 5 800 tokens : Computer Controller, Skills et Extension Manager sont désactivés. Ça fait environ 6 s de moins avant chaque première réponse.
- Les fichiers Word, PDF et Excel passent par le raccourci **Lancer Goose - documents**.
- Tant que le modèle reste chargé (15 min), Ollama réutilise les instructions déjà lues : les sessions suivantes démarrent beaucoup plus vite.
- Ollama traite **une seule demande à la fois** : n'ouvre pas deux sessions Goose en même temps, sinon l'une attend l'autre.

## Fiches incluses
- `recherche-web` : recherche DuckDuckGo et lecture de pages, avec un script PowerShell sans installation (`recherche.ps1`)
- `diagnostic-securite-windows` : recherche de cryptominer et de processus suspects, Defender (lecture seule)
- `installer-logiciel-verifie` : installation depuis la source officielle, avec vérification de l'empreinte SHA256
- `android-adb-diagnostic` : infos du téléphone, batterie, stockage, sauvegarde (aucun flash ni effacement sans accord)
- `trier-dossier-doublons` : rangement par type et doublons, avec sauvegarde avant tout déplacement
- `chercher-documents` : retrouver un document par le sens (outil `chercher_documents`)

## Système d'amélioration (dossier `amelioration\`, 10/11/2026)
Le but : savoir ce qui rate, prouver qu'une correction marche, ne jamais perdre la config.

| Outil | Raccourci | Ce qu'il fait |
|---|---|---|
| Journal des échecs (`journal-echecs.ps1`) | **Journal des échecs** | Lit les sessions Goose et les réponses d'oOTA des 7 derniers jours, repère les refus, les outils inventés, les commandes en erreur et les corrections de l'utilisateur. Rapport : `rapports\journal-<date>.md` |
| Banc d'essai (`banc-essai.ps1` + `banc-essai.json`) | **Banc d'essai** | 102 questions d'aiguillage (avec le temps du tri), 26 demandes aux outils d'oOTA (modifications simulées) et 14 tâches Goose en lecture seule (~12 min). Options `-Aiguillage`, `-Outils`, `-Goose`, `-Modele qwen3:8b` |
| Base de connaissances (`connaissances.py`) | (outil de Goose) | Index « par le sens » des txt, md, csv, docx et pdf du Bureau, de Documents et de Téléchargements (modèle `nomic-embed-text`). Goose s'en sert avec l'outil `chercher_documents`. Index : `%LOCALAPPDATA%\GooseConnaissances` |
| Sauvegarde (`sauvegarde.ps1`) | `amelioration\sauvegarde.ps1` | Fichier .zip de la config, des fiches et des scripts, créé seulement si quelque chose a changé. Garde les 30 dernières. Rafraîchit aussi `reconstruction\`. Restaurer : `sauvegarde.ps1 -Restaurer <fichier.zip>` |
| Entretien (`entretien.ps1`) | **Entretien maintenant** | Journal, puis index, puis échecs → tests, usage des fiches, puis sauvegarde. Compte rendu : `rapports\entretien.log` |
| Tests de non-régression (`tests\lancer-tests.ps1`) | — | ~760 tests SANS IA (~8 min, mesuré le 20/11/2026) : tri par règles (82 questions), suites de tâche, fonctions d'oOTA, code autour du modèle avec une IA simulée, outils et serveur MCP, garde-fous de Goose, fiches, journal des échecs, équipe, voix, syntaxe. `-Complet` ajoute les bancs avec IA (seulement après un changement de consigne ou de modèle) et l'anonymisation. Lancés par l'entretien et avant chaque envoi sur GitHub (16/11/2026) |
| Usage des fiches (`usage-fiches.py`) | (dans l'entretien) | Pour chaque fiche : sessions qui l'ont lue, ratées, appelée par erreur comme un outil ; fiches jamais servies. Rapport : `rapports\usage-fiches-<date>.md` (16/11/2026) |
| Échecs → banc (`echecs-vers-banc.py`) | (dans l'entretien) | Chaque vraie demande ratée, en lecture seule, devient un test de `banc-auto.json` ; `banc-essai.ps1 -Goose -Auto` les rejoue. Le banc sort avec le code 2 en cas de régression (16/11/2026) |
| Commandes de Goose (`outils\restaurer-fichier.ps1`) | — | Ce que Goose a lancé (`%LOCALAPPDATA%\oOTA\commandes-goose.jsonl`) ; un fichier changé par une commande de Goose est copié avant (14 jours) : `restaurer-fichier.ps1 -Copies` pour la liste, `-Fichier "C:\…"` pour le remettre (16/11/2026) |

Les conversations analysées sont gardées dans `amelioration\donnees\` (une par session). Les deux journaux qu'oOTA écrit elle-même en marche (`parcours.jsonl` : le chemin de chaque demande ; `oota-reponses.jsonl` : chaque réponse) sont dans `donnees\` à la racine depuis le 05/12/2026. Elles serviront de données d'entraînement si un jour on fait un vrai entraînement.

**Routine conseillée :** une fois par semaine, ouvre le rapport, puis demande à Claude « fais la revue du journal Goose et du banc d'essai ». Il corrigera les fiches et les consignes, puis relancera le banc pour vérifier.

**Tâches automatiques :** l'utilisateur doit les créer lui-même dans le Planificateur de tâches, car Claude Code n'a pas le droit de le faire. Il faut un entretien chaque jour à 21 h et le banc d'essai chaque dimanche. En attendant, utilise le raccourci **Entretien maintenant**.

## Mettre à jour
- **oOTA elle-même** (sur un PC où elle a été installée depuis GitHub) : dis-lui **« mets-toi à jour »** (ou `!maj`).
  Elle cherche sa dernière version sur GitHub, sauvegarde l'ancienne, installe la nouvelle, lance les tests et revient
  toute seule en arrière si quelque chose casse, puis redémarre. **« es-tu à jour ? »** vérifie seulement.
  (Sur le PC où oOTA est développée, elle refuse : c'est de là que partent les mises à jour.)
- Goose : `goose update`. Ollama se met à jour tout seul (icône dans la barre des tâches).

## Désinstaller
- Ollama : Paramètres > Applications > Ollama
- Goose : supprimer `C:\Users\<utilisateur>\.local\bin\goose.exe` et `C:\Users\<utilisateur>\AppData\Roaming\Block\goose`
- adb : supprimer `C:\Users\<utilisateur>\AppData\Local\Android\platform-tools`
