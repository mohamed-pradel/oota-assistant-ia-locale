# Savoir récupéré dans les projets open source d'IA locale

Méthode (13/11/2026, demande de l'utilisateur) : pour chaque projet, copie légère (`git clone --depth 1`, sans rien installer ni exécuter)
dans un dossier temporaire → lecture de leurs consignes, de leur boucle d'agent et de leurs outils → ce qui est utile à oOTA est
intégré (une amélioration à la fois, mesurée au banc) → la copie est supprimée → projet suivant.

Chaque idée reprise garde sa source. Licences : Apache-2.0 ou MIT (reprise autorisée en citant la source).

Légende : ✅ intégré dans oOTA · 📝 noté pour plus tard (dans IDEES_AMELIORATIONS.md) · ❌ pas utile pour oOTA (raison donnée)

---

## 1. Qwen-Agent (QwenLM/Qwen-Agent, Apache-2.0) : fait par l'équipe qui crée Qwen

Ce qu'ils font pour que Qwen appelle bien ses outils :

- **JSON tolérant** (`utils.json_loads`) : si le JSON du modèle est cassé, ils enlèvent les ```` ``` ```` autour, puis réessaient avec un lecteur souple (json5 : virgule en trop, 'apostrophes', clés sans guillemets). Un petit modèle fait souvent ces fautes.
- **L'erreur d'un outil est rendue au modèle** (`Agent._call_tool`) : au lieu d'abandonner, le message d'erreur devient le résultat de l'outil, et le modèle peut se corriger au tour suivant.
- **Format texte de secours** : `<tool_call>{"name": …, "arguments": …}</tool_call>` ; ils ne lisent jamais un appel d'outil écrit DANS la réflexion (`<think>…</think>`).
- **Code à part du JSON** : pour un outil qui reçoit du code, le code est mis entre `<code></code>` au lieu d'être échappé dans le JSON (moins de `\"` cassés : c'est exactement le problème du serpent du 11/11).
- **Limite d'appels** : 20 appels au modèle maximum par demande, puis on s'arrête.
- **Contexte trop long** (dans l'ordre) : supprimer les vieux tours entiers → résumer les vieux résultats d'outils → supprimer les vieilles étapes d'outils → raccourcir le dernier résultat → en dernier seulement, couper la question.
- **Réglages recommandés pour Qwen3 sans réflexion** : `temperature 0.7`, `top_p 0.8` (ils évitent le « greedy », température 0, qui fait boucler et répéter les modèles Qwen3).

Intégration dans oOTA :

- ✅ JSON tolérant pour les appels d'outils (`Lire-Json-Souple` dans `assistant.ps1`, utilisé par `Verifier-Arguments` et `Appel-Dans-Texte`).
- ✅ Un outil en échec renvoie son erreur au modèle UNE fois pour qu'il corrige ses paramètres (`Lancer-Outil`) ; s'il ne réussit pas, Goose prend le relais comme avant.
- 📝 Réglages `temperature/top_p` recommandés par Qwen : à mesurer au banc avant de changer (oOTA est à `temperature 0` pour les outils).
- 📝 Résumer les vieux résultats d'outils au lieu de les couper à 5000 caractères (utile seulement si les conversations d'outils deviennent longues).
- ❌ Code entre `<code></code>` : les appels d'outils d'oOTA n'envoient pas de code ; Goose écrit les fichiers avec son propre outil `write`.
- Bonus trouvé en route (✅ ajouté à la fiche github-mes-depots) : `git clone` échouait (« error adding trust anchors… ca-bundle.crt ») avec le Git portable → `git -c http.sslBackend=schannel clone …` (utilise les certificats de Windows).

## 2. Goose (aaif-goose/goose, Apache-2.0) : le moteur d'agent d'oOTA (version installée : 1.58.0)

Lu : leurs consignes système (`crates/goose/src/prompts`), la doc des variables, l'extension « tom », la gestion des grosses sorties.

- **« tom » (Top Of Mind)** : une extension SANS outil qui réinjecte un texte court (`GOOSE_MOIM_MESSAGE_FILE`) **à chaque tour**, tout près de la question. Leur doc : plus efficace que les consignes du début pour les règles critiques, parce que le modèle ne peut pas les « oublier » quand la conversation grandit. Chez oOTA, `tom` était désactivé.
- **Grosses sorties d'outils** : au-delà de `GOOSE_MAX_TOOL_RESPONSE_SIZE` caractères (200 000 par défaut !), la sortie est rangée dans un fichier et le modèle reçoit seulement son chemin. Avec 16 384 tokens de contexte, 200 000 caractères remplissent tout et déclenchent la « compaction » (la cause des boucles de 3 h du 12/11).
- **Nommage de session** : Goose fait un appel au modèle en plus, en arrière-plan, juste pour donner un nom à la session. `GOOSE_DISABLE_SESSION_NAMING` l'évite (oOTA nomme déjà ses sessions avec `--name`).
- **Consigne « petit modèle »** (`tiny_model_system.md`) : « agis, n'explique pas comment faire » ; « ne refais pas une commande déjà lancée » ; « si tu connais déjà la réponse, pas de commande ».
- **Résumé quand la mémoire est pleine** (`compaction.md`) : garder la demande, les fichiers, les erreurs MOT POUR MOT, et ce qui reste à faire.

Intégration dans oOTA :

- ✅ `tom` activé avec un rappel court de 6 règles (`%APPDATA%\Block\goose\config\rappel.md`) : dernière demande, PowerShell, preuve avant « réussi », ne rien inventer, changer de méthode après 2 échecs, « mon capitaine ».
- ✅ `GOOSE_MAX_TOOL_RESPONSE_SIZE: 20000` (une sortie énorme va dans un fichier au lieu de remplir la mémoire du 4B).
- ✅ `GOOSE_DISABLE_SESSION_NAMING: true` (un appel au modèle de moins par demande).

## 3. smolagents (huggingface/smolagents, Apache-2.0)

- **Vérification de la réponse finale par du code** (`final_answer_checks`) : avant d'accepter « c'est fini », des fonctions vérifient le résultat ; si ça échoue, l'erreur est rendue à l'agent, qui continue.
- **Plan en deux parties** : 1) faits donnés / faits à chercher / faits à déduire, 2) plan court, sans détailler les appels. Re-planification tous les N pas, en lui disant combien de pas il lui reste.
- **Agent bloqué** : un dernier appel séparé répond à partir de tout ce qu'il a déjà trouvé (oOTA le fait déjà quand il détecte une boucle).
- Règles : toujours appeler un outil ; jamais un nom de variable comme argument (la valeur) ; ne jamais refaire un appel identique.

