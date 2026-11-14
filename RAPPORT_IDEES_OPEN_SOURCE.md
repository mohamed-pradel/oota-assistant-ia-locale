# Rapport : toutes les idées récupérées dans les 10 projets d'IA locale

*13 et 14/11/2026. Deux passes : 1) lecture du code des 10 projets ; 2) chaque projet installé, essayé avec qwen3.5:4b sur ce PC, puis désinstallé.*
*Détails complets, preuves et chiffres : `SAVOIR_OPEN_SOURCE.md`. Liste de travail : `IDEES_AMELIORATIONS.md` (n° 26 à 37).*

---

## 1. En une phrase

Les 10 projets disent la même chose : **un petit modèle oublie les consignes, donc il faut vérifier par le programme, lui renvoyer ses erreurs avec de quoi les corriger, et lui envoyer peu de texte.**

## 2. Résultats mesurés

| Mesure | Avant | Après |
|---|---|---|
| Tâches Goose (banc, 14) | 10/14 | **12/14** |
| Outils d'oOTA (23) | 23/23 | 23/23 |
| Aiguillage d'oOTA (90) | 90/90 | 90/90 |

Réparés : « disque » (boucle), « processeur » (outil inventé), « documents » (trop long).

---

## 3. Idées déjà intégrées dans oOTA (✅ 15)

### Vérifier par le programme, pas par la consigne
1. **Fichiers annoncés vérifiés** (smolagents) : Goose dit « fichier créé C:\…\x.txt » → oOTA vérifie qu'il existe ; sinon, elle le relance une fois.
2. **Détecteur de boucle** (OpenHands) : même action + même résultat 3 fois → Goose arrêté tout de suite et relancé avec le modèle au-dessus (avant : 10 min d'attente).
3. **Vérificateur de syntaxe** `outils\verifier-code.ps1` (Aider, Qwen Code) : .ps1, .py, .js, .json, .html, sans rien exécuter. Utilisable par oOTA (outil `verifier_code`), par Goose (consigne) et par l'expert code (son PowerShell, jamais vérifié avant, l'est maintenant).

### Rendre l'erreur au modèle, avec de quoi la corriger
4. **Outil en échec** (Qwen-Agent) : l'erreur est montrée au modèle une fois pour qu'il corrige son paramètre, avant de passer à Goose.
5. **Bloc AVANT introuvable** (Aider) : oOTA renvoie les VRAIES lignes du fichier les plus proches.
6. **Bloc APRÈS déjà présent** (Aider) = déjà fait, plus compté comme une erreur.
7. **« Ce fichier est la seule version à jour »** (Aider) dans les demandes de correction.
8. **JSON tolérant** (Qwen-Agent) : appels d'outils lus même avec ```json, virgule en trop, apostrophes.

### Garder la mémoire de Goose courte et propre
9. **Rappel relu à chaque tour** (Goose, extension « tom ») : `rappel.md`, 7 règles courtes.
10. **Grosses sorties rangées dans un fichier** (Goose) : 20 000 caractères au lieu de 200 000.
11. **Un appel au modèle de moins** par demande (Goose : pas de nom de session).

### Mémoire et documents
12. **Dates du jour sur les souvenirs relatifs** (mem0) : « hier », « la semaine dernière ».
13. **Avertissement quand aucun document ne répond** (AnythingLLM) : « dis franchement que tu n'as rien trouvé ».
14. **Citer la source de chaque information** (Open WebUI) : idée n°12, faite.

### Consignes
15. **Commandes jamais interactives** (Open Interpreter) et **pas de commandes `cmd`** (`dir /b`, `findstr`, `wmic`) à côté de « pas de Linux » (OpenHands).

Bonus : fiche `github-mes-depots` (télécharger un projet GitHub, piège du certificat), règle d'écriture des consignes « à la Letta » dans `CLAUDE.md`.

---

