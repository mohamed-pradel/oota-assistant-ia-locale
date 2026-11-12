# Plan des améliorations d'oOTA (choisies le 11/11/2026)

> Ce que tu as **accepté** : 8 changements + « une seule IA quand ça suffit », répartis en 7 étapes ci-dessous.
> Ce que tu as **refusé** (je n'y touche pas) : équipe plus légère, suppression de `phi4:14b`, suppression de `llama2:13b`, Git.
>
> Règles pour toute la mise en place :
> - **Sauvegarde avant de commencer** (`amelioration\sauvegarde.ps1`) + copie `.bak` de chaque fichier modifié.
> - **Rien n'est supprimé** : ce qui ne sert plus est rangé dans un dossier `Anciens\`.
> - **Après chaque étape : banc d'essai** (doit rester à 29/29 pour l'aiguillage). Si un score baisse, je corrige avant de passer à la suite.
> - Journal du projet, fiches Goose et `reconstruction\` mis à jour à la fin de chaque étape.

---

## Étape 0 : sauvegarde et point de départ (~5 min)
1. Lancer `amelioration\sauvegarde.ps1` (zip complet).
2. Lancer le banc d'essai et noter les scores de départ (aiguillage, tâches Goose), et le temps moyen de réponse d'oOTA.

## Étape 1 : mise à jour d'Ollama (~15 min)
*Faite en premier pour que tous les changements suivants soient testés sur la nouvelle version.*
1. Vérifier la signature de l'installeur déjà téléchargé (`OllamaSetup.exe`, doit être « Ollama Inc. »).
2. Fermer Ollama, installer en silencieux (sans `-Wait`, piège connu), relancer.
3. Vérifier : `ollama --version`, `qwen3.5:4b` toujours « 100 % GPU », vitesse ~22 tokens/s.
4. Tester `phi4:14b` **avec** et **sans** `LLAMA_ATTN_ROT_DISABLE` : si la nouvelle version corrige le bug, je te propose de retirer la variable (sinon elle reste).
5. Tester rapidement chaque modèle de l'équipe (`--tester-modele`).
- ⚠ Si quelque chose casse : réinstaller l'ancienne version 0.40.15 (lien dans le journal, section 5).

## Étape 2 : un tri plus rapide et plus fiable (~1 h)
**2a. Les mots-clés d'abord.** Dans `assistant.ps1`, une nouvelle fonction `Trier-Rapide` passe **avant** l'IA :
- elle reprend les filets de sécurité actuels (réglages Windows, jeux, « mes documents », questions sur oOTA…) ;
- si un cas est **sûr**, oOTA décide tout de suite, sans appeler l'IA ;
- sinon (doute), on appelle `Classer` comme aujourd'hui, et les garde-fous restent derrière.

**2b. `Corriger` seulement s'il y a des fautes.** Un petit test (mots inconnus, lettres doublées, mots collés) décide si la phrase a besoin d'être corrigée. Une phrase propre passe directement.

**2c. Frontière nette conseil / équipe :**
- **conseil** (`important`, ~2 min) = avis, choix, explication, plan, comparaison générale ;
- **équipe** (`mission`, 20 min et plus) = **seulement** du code à écrire ou un bug / une erreur à analyser ;
- en cas de doute, c'est le conseil, et oOTA affiche « tape !equipe si tu veux l'équipe complète ».

**Tests :** banc 29/29 + 8 nouveaux cas (phrases propres, phrases avec fautes, cas limites conseil / équipe). Je mesure aussi le temps gagné par question.

## Étape 2 bis : une seule IA (la meilleure) quand ça suffit (~1 h)
*Ta demande du 11/11 : ne pas faire travailler toutes les IA à chaque question, ni lancer un long débat quand une seule bonne réponse suffit.*

**Principe : par défaut, UNE seule IA répond, la mieux placée pour la question. Le débat et l'équipe deviennent l'exception.**

1. Nouveau type de tri **« expert »** : oOTA choisit **un seul modèle** selon le sujet, sans débat :
   | Sujet de la question | Modèle choisi |
   |---|---|
   | Petite question, discussion, traduction | `qwen3.5:4b` (rapide, quelques secondes) |
   | Code, script, programmation | `qwen3:14b` ou `phi4:14b` (selon le banc) |
   | Maths, logique, raisonnement pas à pas | `deepseek-r1:14b` |
   | Rédaction, résumé, texte long | `gemma4:12b` |
   | Explication approfondie, avis argumenté | `qwen3:14b` |
   Le tableau est dans un fichier `experts.json`, modifiable sans toucher au script. oOTA affiche « → réponse de l'expert *X* ».
2. **Le conseil (débat Qwen + Gemma) ne se lance plus tout seul** pour toutes les questions « importantes » : seulement pour un vrai choix personnel (« je dois choisir entre… », « que ferais-tu à ma place… ») ou si tu tapes `!conseil`.
3. **L'équipe complète ne se lance jamais toute seule** : seulement avec `!equipe`. Pour du code ou un bug, oOTA répond d'abord avec l'expert seul, puis propose : « tape !equipe si tu veux que toute l'équipe vérifie ».
4. **Dans une mission d'équipe, seules les IA utiles travaillent** : aujourd'hui le plan oblige à donner une tâche à *chaque* rôle. Je retire cette obligation. Le cerveau choisit 1, 2 ou 3 agents selon la demande, et la critique ou la vérification des désaccords ne se lancent que s'il y a au moins 2 avis à comparer.
5. Nouveau préfixe `!expert <question>` pour forcer la réponse d'un seul expert.

**Tests :** 10 nouveaux cas dans le banc (code, maths, rédaction, avis, choix de vie) : le bon expert doit être choisi, et aucun débat ne doit partir sans raison. Je mesure aussi le temps moyen d'une réponse « expert » (objectif : 1 à 3 min avec un 14B, au lieu de 2 min de débat ou 25 min d'équipe).

## Étape 3 : les scripts deviennent des outils d'oOTA (~2 h, le plus gros changement)
1. Nouveau fichier `outils.json` : la liste des outils sûrs, avec leurs paramètres :
   - `parametres-windows` → `parametres.ps1 <action> <valeur>` (luminosité, volume, thème, Bluetooth, Wi-Fi…) ;
   - `lister-jeux-installes` → `jeux.ps1` ;
   - `installer-logiciel-verifie` → `installer.ps1 -Rechercher / -Installer / -Etat` ;
   - `mise-en-veille`, `taille-projet-ia`, `chercher-documents` (recherche par le sens).
2. Dans `assistant.ps1` : quand une demande d'action correspond à un outil, oOTA demande au modèle de **choisir l'outil et ses paramètres** (appel d'outils d'Ollama), **lance le script lui-même**, puis explique le résultat en français.
3. **Goose reste** pour tout le reste (tâche imprévue, fichiers, adb, PowerToys, tri de dossiers…), exactement comme aujourd'hui.
4. Sécurité : seuls les outils de la liste peuvent être lancés de cette façon. Les actions qui modifient le PC (installer, Bluetooth, Wi-Fi…) affichent ce qui va être fait avant de le faire.
5. Si l'outil échoue, oOTA repasse la demande à Goose avec la fiche (comme aujourd'hui).

**Tests :** les 12 demandes de réglages + les 5 demandes « jeux » ou « installation » du banc passent par les outils ; je compare le temps et le taux de réussite avec Goose.

## Étape 4 : l'équipe exécute son code pour de vrai (~1 h 30)
1. Quand l'agent Technique écrit du code Python avec des tests, oOTA :
   - l'enregistre dans un **dossier temporaire isolé** (`equipe\bac_a_sable\<mission>\`) ;
   - le lance avec `python -I`, **limité à 30 s**, sans accès au reste du projet ;
   - renvoie les erreurs ou les tests ratés à l'agent Technique, qui corrige (**3 essais maximum**).
2. La synthèse dit clairement : « code testé : X tests sur Y réussis » ou « code non testé ».
3. Le code PowerShell n'est **pas** exécuté automatiquement (trop risqué : il peut modifier le PC) ; il est seulement relu, et c'est signalé.
4. Le critique reçoit aussi les résultats des tests.

**Test :** je relance la mission Luhn de la nuit. Réussi si l'équipe voit et corrige elle-même le faux numéro de test « Visa valide ».

## Étape 5 : retirer l'agent Documents de l'équipe (~30 min)
1. `oota_equipe.py` : le rôle `documents` disparaît du plan. Le **cerveau** reçoit directement les passages trouvés par `connaissances.py` et la mémoire de l'équipe, au moment du plan et de la synthèse.
2. `roles.json` : rôle `documents` retiré des deux profils. `gemma4:12b` reste installé (utilisable avec `!modele gemma4:12b`).
3. Interface web : l'onglet Analyses n'affiche plus d'agent Documents.

4. **Remplaçant aussi quand un modèle n'est pas installé** (`oota_equipe.py`, fonction `modele_pour`, ligne ~215) : aujourd'hui, le champ `remplacant` de `roles.json` ne sert que si le modèle plante au chargement. S'il est absent (ex. `phi4:14b` désinstallé), c'est le secours `qwen3:8b` qui est pris, moins bon. Correction : prendre d'abord le `remplacant` (`qwen3:14b`) s'il est installé, sinon le secours. Test : `roles.json` de test avec un modèle inexistant → la note doit dire « remplacé par qwen3:14b ».

**Test :** relancer la mission « PC qui chauffe » : les documents de l'utilisateur (cas des extensions de navigateur) doivent toujours être cités, et la mission doit être plus courte (un chargement de modèle en moins).

## Étape 6 : tri des raccourcis (~15 min)
1. On **garde** dans le dossier du projet : `oOTA (super IA)`, `Équipe IA`, `Entretien maintenant`, `Banc d'essai`, `Journal des échecs`, `Rapports d'amélioration`, `Fiches apprises`.
2. On **range** dans `Anciens raccourcis\` : les 5 « Lancer Goose … », les 3 « Conseil IA … », `Configuration Goose`, `Journaux Goose`, `Modeles IA`, `Ollama (programme)`, `Android platform-tools`, `Sauvegardes automatiques`.
3. LISEZ-MOI : mettre à jour la liste des raccourcis et rappeler les préfixes (`!goose`, `!8b`, `!docs`, `!web`, `!conseil`) qui remplacent les anciens raccourcis.

## Fin : vérification générale (~30 min)
- Banc d'essai complet + tests de l'équipe, comparés aux scores de l'étape 0.
- Rapport `amelioration\rapports\ameliorations-<date>.md` : ce qui a changé, ce qui a été gagné, ce qui a échoué.
- Journal du projet (inventaire, architecture, problèmes), fiches Goose concernées, `.goosehints`, `reconstruction\`.

---

**Durée totale estimée : 7 à 8 h**, dont environ 2 h de tests avec les missions de l'équipe.
Je peux tout faire d'un coup, ou **étape par étape** avec un point d'arrêt après chacune pour que tu essaies.
