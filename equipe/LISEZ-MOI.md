# L'équipe d'IA d'oOTA

oOTA ne répond plus seulement lui-même : pour une **mission** (analyse de bug, écriture de code, étude approfondie), il **dirige une équipe** de modèles locaux, un à la fois, et te rend une réponse unique, honnête sur ses doutes.

## Démarrer

| Comment | Ce que ça fait |
|---|---|
| Raccourci **« Équipe IA »** (dossier `Assistant oOTA`) ou `equipe\demarrer.ps1` | Vérifie Ollama, liste les modèles, lance l'interface web et ouvre le navigateur sur **http://127.0.0.1:8765** |
| Raccourci **oOTA** du Bureau | Le terminal habituel. Depuis le 11/11/2026, l'équipe ne part **jamais toute seule** : tape **`!equipe ta demande`** (pour du code, oOTA répond d'abord avec un seul expert puis te le propose) |
| `equipe\arreter.ps1` | Arrête l'interface et décharge les modèles (rend la mémoire à Windows) |

Préfixes utiles dans oOTA : `!equipe …` (équipe complète), `!expert …` (une seule IA experte, 2 à 3 min), `!conseil …` (conseil rapide, ~2 min), `!modele qwen3:14b …` (réponse directe par le modèle de ton choix).

## Qui fait quoi

| Rôle | Modèle (profil complet) | Mission |
|---|---|---|
| Cerveau d'oOTA | `qwen3:14b` | plan, comparaison, synthèse finale |
| Raisonnement | `deepseek-r1:14b` | causes possibles, logique (sa réflexion est gardée dans le journal) |
| Technique | `phi4:14b` | code, analyse technique ; corrige son travail après la critique |
| Critique | `llama2:13b` | relit et contredit (modèle ancien de 2023 : comparaison historique, pas un juge fiable) |
| Secours | `qwen3:8b` | remplace un agent absent ou trop gros pour la RAM libre (si le « remplaçant » prévu dans `roles.json`, ex. qwen3:14b pour phi4, n'est pas installé) |
| Goose | `qwen3.5:4b` | **seul à toucher au PC**, en lecture seule pendant une mission |

Les rôles se changent dans `roles.json` (ou l'onglet **Réglages** de l'interface). Profil **léger** (`--leger`) : mêmes rôles avec les petits modèles, 3 à 5 fois plus rapide.

## Déroulé d'une mission

1. **Souvenirs** : oOTA cherche dans la mémoire commune ce qui ressemble à la demande.
1 bis. **Documents** : oOTA cherche dans tes documents (base de connaissances) et donne les passages au cerveau (il n'y a plus d'agent Documents depuis le 11/11/2026 : un chargement de modèle en moins).
2. **Plan** : le cerveau découpe la demande en **1 à 3** sous-tâches et ne donne du travail qu'aux agents **utiles**.
3. **Agents un par un** : chacun lit le travail des précédents et peut le contester. Si une info doit être lue sur le PC, c'est Goose qui la lit.
4. **Comparaison** : points d'accord et de désaccord.
5. **Vérification** : sur chaque désaccord, chaque agent reçoit l'argument opposé et doit **maintenir (en justifiant) ou corriger** (2 tours maximum).
3 bis. **Bac à sable** : le code Python de l'agent Technique est **exécuté pour de vrai** (`equipe\bac_a_sable\`, `python -I`, 30 s max) ; un test raté lui est renvoyé et il corrige (3 fois au plus). Le code PowerShell n'est jamais exécuté (seulement relu).
6. **Critique croisée** (seulement s'il y a au moins 2 avis, ou du code), avec les résultats des tests, puis **correction** du travail technique (retesté ; si la correction casse les tests, oOTA garde la version qui marchait).
7. **Synthèse** : conclusion (avec « code testé : X tests sur Y réussis » ou « code non testé »), apport de chaque agent, désaccords restants, niveau de confiance.

Durée : **10 à 40 min** avec les 14B (ils ne tiennent pas entiers dans les 6 Go de la carte graphique : ~3 à 6 tokens/s). Un seul gros modèle est chargé à la fois ; oOTA décharge les autres avant chaque appel et ne charge pas de 14B si la RAM libre est sous 12 Go.

## Mémoire commune

Fichier `equipe\memoire\equipe.db` (SQLite, gardé après redémarrage, sauvegardé par `amelioration\sauvegarde.ps1`). Tables : projets, missions, echanges, desaccords, decisions, souvenirs.

```powershell
python -I equipe\oota_equipe.py --souvenir "ce qu'il faut retenir"
python -I equipe\oota_equipe.py --memoire chercher "texte"
python -I equipe\oota_equipe.py --memoire lister souvenirs        # ou missions, decisions, projets
python -I equipe\oota_equipe.py --memoire modifier souvenirs 3 "nouveau texte"
python -I equipe\oota_equipe.py --memoire supprimer souvenirs 3
```

Ou l'onglet **Mémoire** de l'interface. Un texte qui ressemble à un mot de passe ou une clé est refusé.

## Fichiers

| Fichier | Rôle |
|---|---|
| `oota_equipe.py` | moteur : plan, distribution, confrontation, synthèse ; ligne de commande |
| `bac_a_sable.py` | exécution isolée du code Python de l'équipe et comptage des tests |
| `ressources.py` | RAM, VRAM, CPU, chargement / déchargement des modèles |
| `memoire.py` | base SQLite + recherche par le sens (`nomic-embed-text`) |
| `interface.py` + `interface.html` | interface web locale (127.0.0.1 seulement) |
| `roles.json` | rôles, modèles, réglages (délai max par agent 600 s, num_ctx 8192…) |
| `missions_logs\` | une mission = un fichier .md lisible (tout le débat, les réflexions, les mesures) |
| `installer_modeles.ps1` | télécharge les modèles un par un (espace disque vérifié, PC éveillé) |
| `journaux\` | journal des installations |

## Recommandations

- Ne lance pas une mission pendant que Goose ou une autre fenêtre oOTA travaille (Ollama traite une demande à la fois) : oOTA refuse si Goose tourne.
- Pour une question courte, préfère un seul expert (`!expert`) ou le conseil (`!conseil`) : l'équipe est faite pour les gros travaux.
- Le journal de chaque mission (`missions_logs\`) fait foi : un agent qui n'apparaît pas dedans n'a pas été appelé.