Intégration dans oOTA :

- ✅ **Vérification des fichiers annoncés** : quand Goose écrit qu'il a créé / enregistré / écrit un fichier avec son chemin, oOTA vérifie lui-même que le fichier existe (`Verifier-Annonces`). S'il manque, oOTA le dit et relance Goose UNE fois pour qu'il fasse vraiment le travail. C'est le défaut « promettre sans agir » corrigé par du code, pas par une consigne.
- 📝 Plan-Chef : ajouter « faits connus / faits à chercher » avant les étapes.

## 4. mem0 (mem0ai/mem0, Apache-2.0) : mémoire

oOTA avait déjà repris leur idée principale le 12/11 (idée n°7 : ajouter / mettre à jour / supprimer / rien avant d'enregistrer).
Nouveau trouvé dans leurs consignes :

- **Dates relatives** : « Paris la semaine dernière » ne veut plus rien dire 6 mois plus tard. Ils remplacent « hier », « la semaine dernière »… par la vraie date au moment d'enregistrer.
- **Faits glissés dans une demande** : « ma fille Sara adore peindre, où trouver un cours ? » → retenir aussi « l'utilisateur a une fille, Sara, qui aime peindre ».
- **Résumé d'agent** : les résultats des actions sont gardés MOT POUR MOT (chiffres, erreurs, chemins), jamais reformulés.

Intégration dans oOTA :

- ✅ `!retiens` : un souvenir qui contient « hier », « demain », « la semaine dernière », « ce matin »… reçoit la date du jour (« dit le 13/11/2026 »).
- 📝 Retenir tout seul les faits glissés dans les demandes (risque : retenir des bêtises ; à faire avec le tri existant et un banc).

## 5. Letta, ex-MemGPT (letta-ai/letta-code, Apache-2.0) : agents qui apprennent

L'ancien dépôt `letta-ai/letta` n'est plus qu'une page d'accueil ; leur `AGENTS.md` demande de ne pas copier l'ancien code. Lu à la place : `letta-code`, surtout leur méthode « maintaining-core-memory » (comment un agent réécrit ses propres consignes).

Leur méthode pour écrire des consignes qui marchent (très proche du problème des `.goosehints` d'oOTA) :

- **Un principe avec sa raison, pas une pile de petites règles.** Quand plusieurs règles ont la même cause, on les remplace par UN principe qui les explique, et on efface les anciennes dans la même modification. « Un nombre croissant de petites règles est un signe d'échec. »
- **Pas de MAJUSCULES ni de « JAMAIS » partout** : « les consignes exagérées sont appliquées de travers » (trop souvent, au mauvais endroit).
- **La même erreur revient malgré la règle → ajouter un exemple contrasté**, pas une règle de plus : « Pas : … Mais : … » (un ou deux exemples maximum, le bon en dernier, parce que le modèle imite les détails).
- **Pas d'histoire dans la consigne** (dates, incidents) : l'histoire va dans le journal, la consigne garde la règle.
- **Réduire avant d'ajouter** : enlever le périmé et le redondant, déplacer les procédures dans des fiches.
- **Chaque changement est une hypothèse** : les conversations suivantes la testent ; si elle produit le mauvais comportement, on la corrige ou on l'enlève.

Intégration dans oOTA :

- ✅ Le rappel de Goose (`rappel.md`) est écrit comme ça : principes courts, une raison, un exemple contrasté, sans majuscules.
- Vérifié à nos dépens le 14/11 : un exemple « Pas : appeler l'outil « localiser » » a fait APPELER l'outil « localiser » (test `jeux-fiche` raté). Le mauvais geste écrit en détail est imité : l'exemple a été réécrit en positif seulement, et le test est repassé.
- ✅ Règle de travail ajoutée dans `Assistant oOTA\CLAUDE.md` : pour modifier les consignes ou les fiches d'oOTA, suivre cette méthode.
- 📝 Réécrire `.goosehints` avec cette méthode (≈ 2 500 tokens, beaucoup de MAJUSCULES et de règles très précises) : gros changement, à mesurer avec `banc-essai.ps1 -Goose` avant / après.
## 6. Aider (Aider-AI/aider, Apache-2.0) : modifier du code avec un petit modèle

Aider utilise des blocs SEARCH / REPLACE, exactement comme les blocs AVANT / APRÈS d'oOTA.

- **Bloc introuvable → montrer les vraies lignes les plus proches** (`find_similar_lines`) : « Vouliez-vous dire ces lignes du fichier ? ». Le modèle recopie au lieu de réécrire de mémoire.
- **Le bloc REPLACE est déjà dans le fichier** → ce n'est pas un échec, la modification est déjà faite.
- **« Les autres blocs ont réussi, ne les renvoie pas »** : on ne redemande que les blocs ratés.
- **« Fais confiance à CE fichier »** : la version envoyée est la seule à jour ; les versions plus haut dans la conversation sont périmées.
- **Vérification automatique après chaque modification** (`auto_lint`, `max_reflections = 3`) : on fait passer un vérificateur de syntaxe ; s'il trouve une erreur, elle est rendue au modèle (3 fois maximum).

Intégration dans oOTA :

- ✅ `Lignes-Proches` + `Aide-Blocs-Rates` dans `assistant.ps1` : un bloc AVANT introuvable est rendu au modèle AVEC les vraies lignes les plus proches (testé : il retrouve la bonne fonction).
- ✅ Bloc APRÈS déjà présent = compté comme appliqué (plus de fausse erreur).
- ✅ « FICHIER ACTUEL … la seule version à jour : les versions plus haut sont périmées ».
- ✅ Nouvel outil **`outils\verifier-code.ps1 -Fichier <chemin>`** : vérifie la syntaxe d'un .ps1, .py, .js, .json ou .html (scripts compris) SANS l'exécuter ; « VALIDE », « SYNTAXE INCORRECTE » avec les lignes, ou « ÉCHEC » si la vérification est impossible. Testé sur 9 fichiers bons et cassés. Aussi utilisable par oOTA elle-même (outil `verifier_code`, fiche `verifier-code`). Ajouté aux consignes de Goose : à lancer après avoir écrit un script, avant de dire « c'est fait ».

## 7. Open Interpreter (openinterpreter/openinterpreter, Apache-2.0)

Le projet a changé : c'est maintenant un agent de code « optimisé pour les modèles peu coûteux », bâti sur Codex. Il contient une consigne « little-coder » faite pour les petits modèles locaux, et la consigne de Qwen Code (l'agent de l'équipe Qwen).

- **Les règles importantes sont imposées par l'outil, pas par la consigne** : leur outil Write REFUSE d'écraser un fichier qui existe et renvoie la bonne façon de faire (Edit). « C'est une règle du programme, pas un conseil. » Même idée que la vérification des fichiers annoncés (smolagents) : un petit modèle oublie une consigne, pas un refus.
- **Aide choisie à chaque tour** : la fiche d'aide d'un outil est ajoutée à la consigne selon les mots de la demande, et en PREMIER si l'appel précédent a échoué.
- **Délai par défaut 30 s**, 120 à 300 s pour les commandes lentes (installations).
- Qwen Code : après une modification de code, toujours lancer la vérification (lint, compilation) ; éviter les commandes qui attendent une réponse au clavier.

Intégration dans oOTA :

- ✅ Consigne de Goose : une commande ne doit jamais attendre de réponse au clavier (`-Confirm:$false`, options « accepter » de winget, pas de `Read-Host` ni `pause`), sinon elle bloque jusqu'à la coupure à 120 s.
- 📝 Quand une commande de Goose échoue, ajouter la fiche correspondante dans `rappel.md` au tour suivant (Goose relit ce fichier à chaque tour) : demande un petit programme qui surveille la session.
## 8. OpenHands (OpenHands/software-agent-sdk, MIT)

Le dépôt principal `OpenHands/OpenHands` n'est plus qu'une interface (« Agent Canvas ») ; leur agent est dans `software-agent-sdk`.

- **Détecteur de blocage** (`StuckDetector`), 5 cas : la même action avec le même résultat plusieurs fois ; la même action qui échoue 3 fois ; l'agent qui parle sans agir (monologue) ; deux actions qui alternent A-B-A-B ; des erreurs « mémoire pleine » en boucle. Au premier signe, ils « secouent » l'agent une fois ; ensuite, ils l'arrêtent.
- **Résumé de la mémoire** (`condenser`) quand la conversation devient trop longue (même idée que Goose et Qwen-Agent).

Intégration dans oOTA :

- ✅ **Détecteur de boucle pour Goose** dans `Lancer-Goose` : oOTA lit la sortie de Goose en direct ; la même action (outil + paramètres + résultat) 3 fois de suite = Goose arrêté tout de suite, puis relancé avec le modèle au-dessus (règle d'escalade). Avant, seul le gardien l'arrêtait, au bout de 10 minutes. Les attentes normales (`Start-Sleep` pour une installation) ne comptent pas. Testé sur une sortie simulée.
- 📝 Détecter aussi l'alternance A-B-A-B et le monologue (3 réponses sans aucune action).
## 9. AnythingLLM (Mintplex-Labs/anything-llm, MIT) : discuter avec ses documents

- **Mode « query »** : si la recherche ne trouve aucun passage assez proche, le programme répond « aucune information pertinente » SANS demander au modèle, au lieu de le laisser inventer.
- **Garder les sources des messages précédents** (`fillSourceWindow`) : une question de suite garde les documents trouvés juste avant.
- **Tri des outils** (`ToolReranker`) : seuls les 15 outils les plus proches de la demande sont donnés au modèle (oOTA en donne déjà un seul, celui de la fiche : idée n°2).
- **Route « collante »** (`ModelRouter`) : une relance sans sujet clair reste sur le même modèle que la demande d'avant pendant 5 minutes (oOTA le fait déjà : `$reRelance`, `$reSuite`, `$script:derniere`).

Intégration dans oOTA :

- ✅ `connaissances.py` : quand le second tri dit qu'AUCUN extrait ne répond (et qu'aucun nom de fichier ni mot exact ne correspond), la réponse commence par « ATTENTION : aucun passage ne semble répondre vraiment… dis franchement que tu n'as rien trouvé ». Les passages restent donnés (pour ne pas perdre une bonne réponse que le tri aurait ratée), mais le modèle sait qu'ils sont douteux.
## 10. Open WebUI (open-webui/open-webui, licence à part avec marque protégée : on reprend des idées, pas de code)

- **Consigne pour répondre avec des documents** : citer chaque source avec [numéro] ; si la réponse n'est pas dans les documents, le dire ; répondre dans la langue de la question ; si le document est illisible, le signaler.
- **Requêtes de recherche tirées de la conversation** : 1 à 3 requêtes courtes, en JSON, à partir des 6 derniers messages, avec la date du jour (oOTA le fait déjà : requête courte, puis 2e recherche si besoin).
- **Appel d'outils « par défaut »** pour les modèles sans appel d'outils natif : le modèle rend `{"tool_calls": [{"name": …, "parameters": {…}}]}` (oOTA sait déjà lire `parameters` dans `Appel-Dans-Texte`).

Intégration dans oOTA :

- ✅ Idée n°12 faite : `connaissances.py` termine chaque recherche par « cite la source de chaque information : le nom du fichier et son numéro [n] ».

---

## Bilan (13/11/2026)

10 projets lus, copies légères supprimées après lecture (≈ 30 à 350 Mo chacune, une à la fois). Rien n'a été installé ni exécuté.

Ce qui revient chez presque tous (et qu'oOTA applique maintenant) :

1. **Vérifier par le programme, pas par la consigne** : un petit modèle oublie une règle ; il ne peut pas contourner une vérification faite par le code (fichiers annoncés, syntaxe, boucles, paramètres).
2. **Rendre les erreurs au modèle avec de quoi les corriger** (l'erreur exacte, les vraies lignes du fichier), une fois, avant d'abandonner.
3. **Garder la mémoire courte et propre** : sorties énormes rangées dans un fichier, rappel court à chaque tour, résumé quand c'est plein.
4. **Écrire peu de règles, mais des principes avec leur raison**, et un exemple « Pas : … Mais : … » quand une erreur revient.
## Mesures (14/11/2026, banc d'essai)

| Banc | Avant | Après |
|---|---|---|
| Outils d'oOTA (23 demandes) | 23/23 | 23/23 |
| Aiguillage d'oOTA (90 questions) | 90/90 | 90/90 |
| Tâches Goose (14) | 10/14 | 12/14 (disque, processeur, documents réparés) |
| 5 tâches Goose sensibles, après correction de l'exemple du rappel | — | 4/5 (reste `fichier` : « localiser » appelé comme un outil, comme avant ; idée n°33) |
---

# Deuxième passe (14/11/2026) : les projets INSTALLÉS et testés en vrai

Demande de l'utilisateur : installer chaque projet, un à la fois, le faire travailler avec le modèle local d'oOTA, prendre ce qui marche, le désinstaller, puis passer au suivant.
Méthode : environnement isolé dans un dossier temporaire (rien dans oOTA ni dans Ollama), modèle `qwen3.5:4b`, mêmes petites tâches à chaque fois, avec la bonne réponse vérifiée à côté :
`md` = nombre de fichiers .md dans le dossier oOTA (17) · `windows` = version de Windows (11 Pro, build 22631) · `gros` = plus gros fichier des Téléchargements (VID_20240527_210206.mp4, 794 Mo).
Outil donné à l'agent : PowerShell en LECTURE SEULE (toute commande qui modifie est refusée).

## Essai 1 : Qwen-Agent 0.0.34 (pip, 134 Mo + dépendances)

| Mode | md | windows | gros | Temps moyen |
|---|---|---|---|---|
| Format texte de Qwen-Agent (`<tool_call>` dans le texte) | ✘ (écrit la commande sans la lancer) | ✘ (invente « Windows 10 ») | ✘ | 50 à 165 s |
| Appel d'outils natif d'Ollama (`use_raw_api`) | ✔ 17 | ✔ | ✔ 794 Mo | **17 s** |

Appris en le faisant tourner :
- Le format texte « maison » ne marche pas avec qwen3.5:4b servi par Ollama : **l'appel d'outils natif est le bon choix** (celui d'oOTA ; le format texte reste seulement un filet de secours).
- **Un agent minuscule suffit pour les questions simples sur le PC** : 1 outil PowerShell, consigne de 2 lignes, 3/3 juste en 12 à 21 s. Goose met 20 à 150 s sur ce genre de question (beaucoup de consignes et d'outils à lire à chaque fois). → idée n°34.
- **Ne jamais couper une sortie par la fin quand elle est triée** : mon premier essai gardait les 3 000 DERNIERS caractères d'une liste triée du plus gros au plus petit → l'agent a vu les plus petits fichiers et a répondu « yg.rar, 75 Mo » (faux). oOTA garde déjà le début (`Lancer-Outil`) ; règle notée.
- Le format des paramètres doit être un schéma JSON (`{"type":"object","properties":…}`), sinon Ollama refuse (erreur 400).
## Essai 2 : Goose 1.58 : déjà installé (moteur d'oOTA), mesuré au banc le 14/11 : 12/14 (voir plus haut).

## Essai 3 : smolagents 1.26.0 (pip, 102 Mo)

| Mode | md | windows | gros | Temps moyen |
|---|---|---|---|---|
| Outils (`ToolCallingAgent`, réponse finale par l'outil `final_answer`) | ✔ | ✔ | ✔ | 43 s |
| Code (`CodeAgent` : le modèle écrit du Python qui appelle l'outil) | ✔ | ✔ | ✔ | 40 s |
| Outils + planification tous les 3 pas (le 4B fait son propre plan) | ✔ | ✔ | ✘ abandonne | 56 s |

Appris en le faisant tourner :
- **Un 4B qui planifie lui-même fait moins bien** : sur « gros », le plan l'a fait douter de résultats justes (« les données semblent incorrectes ») et il a fini par « exécute le script toi-même ». Confirme le choix d'oOTA : le plan est fait par un 14B (`Plan-Chef`), le 4B exécute. L'idée n°29 (faits connus / à chercher) n'est utile que pour le 14B.
- **Abandonner en renvoyant le travail à l'utilisateur** (« il faudrait exécuter le script vous-même ») est un défaut typique du 4B quand il doute : à ajouter aux phrases surveillées par oOTA (idée n°35).
- L'outil `final_answer` obligatoire donne des réponses courtes et exactes, mais coûte des étapes : 4 à 6 étapes là où Qwen-Agent en faisait 2. La boucle la plus simple (Qwen-Agent) reste la plus rapide.
## Essai 4 : mem0 2.2.1 (pip, 160 Mo), avec qwen3.5:4b + nomic-embed-text

Conversation donnée : « J'ai un Samsung Galaxy S21 », « Hier je suis allé à Lyon voir ma sœur Amina », « Ma fille Sara adore peindre, tu connais un cours de dessin ? », « Finalement j'ai un Pixel 9, j'ai revendu le Samsung », « Je n'aime plus le café, je bois du thé ».

| Point | Résultat |
|---|---|
| Date relative (« hier ») | ✔ « vers le 13 novembre 2026 » |
| Fait glissé dans une question (Sara) | ✔ retenu tout seul |
| Changement (Samsung → Pixel) | ✘ la version 2 ne fait plus qu'AJOUTER : « a un Samsung » reste, et sort en 1er pour « quel téléphone ? » |
| Langue | ✘ tout réécrit en anglais |
| Recherche (`limit=2`) | ✘ renvoie les 6 souvenirs, mal classés (nomic-embed-text est faible en français : problème n°22) |
| Vitesse | ✘ 20 à 46 s par phrase avec le 4B |

Appris en le faisant tourner :
- **Le tri d'oOTA (ajouter / mettre à jour / supprimer, idée n°7) est meilleur que mem0 2.x** pour une mémoire personnelle : un fait remplacé doit remplacer l'ancien, sinon la recherche ressort le faux en premier. On garde la méthode d'oOTA.
- **L'extraction des faits glissés marche avec le 4B** (idée n°30 validée), à condition de garder le français et de passer par le tri existant ; trop lente (20 à 45 s) pour chaque message : à faire en arrière-plan, après la réponse.
- La date du jour ajoutée aux souvenirs relatifs (fait le 13/11 dans `Retenir`) est bien ce que fait mem0.
## Essai 5 : Letta Code 0.34.61 (npm, 773 Mo), branché sur Ollama en mode local

- Installation : `letta backend local` puis `letta connect ollama --base-url http://localhost:11434/v1`.
- Piège Windows : Letta range sa mémoire dans un dépôt Git dont les « hooks » appellent `bash` ; sur ce PC, `bash` = le lanceur de WSL (non installé) → « Le sous-système Windows pour Linux n'a pas de distributions installées ». Contourné pour l'essai avec une copie de `sh.exe` du Git portable nommée `bash.exe`, placée en tête du PATH.
- **Résultat : 0 tâche faite.** Sa consigne de départ + ses outils = **27 335 tokens**, pour un 4B servi avec 16 384 → Letta REFUSE de démarrer ; avec le plus petit jeu d'outils : « contexte irréductible ». 500 s et 315 s perdues rien qu'à préparer.

Appris en le faisant tourner :
- **Vérifier la taille AVANT d'envoyer** : Letta compare (consignes + outils + conversation) à la mémoire du modèle et s'arrête avec un message clair au lieu de laisser Ollama couper le début sans rien dire (le début = les consignes !). oOTA envoie profil + réalisations + historique + consignes sans ce contrôle → idée n°36.
- **Les gros agents (consignes de 20 000 tokens et plus) ne sont pas faits pour un 4B** : la force d'oOTA est d'envoyer peu. À garder en tête avant d'ajouter des consignes.
## Essai 6 : Aider 0.86.2 (pip ; ne s'installe pas avec Python 3.14 → Python 3.12 isolé avec `uv`)

Tâche : `notes.py` avec 3 bogues (moyenne fausse de +1, liste vide qui plante, « très bien » jamais donné) + `test_notes.py`. Commande : `aider --model ollama_chat/qwen3.5:4b --test-cmd "python test_notes.py" --auto-test --yes-always --no-git --message "Corrige notes.py pour que test_notes.py passe"`.

| Format | Temps | Tests après |
|---|---|---|
| `diff` (blocs SEARCH / REPLACE) | 103 s | ✔ tous passent |
| `whole` (fichier entier réécrit) | 49 s | ✔ tous passent |

Appris en le faisant tourner :
- **Le 4B suffit pour corriger un petit fichier quand il a les tests sous les yeux** : 3 bogues sur 3, en 1 à 2 minutes. Les tests disent au modèle ce qui est attendu ; c'est plus efficace qu'une longue consigne. L'expert code d'oOTA (phi4:14b) met ~120 s pour ce genre de petite tâche : pour un petit fichier avec des tests, essayer d'abord le 4B → idée n°37.
- **Petit fichier → réécrire tout le fichier est plus rapide et aussi fiable ; gros fichier → blocs** (le serpent du 12/11 : 4 réécritures complètes de 30 à 98 min). oOTA accepte déjà un fichier entier complet ; la règle peut être : moins de ~100 lignes = fichier entier permis.
- La boucle d'Aider « modifier → lancer les tests → renvoyer l'échec au modèle » est la même que le bac à sable d'oOTA : confirmée.
## Essai 7 : Open Interpreter 0.0.61 (programme Windows officiel, 420 Mo, `codex exec --oss --local-provider ollama -m qwen3.5:4b`)

| Harnais | md | windows | gros |
|---|---|---|---|
| Sandbox « lecture seule » | ✘ toutes les commandes « bloquées par la règle » (Windows) | | |
| `native`, sandbox « écriture dans son dossier » | ✘ « 0 fichier » (faux) | ✘ demande à l'utilisateur | ✘ « utilise l'explorateur » |
| `little-coder` (fait pour les petits modèles) | ✘ « 15 » (faux) | ✘ renvoie à l'utilisateur | ✘ propose `du -h` (Linux) |

**0 sur 6**, 30 à 97 s par tâche.

Appris en le faisant tourner :
- **Sous Windows, leurs protections (sandbox) bloquent les commandes** et le 4B ne s'en remet pas. oOTA n'utilise pas de sandbox pour Goose ; elle protège autrement (outils en lecture seule, simulation au banc, accord pour supprimer).
- **Quand ses commandes échouent, le 4B INVENTE un résultat** (« 0 fichier ») **ou RENVOIE le travail** (« pourriez-vous m'indiquer… », « utilisez l'explorateur »). Ce sont exactement les deux défauts qu'oOTA surveille (rappel « fait seulement avec une preuve », `$reDemandeLieu`, promesses vides). Confirmé : ces filets sont nécessaires, et il faut y ajouter les phrases « vous pouvez exécuter vous-même… », « utilisez l'explorateur » (idée n°35).
- Un harnais « pour petits modèles » ne suffit pas : ce qui compte, c'est que les outils marchent vraiment sur la machine (shell PowerShell, pas de blocage) et des consignes adaptées à Windows.
## Essai 8 : OpenHands SDK 1.62 (`openhands-sdk` + `openhands-tools`, Python 3.12 isolé, 443 Mo)

| Tâche | Résultat | Temps | Commandes |
|---|---|---|---|
| md | ✔ 17 | 270 s | terminal bloqué par une commande `cmd` mal fermée → l'agent envoie Ctrl+C, Ctrl+D, Ctrl+Z, `reset`, puis PowerShell |
| windows | ✔ 11 Pro, build 22631 | 63 s | 5 essais : `Get-ComputerInfo`, `wmic`, `systeminfo | findstr`… |
| gros | ✔ 794 Mo | 24 s | 1 commande PowerShell juste |

**3 sur 3**, mais lent quand il se perd.

Appris en le faisant tourner :
- **Un terminal gardé ouvert peut rester bloqué** (une commande qui attend le clavier : guillemet pas fermé, invite) et l'agent perd des minutes à le débloquer. Goose lance chaque commande dans un PowerShell neuf : ce piège n'existe pas chez oOTA. Garder ce fonctionnement.
- **Le 4B mélange `cmd` et PowerShell** (`dir /b`, `find /c`, `wmic`, `findstr`) : ces commandes échouent ou donnent des sorties bizarres dans PowerShell. À ajouter dans les consignes de Goose à côté de « pas de commande Linux » → fait (`.goosehints`, 14/11).
- Leur détecteur de blocage n'a pas eu à intervenir (les essais variaient) : il vise les vraies répétitions, comme celui ajouté à oOTA le 13/11.
## Essai 9 : AnythingLLM Desktop (installeur officiel signé « Mintplex Labs Inc », 385 Mo → 1,6 Go installé)

Réglé par son API locale (sans compte) sur qwen3.5:4b + nomic-embed-text, télémétrie coupée. 3 documents d'oOTA indexés (LISEZ-MOI, INSTALLATION, CONSIGNES).

| Question | Mode « query » | Mode « chat » |
|---|---|---|
| D'ici quelle date oOTA doit être performante ? (30/11/2026) | ✔ cite « section L'objectif » (69 s) | ✔ (42 s) |
| Quel modèle pour les vraies questions ? (qwen3:8b) | ✔ (15 s) | ✔ cite la section (145 s) |
| Recette de la soupe de dragon martien ? (absurde) | ✔ honnête : « pas de recette réelle » (142 s) | ✔ honnête |

Appris en le faisant tourner :
- **Les réponses sont justes et citent la section du document** : une consigne RAG courte (« réponds avec le contexte, cite la source, dis si tu ne sais pas ») suffit au 4B. Même idée que l'idée n°12 faite le 13/11.
- **La réflexion du modèle n'est pas coupée** : de longs `<think>` en anglais → 15 à 145 s par réponse. oOTA coupe la réflexion (`think: false`, `GOOSE_THINKING_EFFORT: off`) : confirmé, c'est ce qui la rend 3 à 10 fois plus rapide.
- **Le « refus automatique » par seuil de ressemblance ne s'est jamais déclenché**, même pour la question absurde : avec nomic-embed-text en français, tout paraît « assez proche » (problème n°22). L'avertissement d'oOTA fondé sur le second tri (« aucun passage ne répond vraiment », 13/11) est plus fiable qu'un seuil.
- Piège d'installation : l'API d'envoi de documents est `/api/workspace/<nom>/upload-and-embed` (pas `/api/document/upload`) ; la discussion passe par `/stream-chat`.
## Essai 10 : Open WebUI 0.13.3 (pip, Python 3.11 isolé, 1,7 Go), lancé sans compte sur le port 8090

| Essai | Résultat | Temps |
|---|---|---|
| Documents : date de l'objectif (30/11/2026) | ✔ avec la source [3] | 158 s |
| Documents : modèle des vraies questions (qwen3:8b) | ✔ avec la source [1] | 135 s |
| Documents : question absurde | ✔ honnête (« ce sujet n'apparaît pas dans le contexte ») | 121 s |
| Recherche Internet (dernière version de Goose ; vrai : v1.59.1) | ✘ la recherche ne se déclenche pas par l'API (seulement depuis l'interface web) → le 4B **invente** « pas de version stable, fin 2023 » | 15 s |

Appris en le faisant tourner :
- **Réponses justes et sourcées [n], mais 2 à 2,5 min par question** (AnythingLLM : 15 à 70 s pour les mêmes questions). Open WebUI fait plusieurs appels au modèle en plus de la réponse (générer les requêtes, un titre, des étiquettes, des suggestions de suite) et met beaucoup de contexte. Leçon pour oOTA : **chaque appel au modèle en plus coûte cher sur ce PC** ; n'en ajouter que s'il est mesuré utile (même raison que `GOOSE_DISABLE_SESSION_NAMING`, 13/11).
- **Sans recherche, le 4B invente une réponse d'actualité avec assurance** (date de connaissances dépassée). Confirme la règle d'oOTA : toute question « récente » (versions, prix, actualité) part d'abord vers la recherche Internet, et Goose a la consigne « ne dis jamais mes connaissances s'arrêtent à… ».
- Les citations [n] demandées dans la consigne RAG sont bien suivies par le 4B : confirmé (idée n°12).

---

## Bilan de la deuxième passe (installation et essais réels)

| Projet | Tourne avec le 4B sur ce PC ? | Ce qu'oOTA en garde |
|---|---|---|
| Qwen-Agent | ✔ 3/3 en 17 s (appel natif) ; ✘ 0/3 (format texte) | appel d'outils natif ; agent minuscule pour les questions simples (idée n°34) ; ne jamais couper une sortie triée par la fin |
| Goose | ✔ 12/14 (banc) | moteur d'oOTA, réglages du 13/11 mesurés |
| smolagents | ✔ 3/3 (40 s) ; ✘ avec planification par le 4B | le plan reste au 14B ; surveiller « exécute-le toi-même » (idée n°35) |
| mem0 | ✔ dates et faits glissés ; ✘ garde les vieux faits, anglais, lent | le tri d'oOTA est meilleur ; idée n°30 validée |
| Letta | ✘ ne démarre pas (27 000 tokens > 16 384) | vérifier la taille avant d'envoyer (idée n°36) |
| Aider | ✔ 3 bogues corrigés par le 4B avec les tests (49 à 103 s) | petit fichier + tests → essayer le 4B d'abord (idée n°37) |
| Open Interpreter | ✘ 0/6 (sandbox Windows ; invente ou renvoie le travail) | confirme les filets d'oOTA ; phrases à surveiller (idée n°35) |
| OpenHands | ✔ 3/3 (terminal bloqué une fois) | un PowerShell neuf par commande ; pas de commandes `cmd` (fait) |
| AnythingLLM | ✔ 3/3 sur documents, sourcé ; lent (réflexion non coupée) | couper la réflexion (déjà fait) ; l'avertissement du second tri bat le seuil |
| Open WebUI | ✔ 3/3 sur documents, sourcé, mais 2 min ; ✘ recherche web par l'API | limiter les appels au modèle ; la recherche Internet est indispensable pour l'actualité |

Tout a été désinstallé après chaque essai (dossiers, données, entrées Windows vérifiés).

# Troisième passe (15/11/2026, nuit) : Hermes Agent, OpenClaw, NanoClaw, Jan, Cherry Studio

Demande de l'utilisateur : « fais un tour sur ces projets, prends les bonnes idées, les bonnes règles, les bons skills qui vont améliorer oOTA, puis supprime-les ». Code lu (copies légères dans le dossier temporaire de Claude, supprimées à la fin), rien installé ni lancé. Recherche faite d'abord sur Hugging Face : aucun assistant comme oOTA (les « Jarvis » y tournent en ligne, pas sur le PC).

## 11. Hermes Agent (NousResearch/hermes-agent, MIT) : l'agent qui apprend de ses tâches

- **Relecture en arrière-plan** (`agent/background_review.py`) : après un tour, une copie de l'agent relit la conversation et se demande « faut-il créer ou corriger une fiche, ou retenir un fait ? ». La conversation principale n'attend pas.
- **Ce qu'il ne faut JAMAIS retenir** (`_DO_NOT_CAPTURE_BLOCK`) : une panne due à un logiciel absent (on retient la commande qui l'installe) ; une **affirmation négative** (« tel outil ne marche pas » : elle devient un refus pendant des mois) ; une erreur passagère ; une tâche unique ; une suite d'essais qui n'a **pas abouti** présentée comme une méthode.
- **Forme d'une fiche** : une CLASSE de tâches (jamais le cas du jour) ; étapes dans l'ordre avec les vraies commandes ; chaque piège = une règle à l'impératif + sa raison, sans date ni histoire ; corriger la phrase fautive au lieu d'ajouter « en fait… » ; une section « Vérification » (une commande qui prouve le résultat).
- **Description courte, le déclencheur d'abord** : leur liste de fiches coupe la description à 60 caractères ; « ce qui dépasse n'aiguille jamais ».
- **Curateur** (`agent/curator.py`) : compte l'usage de chaque fiche, archive (jamais supprime) les fiches inutilisées, fusionne les fiches qui se chevauchent : « deux fiches qui se recouvrent trompent l'aiguillage ».

Intégration dans oOTA :
- ✅ **Idée n°40** : `Proposer-Fiche` (assistant.ps1). Après une tâche Goose RÉUSSIE d'au moins 3 commandes (sans boucle ni résumé forcé), le 8B relit en arrière-plan et rédige une proposition de fiche (ou d'ajout) d'après les commandes qui ont vraiment marché, avec les règles « à ne jamais retenir » ci-dessus. Les propositions vont dans `connaissances\fiches-proposees\` (jamais directement dans les fiches : une fiche fausse tromperait le 4B à chaque fois), chaque décision dans `decisions.log` ; l'entretien du soir les compte et Claude les vérifie. Essais réels : 3 tâches qui avaient échoué → rien proposé (correct) ; Wi-Fi réussi → « rien à retenir » en 18 s (correct : la fiche d'enquête couvre le réseau).
- ✅ Règle « ne jamais figer une affirmation négative ni un échec non résolu » ajoutée aux règles d'écriture des fiches (`All projects\CLAUDE.md`).
- ✅ Deux fiches qui se chevauchaient (`enqueter-sur-le-pc` et `connaitre-ma-machine` : « logiciels », « matériel », « démarrage » dans les deux) : descriptions rendues distinctes. Effet mesuré ci-dessous.
- 📝 Idée n°43 : raccourcir les descriptions (aujourd'hui 170 à 490 caractères, ~2 300 tokens à CHAQUE demande de Goose), déclencheur d'abord. À mesurer au banc Goose : le 4B choisit sa fiche avec.
- 📝 Idée n°44 : compter l'usage des fiches (lesquelles servent, lesquelles échouent), à partir des sessions Goose (`journal-echecs.ps1` les lit déjà).

## 12. OpenClaw (openclaw/openclaw, MIT)

- Liste des fiches compacte **avec un budget de taille** (`maxSkillsPromptChars`) ; dans leur mode le plus économe, la liste disparaît et l'agent CHERCHE une fiche quand il en a besoin. Rejoint l'idée n°43 (oOTA choisit déjà la fiche avant Goose).
- « **Promised work** » : une promesse (« je vais… ») crée une obligation de la tenir dans le même tour : déjà fait dans oOTA (`$rePromesseVide`, 13/11).
- « Un outil absent ou un appel raté décrit la session, pas ce qui est possible : vérifier avant de dire que c'est impossible » : déjà la règle d'oOTA (`.goosehints`).
- Le reste (passerelles Telegram/Discord, appareils, cache de prompt des fournisseurs en ligne) ne sert pas à un assistant local Windows.

## 13. NanoClaw (qwibitai/nanoclaw), Jan (janhq/jan), Cherry Studio (CherryHQ/cherry-studio)

- **NanoClaw** : construit sur le SDK de Claude, dans des conteneurs ; rien à reprendre pour un 4B local.
- **Jan** : leurs modèles 4B (Jan-v3-4B, Jan-v3.5-4B sur Hugging Face) sont des Qwen3-4B réentraînés pour le code et les maths, en anglais, plus anciens que qwen3.5:4b : pas adoptés. Leurs réglages recommandés (temperature 0.7, top_p 0.8, top_k 20) sont ceux de l'idée n°26 (toujours à mesurer).
- **Cherry Studio** : téléchargement bloqué (dépôt énorme), arrêté. Leurs « Skills » reprennent le format SKILL.md qu'oOTA utilise déjà.

## Trouvé en essayant oOTA pendant cette passe (corrigé à la cause)

1. **« Pas trouvé » devenait « n'existe pas »** : « quels programmes se lancent au démarrage ? » → Goose a conclu « aucun programme » (il y en a 12). Causes : (a) `trouver-sur-pc.ps1` retirait l'étiquette des lignes (DÉMARRAGE, IMPRIMANTE, LECTEUR…) avant de chercher : une question sur un TYPE de lignes ne trouvait rien ; corrigé pour toutes les étiquettes, avec la liste entière quand on demande un type ; (b) la règle rapide `$reInfoPC` envoyait toute question « … mon PC … ? » vers l'enquête sur l'utilisateur : « mon PC » seul ne décide plus ; (c) les deux fiches qui se chevauchaient. Après : réponse juste avec les 12 programmes, **37 s au lieu de 96 s** (réponse fausse), aiguillage 97/97, outils 26/26.
2. **Chiffres inventés sans aucune mesure** (idée n°41) : « les 5 processus qui prennent le plus de mémoire » → Goose a lu la fiche et répondu sans lancer de commande (« smss.exe 155 Mo », démarrage « le 19/12/2026 »). `Chiffres-Sans-Preuve` : les chiffres avec unité d'une réponse doivent se retrouver dans ce que les commandes ont affiché ; sinon Goose est relancé une fois pour mesurer. 6/6 cas de test justes (conversions comme 1343 Mo → 1,3 Go acceptées).
3. **Tâches planifiées absentes de la carte du PC** : le 4B réécrivait la recherche en « programmes au démarrage » et concluait « aucune tâche non Microsoft » (il y en a 24, sans compter celles de Microsoft). La carte liste maintenant les tâches planifiées hors Microsoft (qui les a créées, quand elles se lancent) ; la description de l'outil dit « garde les mots de l'utilisateur ». Après : liste juste en 53 s. Une consigne « réponds HORS-SUJET » a été essayée avant : le 4B l'ignore, retirée.
4. **Goose plein après 4 commandes** : départ ~8 900 tokens, résumé à 13 100. Essayé : 4B à 32 768 tokens (3,12 → 3,46 Go sur la carte graphique, même vitesse) via `GOOSE_INPUT_LIMIT` ; **retiré** : `ollama ps` montre 16 384 pendant un `goose run` (l'API compatible OpenAI qu'utilise Goose ignore `options.num_ctx`). Piste restante : un modèle dérivé avec `PARAMETER num_ctx 32768` (idée n°42). En attendant, les descriptions de fiches raccourcies (idée n°43) libèrent ~1 500 tokens.
## Ressources toutes faites (17/11/2026, demande de l'utilisateur : « grosses fiches, carnets de méthodes, juges »)

- **tldr-pages** (tldr-pages/tldr, CC-BY 4.0) : ~7 000 pages d'aide courtes (description + exemples), dont 54 en français pour Windows. ✅ Devenu le carnet `pc__carnet_commandes`, filtré sur les commandes présentes sur ce PC.
- **agentic-awesome-skills** (sickn33, MIT / CC-BY 4.0) : 2 981 fiches SKILL.md, index `skills_index.json`. Surtout du développement web et du cloud. ✅ `pieges-powershell` (tiré de powershell-windows + windows-shell-reliability). ❌ Tout importer : chaque description de fiche est envoyée au 4B à chaque demande ; 3 000 fiches en anglais noieraient les 30 d'oOTA.
- **Juges** : Selene Mini (Atla, 8B, Ollama `atla/selene-mini`), Flow-Judge (3,8B, Apache-2.0), Glider (Patronus, 3,8B). ❌ pour l'instant : le juge 4B d'oOTA fait 16/16 au banc `amelioration\banc-juge.py` (archivé le 20/11 dans `sauvegardes\rangement-20261120\`) avec une consigne précise ; un 8B ne tient pas avec le 4B dans 6 Go. 📝 Flow-Judge / Glider (3,8B) à mesurer au même banc si le 4B se met à rater.
- **Hugging Face** : ✅ `paraphrase-multilingual` (sentence-transformers) pour la recherche par le sens en français. 📝 idée n°49.