## 4. Idées à faire (📝 12), par ordre d'intérêt

| N° | Idée | Source | Preuve | Gain attendu |
|---|---|---|---|---|
| **34** | **Agent minuscule** pour les questions simples sur le PC (4B + 1 outil PowerShell, consigne de 2 lignes), avant Goose | Qwen-Agent | **essayé : 3/3 en 17 s** (Goose : 20 à 150 s) | beaucoup plus rapide |
| **36** | **Mesurer la taille avant d'envoyer** à Ollama ; réduire si ça dépasse | Letta | essayé : Letta refuse au lieu de couper | évite les consignes coupées sans prévenir |
| **35** | Surveiller « exécute-le toi-même », « utilise l'explorateur », « pourriez-vous m'indiquer… » et relancer | smolagents, Open Interpreter | **vu 5 fois** pendant les essais | moins de travail renvoyé à l'utilisateur |
| **37** | Petit fichier avec tests : **le 4B d'abord**, phi4 seulement s'il échoue | Aider | **essayé : 3 bogues corrigés en 49 à 103 s** | code plus rapide |
| **33** | Vrais outils `localiser` / `enqueter-sur-le-pc` pour Goose (il les invente) | Open Interpreter | banc : test « fichier » | dernier échec du banc |
| **28** | Réécrire `.goosehints` en principes courts (moins de MAJUSCULES) | Letta | — | consignes mieux suivies |
| **30** | Retenir tout seul les faits glissés (« ma fille Sara adore peindre ») | mem0 | **essayé : marche avec le 4B**, mais 20 à 45 s | mémoire plus riche (en arrière-plan) |
| **31** | Mettre la bonne fiche dans `rappel.md` quand une commande échoue | Open Interpreter | — | aide au bon moment |
| **32** | Détecteur de blocage : aussi A-B-A-B et « parle sans agir » | OpenHands | — | moins de boucles |
| **26** | Réglages Qwen recommandés (temperature 0.7, top_p 0.8) | Qwen-Agent | utilisés dans les essais (bons) | à mesurer au banc |
| **27** | Résumer les vieux résultats d'outils au lieu de les couper | Qwen-Agent | — | utile si conversations longues |
| **29** | Plan du chef : « faits connus / à chercher » | smolagents | essai : un 4B qui planifie fait **moins bien** | seulement pour le 14B |

**Conseil** : commencer par **34** (le plus gros gain, déjà prouvé), puis **36** et **35**.

---

## 5. Ce que les essais ont CONFIRMÉ (garder tel quel)

- **Appel d'outils natif d'Ollama** : le format texte de Qwen-Agent fait 0/3 avec le 4B.
- **Réflexion du modèle coupée** : AnythingLLM et Open WebUI, qui la laissent, mettent 15 à 150 s par réponse.
- **Le plan fait par un 14B, pas par le 4B** (smolagents : le 4B qui planifie abandonne).
- **Un PowerShell neuf par commande** (OpenHands a perdu 4 min dans un terminal bloqué).
- **La mémoire triée d'oOTA** (ajouter / mettre à jour / supprimer) bat mem0, qui garde les faits périmés.
- **Le second tri des documents** bat un seuil de ressemblance (le seuil ne refuse jamais rien en français).
- **La recherche Internet obligatoire pour l'actualité** : sans elle, le 4B invente (« fin 2023 »).
- **Des consignes courtes** : Letta (27 000 tokens) ne peut même pas démarrer avec un 4B.

## 6. Erreurs à ne jamais refaire (apprises en route)

- **Écrire le mauvais geste en exemple** : « Pas : appeler l'outil localiser » a fait APPELER localiser. Exemples en positif seulement.
- **Couper une sortie triée par la fin** : on perd les meilleurs résultats (« yg.rar 75 Mo » au lieu de « 794 Mo »).
- **Changer les consignes pendant une mesure** : le résultat ne veut plus rien dire.
