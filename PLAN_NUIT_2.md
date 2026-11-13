# Plan de la nuit du 12 au 13/11/2026 : tester tout oOTA et corriger

Écrit par Claude Code le 12/11/2026 vers 22 h 30, à la demande de l'utilisateur :
« passer toute la nuit à faire énormément de tests, lancer tous les tests, corriger chaque erreur ou mauvais
fonctionnement. À la fin du mois, il faut une IA optimisée mais surtout fonctionnelle sur mon ordinateur,
un assistant qui peut m'assister dans toutes les tâches. » On commence quand l'autre session Claude a fini.

## Règles (l'utilisateur dort, il ne peut pas valider)
1. **Ne rien modifier sur le PC** : pas d'installation, de suppression, de réglage Windows, de registre, de service ni de tâche planifiée. Lecture seulement.
2. Les tests d'oOTA passent par `assistant.ps1 -Simuler` (aucune action réelle) et `OOTA_SANS_TABLEAU=1`, avec un fichier de conversation de test (`OOTA_CONVERSATION`). Ils ne touchent jamais à `memoire_conversation.json`.
3. **Avant chaque changement** : copie `.bak-nuit2` du fichier, rangée dans `sauvegardes\` (jamais à la racine, règle de l'autre session). **Après** : `banc-essai.ps1 -Aiguillage -Outils`. Si un score baisse, on remet la copie et on note l'échec.
4. **Ne pas toucher** à `oota_identite.md`, « mon capitaine », au prénom, à l'équipe allégée, à Git ni à GitHub. On ne revient pas sur ce que l'utilisateur a décidé ce soir : 8B pour les vraies questions, 4B pour les questions hyper simples, juge seulement pour le 4B, Débrouillarde de l'autre session.
5. **Ollama est partagé** : un seul gros test à la fois. Si Ollama reste sur « Stopping… » plus de 2 min, on le redémarre (c'est ce qui l'a débloqué à 20 h 10).
6. Jamais de mot de passe, de clé ni d'adresse mail dans une fiche ou un rapport.
7. Respecter `CLAUDE.md` : fiches Goose, index `.goosehints`, journal (section 9), copie `reconstruction\`.
8. Dans le doute, ne pas agir : noter la question dans le rapport.

9. **À ne pas défaire** (chantier de l'autre session, PLAN_DEBROUILLARDE.md) : Besoin-Info, `$reBaisseLesBras`, « approfondis », la conversation chargée et sauvée par `-Question` quand `OOTA_CONVERSATION` est défini, la règle git/GitHub de Trier-Rapide. llama2:13b a été supprimé avec l'accord de l'utilisateur (la critique de l'équipe = gemma4:12b) : ne pas le remettre.

## Tâches, dans l'ordre
- [ ] **A. Tous les bancs existants**, avant tout changement (scores de départ) : `banc-essai.ps1` complet (aiguillage, outils, Goose en lecture seule), `juge-banc.ps1`, `comparer-modeles.ps1`, `journal-echecs.ps1`.
- [ ] **B. Nouveau banc des réponses** (`amelioration\banc-reponses.ps1` + `.json`) : environ 60 vraies questions, avec les mots attendus et le temps de réponse. Familles : culture, questions pratiques, calculs, définitions, questions sur l'utilisateur, sur oOTA, compliments, bavardage, demandes d'ouverture ou de recherche sur le PC (en simulation), code, rédaction, phrases avec des fautes, actualité.
- [ ] **C. Scénarios de conversation** en plusieurs tours (mémoire après relance, « continue », « de quoi on parlait ? », suite d'une action, « approfondis »).
- [ ] **D. Corriger** chaque échec qui se corrige sans risque, puis relancer les bancs touchés. Noter le reste.
- [ ] **E. Les échecs réels** de `amelioration\donnees\oota-reponses.jsonl` (`juge-refus`, `simple-vers-goose`, `erreur`, réponses étranges) : les corriger et en faire des cas de banc.
- [ ] **G. Aider oOTA à finir SA tâche** (demande de l'utilisateur, 12/11 vers 22 h 45), seulement quand A à E sont finis :
  1. Relire ses dernières conversations (`memoire_conversation.json`, `amelioration\donnees\oota-reponses.jsonl`, sessions Goose `oota_*`) pour retrouver la tâche que l'utilisateur lui a donnée et ce qui reste à faire.
  2. **Claude Code ne fait JAMAIS le travail à sa place** : il n'écrit ni le code, ni le fichier, ni le résultat. Il demande à oOTA de faire l'étape suivante (`assistant.ps1 -Question "…"`, en vrai, avec un fichier de conversation à part : `OOTA_CONVERSATION=%TEMP%\oota_nuit_tache.json`).
  3. Si oOTA réussit l'étape, on passe à la suivante. Si elle se trompe, Claude Code trouve **pourquoi** dans oOTA (aiguillage, consigne, fiche Goose, outil, juge…), corrige cette cause pour qu'elle ne refasse plus l'erreur, relance `banc-essai.ps1 -Aiguillage -Outils`, puis lui redemande la même étape.
  4. On continue ainsi jusqu'à la fin de son projet. Chaque erreur corrigée devient un cas de banc, et une fiche si la procédure est réutilisable.
  5. Garde-fous : rien qui installe, supprime ou règle Windows (règle 1). Si l'étape en a besoin, on s'arrête et on la note pour l'utilisateur. Si la même étape rate encore après 3 corrections, on la note et on passe à la suite.
- [ ] **F. Rapport** : `RAPPORT_NUIT.md` (nouvelle section en haut), scores avant et après, ce qui a été annulé, décisions qui attendent l'utilisateur. Journal + copie `reconstruction\`.

## Avancement
- [x] A. Scores de départ (22 h 22 à 23 h 06) : aiguillage 78/78, outils 23/23, Goose 11/14, juge 61/62, réponses 54/59.
- [x] B. Banc des réponses créé (59 puis 63 questions) : 54/59 → **63/63**.
- [x] C. Banc des conversations créé (6 scénarios) : 5/6 → **6/6**.
- [x] D. Corrections : heures, matériel, questions de cours, incompréhensible, questions de suite sur Internet, « je voulais dire », vouvoiement (juge), Goose et ses fiches (`.goosehints`), libellé. Aiguillage 89/89.
- [x] E. Échecs réels : promesse vide de 22 h 05 (`$rePromesseVide`), « tu peut oi ».
- [x] G. Tâche de l'utilisateur : **serpent fini à 7 h 11** (essai 7), `oota_jeu_serpent_20261113_0644.html` : 5 vies, pause, score, meilleur score, vitesse. Essais 1 à 4 (tout réécrire) ratés ; essais 5 à 7 par petites modifications (idée de l'utilisateur).
- [x] F. Rapport : `RAPPORT_NUIT.md` (section du 12 au 13/11).
