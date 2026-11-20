# Rangement proposé (revue complète du projet, 20/11/2026)

Décisions de l'utilisateur le 20/11/2026 appliquées le jour même : chaque ligne dit « fait le 20/11 » ou « non décidé ». Archives : `sauvegardes\rangement-20261120\` (même arborescence que dans le projet) et `sauvegardes\equipe-retiree-20261116\`. Ce qui reste « non décidé » n'a pas été touché (règle du 17/11).
Pour chaque ligne : ce que c'est, pourquoi ça semble inutile, la preuve, la taille, l'action proposée.
« Archiver » = déplacer dans `sauvegardes\rangement-20261120\` (rien n'est perdu, et oOTA ne le voit plus).
Preuve « aucun appel » = recherche du nom dans tous les .ps1 / .py / .json / .cmd du projet et dans les fiches (`~\.agents\skills`), hors `sauvegardes\` et `reconstruction\`.

## A. À décider en priorité (ce ne sont pas des fichiers en trop)

| # | Quoi | Problème | Preuve | Proposition |
|---|---|---|---|---|
| A1 | **Les fiches de Claude ne sont plus cachées à Goose** (`outils\masquer-fiches-claude.ps1`) | oOTA lance Goose depuis `C:\Users\<utilisateur>` (`assistant.ps1`, ligne 60). Goose lit alors `C:\Users\<utilisateur>\.claude\skills` comme les fiches « du projet en cours », AVANT les fiches « écran » de `%APPDATA%\Block\goose\config\skills`. Les 13 fiches anglaises de Claude (docx, pdf, xlsx, morning…, ~2 800 tokens) sont donc de nouveau dans chaque demande à Goose. | `goose skills list` lancé depuis `C:\Users\<utilisateur>` : docx = « Use this skill whenever… » (fiche de Claude) ; lancé depuis `%TEMP%` : docx = « (Claude seulement) ». Dans les requêtes enregistrées par Goose (`llm_request.*.jsonl`), le masquage n'a marché que le 16/11 entre 0 h 41 et 6 h 11 (Goose travaillait alors dans le dossier d'un projet). | Essayé et vérifié (puis retiré) : une fiche écran dans `C:\Users\<utilisateur>\.goose\skills\<nom>\SKILL.md` gagne aussi depuis `C:\Users\<utilisateur>`. Correction proposée : que `masquer-fiches-claude.ps1` écrive aussi ses écrans dans `~\.goose\skills`. **Pas appliqué** : ça change ce que le modèle reçoit, il faut relancer les bancs avec IA (`tests\lancer-tests.ps1 -Complet`) quand la carte graphique est libre.  → **fait le 20/11** : écrans aussi dans `~\.goose\skills`, lancé par `installer.ps1` ; départ de Goose 10 222 → 8 271 tokens ; bancs 102/102, 7/7, Goose 13/14 (jeux-seul raté puis 3/3 relancé) ; test dans `tests\fiches-et-journal.Tests.ps1` (journal, problème n°123) |
| A2 | **Les fichiers de l'équipe d'IA retirée** | `CONSIGNES.md` (16/11) dit « Fichiers de l'équipe rangés dans `sauvegardes\equipe-retiree-20261116\` ». Ce dossier n'existe pas, ni sur le disque, ni dans aucune sauvegarde zip. | Seule copie complète : `C:\Users\<utilisateur>\GooseBackups\auto\sauvegarde-2026-11-16_1146.zip` (oota_equipe.py, interface.py, roles.json, demarrer.ps1, MISSION_EQUIPE_IA.md, fiche equipe-ia). Les sauvegardes ne gardent que les 30 dernières : ce zip finira effacé. Une partie est aussi dans `reconstruction\equipe\` (sans oota_equipe.py). | Extraire ces fichiers du zip dans `sauvegardes\equipe-retiree-20261116\` (ce que la consigne annonçait), ou décider qu'on n'en a plus besoin et corriger la phrase de `CONSIGNES.md`.  → **fait le 20/11** : fichiers extraits du zip dans `sauvegardes\equipe-retiree-20261116\` (equipe\ : oota_equipe.py, interface.py/.html, roles.json, demarrer.ps1, arreter.ps1, ressources.py, tests_equipe.py, LISEZ-MOI.md, missions_logs\ ; MISSION_EQUIPE_IA.md ; fiches\equipe-ia\) |
| A3 | `CONSIGNES.md`, ligne « Fichiers de l'équipe rangés dans… » | Phrase fausse (voir A2). | — | À corriger selon le choix fait en A2 (c'est ton fichier : pas modifié).  → **fait le 20/11** : la phrase est devenue vraie (A2), rien à changer |

## B. Fichiers à la racine du projet

| Quoi | Ce que c'est | Pourquoi inutile | Preuve | Taille | Action proposée |
|---|---|---|---|---|---|
| `conversation` | fichier vide, sans extension (15/11 13:12) | rien dedans, rien ne l'écrit | 0 octet ; aucun appel | 0 o | supprimer  → **fait le 20/11** (supprimé) |
| `espace-libre.ps1` | 2 lignes qui affichent l'espace libre de C: (15/11, sans doute écrit par Goose pendant une tâche) | un essai ponctuel ; oOTA a `outils\sante-disque.ps1` et la fiche `sante-disque` | aucun appel (seulement cité dans la liste des scripts protégés de `outils\corbeille.ps1`) | 106 o | supprimer (et le retirer de la liste de `corbeille.ps1`)  → **fait le 20/11** (supprimé, retiré de `corbeille.ps1`) |
| `PLAN_NUIT.md`, `PLAN_NUIT_2.md` | plans de travail des nuits du 11 et du 13/11 | plans terminés, leur histoire est dans le journal | aucun appel par le code | 6 + 6 Ko | archiver  → **fait le 20/11** (archivé) |
| `PLAN_AMELIORATIONS.md`, `PLAN_DEBROUILLARDE.md` | plans du 11 et du 12/11 | remplacés par `IDEES_AMELIORATIONS.md` (tenu à jour) | aucun appel | 10 + 5 Ko | archiver  → **fait le 20/11** (archivé) |
| `RAPPORT_NUIT.md`, `RAPPORT_IDEES_OPEN_SOURCE.md` | rapports du 13 et du 14/11 | leur contenu utile est dans le journal et `SAVOIR_OPEN_SOURCE.md` | aucun appel | 11 + 7 Ko | archiver  → **fait le 20/11** (archivé) |
| `dossier-perso\` | petit projet personnel (affiche), 12/11 | n'a rien à voir avec oOTA | aucun appel depuis oOTA | 14 Ko | déplacer dans `Desktop\All projects\` (à côté d'oOTA)  → **fait le 20/11** (déplacé dans `Desktop\All projects\dossier-perso\`) |
| `Anciens raccourcis\` | 14 raccourcis (Lancer Goose…, Conseil IA…) | remplacés par les préfixes d'oOTA (`!goose`, `!conseil`…), d'après `LISEZ-MOI.md` | tous fonctionnent encore (cibles présentes) | 18 Ko | garder ou supprimer, au choix  → **archivé le 20/11** (décision de l'utilisateur : `sauvegardes\rangement-20261120\Anciens raccourcis\`) (« Lancer Goose - rapide », cassé par le retrait de son modèle, supprimé le 20/11 à la demande de l'utilisateur) |
| `conseil_logs\` | 5 débats du conseil d'IA (10/11) | plus rien depuis le 10/11 | `conseil.ps1` y écrit toujours s'il est utilisé | 31 Ko | garder (petit) ou archiver les anciens  → **5 débats archivés le 20/11** (décision de l'utilisateur : `sauvegardes\rangement-20261120\conseil_logs\` ; le dossier reste pour les futurs débats) |

## C. Copies de secours (.bak) éparpillées dans le projet

Toutes antérieures au 16/11 ; les sauvegardes zip quotidiennes (`GooseBackups\auto`) et `sauvegardes\` font ce travail.

| Quoi | Taille | Action proposée |
|---|---|---|
| `amelioration\banc-essai.json.bak`, `.bak-nuit`, `.bak-nuit-16-11` | 36 Ko | archiver  → **fait le 20/11** (archivé) |
| `amelioration\connaissances.py.bak-idee10`, `journal-echecs.ps1.bak-nuit`, `juge-jeu.json.bak-qui-parle`, `sauvegarde.ps1.bak`, `sauvegarde.ps1.bak-nuit` | 38 Ko | archiver  → **fait le 20/11** (archivé) |
| `equipe\bac_a_sable.py.bak-nuit`, `memoire.py.bak-20261112`, `.bak-8-9`, `.bak-retiens`, `tester_web.js.bak-essai2`, `.bak-essai7`, `.bak-reprise` | 103 Ko | archiver  → **fait le 20/11** (archivé) |
| `equipe\memoire\equipe.db.bak-20261112` | 276 Ko | archiver  → **fait le 20/11** (archivé) |
| `equipe\memoire\mission.lock` (verrou vide du 16/11, l'équipe est retirée) | 0 o | supprimer  → **fait le 20/11** (supprimé) |
| `%APPDATA%\Block\goose\config\.goosehints.bak-20261112`, `-20261115`, `-20261117` | 33 Ko | archiver (hors projet)  → **fait le 20/11** (archivé dans `rangement-20261120\goose-config\`) |
| dossiers `__pycache__` (amelioration, equipe, voix) | 185 Ko | supprimer (Python les refait seul)  → **fait le 20/11** (supprimés, aussi ceux d'`outils` et `tests`) |

## D. Scripts et données qui ne sont plus appelés

| Quoi | Ce que c'est | Preuve | Taille | Action proposée |
|---|---|---|---|---|
| `amelioration\banc-code.ps1` + `amelioration\banc-code\` | banc de code du 13/11 (choix du modèle pour corriger une page) | aucun appel ; mesure finie (résultat dans `experts.json`) | 44 Ko + script | archiver  → **fait le 20/11** (archivé) |
| `amelioration\banc-equipe\` | banc de l'équipe d'IA (16/11) | l'équipe est retirée ; seuls `CONSIGNES.md` et `LISEZ-MOI.md` citent ses rapports (dans `rapports\`, à garder) | 43 Ko | archiver  → **fait le 20/11** (archivé) |
| `amelioration\comparer-modeles.ps1` | comparaison de modèles du 12/11, chemin écrit en dur | aucun appel | petit | archiver  → **fait le 20/11** (archivé) |
| `amelioration\banc-reponses.ps1` + `banc-reponses.json` | banc des réponses du 12/11 | aucun appel (ni tests, ni entretien) | 7 Ko + script | garder si tu veux encore mesurer les réponses, sinon archiver  → **fait le 20/11** (archivé) |
| `amelioration\juge-banc.ps1` + `juge-jeu.json`, `amelioration\banc-juge.py` | bancs du juge (11 et 17/11) | appelés seulement l'un par l'autre | 19 Ko + scripts | garder (utiles si on change le modèle du juge) ou archiver  → **fait le 20/11** (archivé) |
| `amelioration\fabriquer-exemples.ps1`, `fabriquer-suites.ps1`, `entrainer-aiguilleur.py`, `ecrire-consignes-aiguilleur.ps1`, `lancer-seance-entrainement.ps1`, `arreter-seance-entrainement.ps1`, `seance-surveillee.ps1` | outils de l'entraînement de l'aiguilleur | l'entraînement a été abandonné le 19/11 (règle par le code) ; ils ne s'appellent qu'entre eux | ~60 Ko | archiver **après** la fin du travail de l'autre session (mesure du classeur, idée n°51)  → **fait le 20/11** (archivé ; le test de `seance-surveillee.ps1` archivé avec lui dans `rangement-20261120\tests\`, l'exemple de la fiche `carte-graphique-calcul-tdr` réécrit) |
| `outils\gguf-ollama.ps1` | chemin du fichier GGUF d'un modèle (idée n°21, llama.cpp) | aucun appel | petit | garder si l'idée n°21 continue, sinon archiver  → **fait le 20/11** (archivé) |
| `image\fabriquer-animation.py`, `image\reduire-pixels.py` | ont fabriqué le logo animé le 12/11 | aucun appel ; le résultat (`logo-anim.ans`, `logo-console.ans`) est utilisé | 7 Ko | archiver  → **fait le 20/11** (archivé) |
| `image\apercu-demarrage.gif`, `logo-anim-32.png`, `logo-oota-256.png`, `logo-oota-512.png`, `logo-oota-console-28.png` | images du logo | aucun appel (les logos utilisés : `.ico`, `.svg`, `.ans`) | ~310 Ko | garder (ce sont les logos)  → gardé (décision du 20/11) |
| `equipe\tests_web\serpent\` (11 pages du jeu du serpent, 12/11) | essais de la nuit du 12/11 | aucun appel | 51 Ko | archiver  → **fait le 20/11** (archivé) |
| `equipe\bac_a_sable\mission_expert\` (3 essais) | restes d'exécutions du bac à sable | recréé à chaque essai | 19 Ko | supprimer  → **fait le 20/11** (supprimé) |
| Fonction `Oreille-Active` dans `assistant.ps1` (ligne ~4017) | une ligne de code | jamais appelée nulle part (ni code, ni tests) | 1 ligne | retirer  → **fait le 20/11** (retiré) |

## E. Copie `reconstruction\`

| Quoi | Problème | Action proposée |
|---|---|---|
| `reconstruction\entretien.ps1`, `reconstruction\sauvegarde.ps1` (à la racine de la copie) | vieilles copies (15/11 et 11/11) ; les bonnes sont dans `reconstruction\amelioration\` | supprimer  → **fait le 20/11** (supprimés) |
| `reconstruction\ecrire-consignes-aiguilleur.ps1`, `entrainer-aiguilleur.py` (racine de la copie) | doublons de `reconstruction\amelioration\` | supprimer  → **fait le 20/11** (supprimés) |
| `reconstruction\equipe\` : `arreter.ps1`, `demarrer.ps1`, `interface.py`, `interface.html`, `ressources.py`, `roles.json`, `LISEZ-MOI.md` | copies de l'équipe retirée (plus dans le projet) | archiver avec A2  → **fait le 20/11** (archivés avec A2 : `equipe-retiree-20261116\reconstruction\equipe\`) |
| `reconstruction\oota_realisations.md`, `profil_utilisateur.md` | copies du 11-12/11, jamais rafraîchies (le profil contient des infos personnelles) | supprimer ou ajouter à la sauvegarde  → **archivé le 20/11** (décision de l'utilisateur : `sauvegardes\rangement-20261120\reconstruction\` ; les vraies versions restent à la racine et dans chaque zip) |
| `installer.ps1`, `outils\*.py` dans la copie | n'étaient jamais rafraîchis (copie d'`installer.ps1` du 15/11) | **corrigé le 20/11** : `amelioration\sauvegarde.ps1` les recopie maintenant |

## F. Hors du projet

| Quoi | Problème | Action proposée |
|---|---|---|
| Modèle `qwen3:4b-instruct-2507-q4_K_M` (2,5 Go) | ne sert que de remplaçant si `gemma4:e2b` manque dans `conseil.ps1` ; aussi installé par `installer.ps1` | garder ou retirer (`ollama rm`, et de la liste d'`installer.ps1`)  → **fait le 20/11** (`ollama rm` ; retiré d'`installer.ps1` et d'`INSTALLATION.md` ; `conseil.ps1` prend `qwen3.5:4b` sur le processeur si Gemma manque, avec un message) |
| `connaissances\lieux.json` : 4 lieux qui n'existent plus (`essai_oota_notes\notes.py`, `Desktop\oOTA_archives`, `C:\Users\<utilisateur>\data`, `%TEMP%\essai-photos-oota`) | `localiser.ps1` les ignore déjà (il vérifie qu'ils existent) | les retirer du carnet, sans urgence  → **fait le 20/11** |
| `sauvegardes\parasites-du-15-11-soir\` (1 558 fichiers, dont un dossier `vendor` PHP) | restes d'un projet installé par erreur dans le dossier d'oOTA le 15/11 (7,1 Mo) | supprimer si plus utile  → **fait le 20/11** (supprimé) |
