# Rapport de la nuit du 12 au 13/11/2026

Écrit par Claude Code (plan : `PLAN_NUIT_2.md`). Le PC n'a pas été modifié : rien d'installé, de supprimé ni de réglé. Les tests d'oOTA se sont faits en simulation, avec un fichier de conversation à part : ta vraie mémoire de conversation n'a pas été touchée. Avant chaque changement, une copie est rangée dans `sauvegardes\` (`*.bak-nuit2…`).

## Les scores

| Banc | Avant (22 h 22) | Après |
|---|---|---|
| Aiguillage d'oOTA | 78/78 | **89/89** (11 cas ajoutés) |
| Outils d'oOTA (simulés) | 23/23 | **23/23** |
| Réponses (nouveau banc : 63 vraies questions) | 54/59 | **63/63** |
| Conversations en plusieurs tours (nouveau banc : 6 scénarios) | 5/6 | **6/6** |
| Goose (lecture seule) | 11/14 | page web et jeux corrigés ; « processeur » rate encore parfois au 1er tour |
| Juge | 61/62 | 61/62 (le raté : 300 000 km/h pour la vitesse de la lumière, non corrigé) |

Nouveaux bancs : `amelioration\banc-reponses.ps1` et `amelioration\banc-conversations.ps1`.

## Ce qui a été corrigé
- **Les heures** : « je pars à 8 h 40, le trajet dure 2 h 35, j'arrive à quelle heure ? » est calculé sans IA (avec « le lendemain » si besoin).
- **Ton matériel** (RAM, processeur, carte graphique) : mesuré directement, en 1 s, au lieu de le deviner.
- **Les questions de cours** (« différence entre RAM et disque ») ne partent plus mesurer le PC.
- **Les messages incompréhensibles** (« tu peut oi ») : oOTA dit qu'elle n'a pas compris et te demande de reformuler, au lieu d'inventer.
- **Les questions de suite** (« et combien d'habitants elle a ? ») sont réécrites avant la recherche Internet.
- **« Je voulais dire… », « en fait… »** : retirés avant le tri.
- **Le vouvoiement** est refusé par le juge.
- **Goose** confondait ses fiches avec des outils : `.goosehints` lui explique maintenant comment les lire.
- **La promesse vide** de 22 h 05 (« je vais aller jeter un œil, je reviens », puis rien) : oOTA passe à l'action, et lit elle-même les fichiers que tu lui cites.

## Ta tâche : oOTA améliore son serpent elle-même (tâche G)
Règle suivie : Claude Code n'a écrit aucune ligne du jeu. Il a demandé à oOTA, regardé le résultat et corrigé oOTA quand elle se trompait.
- **Essai 1** (0 h 44) : jeu avec 5 vies, score, vitesse qui augmente. Défaut : une touche qui n'est pas une flèche fait perdre une vie. Pas de pause ni de meilleur score. → testeur de pages amélioré, 2 leçons ajoutées à la fiche `creer-page-web`.
- **Essai 2** (2 h 25, 98 min) : raté, jeu cassé. 3 causes trouvées et corrigées dans oOTA : elle avait lu les mauvais fichiers (des fichiers jQuery de ton programme d'arabe, à cause du mot « touche » dans « retouche ») ; le testeur ne voyait pas les écouteurs qui s'accumulent ni une fonction jamais écrite ; la correction réécrivait tout le jeu et perdait les vies.
- **Essais 3 à 7** : **réussi à l'essai 7 (7 h 11).**
  - Essais 3 et 4 : réussis au test, mais en rejouant le jeu, il restait des erreurs (vies qui ne baissent pas, caractères chinois dans le code…). Le testeur a appris à jouer des parties entières.
  - **Ta remarque de 5 h 45 a tout changé** : oOTA ne réécrit plus tout, elle corrige seulement les erreurs (blocs AVANT / APRÈS qu'elle applique elle-même). Essais 5 à 7 : 21 à 30 min au lieu de 64 à 98.
  - Erreur de ma part : à l'essai 6, mon testeur prenait « Vie perdue » pour « Game Over » et a fait perdre 3 corrections à oOTA. Corrigé.
  - Le jeu final, `oota_jeu_serpent_20261113_0644.html` sur le Bureau (mis à jour en place, ancienne version dans `sauvegardes\pages\`) : 5 vies, pause (Espace ou Échap), score, meilleur score gardé, vitesse qui augmente, rien ne bouge avant une flèche.
  - Petit détail restant : après une vie perdue, le serpent mort reste affiché jusqu'à la flèche suivante.
  - Tes consignes sont notées à la racine du projet : `CONSIGNES.md` (+ `CLAUDE.md` qui demande de les lire à chaque session).

## Ce qui attend ta décision
1. **Ton matériel est mesuré par oOTA** au lieu d'une enquête de Goose (plus rapide et plus juste). Décidé sans toi : dis-moi si ça te va.
2. **Le 8B est lent** (environ 10 tokens/s, il ne tient pas en entier dans la carte de 6 Go). Piste : une version plus compressée du même modèle. C'est une installation, donc à toi de décider.
3. **L'expert code (phi4:14b) met 25 à 35 min** quand il doit lire plusieurs fichiers (environ 10 000 tokens). Pistes : lui donner moins de fichiers, ou prendre un modèle plus petit pour les corrections. À décider.
4. **La météo** met jusqu'à 3 min. **« gimp »** tout seul part chez l'expert 14B au lieu d'ouvrir GIMP. Non corrigés cette nuit.

---
# Rapport de la nuit du 11 au 12/11/2026

Écrit par Claude Code, à la fin du travail de nuit (de 22 h 45 à 23 h 50).
Le PC n'a pas été modifié : il a seulement été lu, et la calculatrice a été ouverte puis refermée une fois, comme prévu par le plan. Goose n'a jamais été lancé, et la fenêtre Oui/Non du garde-fou ne s'est jamais ouverte.

## Les scores

| Banc | Avant | Après |
|---|---|---|
| Aiguillage d'oOTA | 65/65 | **76/76** (11 cas ajoutés) |
| Outils d'oOTA (simulés) | 17/17 | **23/23** (6 cas ajoutés) |
| Juge (nouveau banc, 51 cas) | 46/51 (5 erreurs de calcul non vues) | **51/51** (aucun faux refus) |
| Code Luhn (phi4) | 2/5 tests, même code renvoyé 3 fois | 5/5 au 3e essai (tests revérifiés) |

## Ce qui a été fait

### A. oOTA connaît ton ordinateur
- **La carte du PC** (`outils\carte-machine.ps1`, 25 s, lecture seule) écrit `connaissances\carte_machine.md`. Elle contient ton matériel, Windows, tes 88 programmes (avec la commande pour les ouvrir et leur catégorie : retouche photo, vidéo, jeux…), 189 applis du menu Démarrer, 180 raccourcis, 96 pages de Paramètres, les panneaux (gestionnaire des tâches…), tes dossiers et leur taille, les programmes au démarrage, l'imprimante, le réseau et les applications par défaut. Elle ne contient aucun mot de passe, aucun mail et aucun contenu de fichier.
- **Le chercheur** (`outils\trouver-sur-pc.ps1`) trouve n'importe quoi dans la carte, même sans accents (« ouvre les réglages du son », « retoucher des photos »…), et peut l'ouvrir. Il a trouvé juste 14 fois sur 14.
- **oOTA le fait lui-même** avec 2 nouveaux outils :
  - « ouvre la calculatrice », « lance VLC », « ouvre mes téléchargements » → `ouvrir_sur_pc` ;
  - « quels logiciels j'ai pour retoucher des photos ? » → `chercher_sur_pc`. Réponse réelle : « GIMP et Krita sont tes meilleurs choix ».
- **2 fiches pour Goose** : `connaitre-ma-machine` et `ouvrir-programme-ou-parametre`.
- **Bug corrigé** : « ouvre les paramètres Bluetooth » lisait seulement l'état du Bluetooth au lieu d'ouvrir la page.

### B. Vérification des réflexes d'hier
- **Le code** : phi4 écrit bien ses tests et oOTA les lance, mais la correction ne marchait pas, car phi4 renvoyait le même code. Désormais, oOTA s'en aperçoit et le lui dit. Si l'expert ne progresse pas, qwen3:14b fait la dernière correction (escalade automatique). Les accents du compte rendu du test sont aussi réparés.
- **Le juge** : il acceptait les calculs faux (« 14 h + 2 h 30 = 17 h », « 300 000 km/h » pour la lumière). Il refait maintenant le calcul et vérifie l'unité : 51/51.
- **Plus rapide** : le juge faisait recharger le modèle 2 fois par question. Ça faisait environ **9 secondes perdues** à chaque réponse directe, et c'est corrigé.

### C. Les échecs passés
- Les vieux échecs (adresse IP, « à quoi tu sers ») étaient déjà réglés depuis hier soir : c'est vérifié.
- Le journal des échecs comptait les essais du banc comme de vraies questions : c'est corrigé.
- Goose tapait parfois des commandes Linux (`cd /home/user`) : une règle a été ajoutée.

### D. Idées de la liste
- Faites : n°5 (déjà en place, vérifiée), n°14 (une page web ne peut pas donner d'ordres à oOTA), n°19 (pas de rechargement du modèle).
- En partie : n°18 et n°20.

## Ce qui a échoué ou a été annulé
- Rien n'a dû être annulé : aucun score n'a baissé.
- Le premier lancement de la carte a bloqué plus de 10 min, à cause d'un piège de PowerShell qui fouillait tout ton Bureau. C'est corrigé : elle prend maintenant 25 s.
- J'ai cassé une ligne de `bac_a_sable.py` pendant 1 minute (erreur de syntaxe), puis je l'ai réparée et revérifiée. Aucun test de l'équipe n'a tourné pendant ce temps.
- **Pas vérifié en vrai** : l'escalade vers qwen3:14b quand phi4 ne progresse pas. Au 3e essai, phi4 a réussi du premier coup.

## Décisions qui t'attendent (à cocher)
- [x] **Mise en veille** : décidé le 12/11/2026, l'utilisateur garde « jamais » sur secteur (`powercfg /change standby-timeout-ac 0`, vérifié). Sur batterie : 10 min.
- [x] **Ouvrir sans demander** : validé par l'utilisateur le 12/11/2026 (oOTA ouvre sans demander).
- [x] **Wi-Fi et IP dans la carte** : validé le 12/11/2026, l'utilisateur garde ces deux lignes.
- [x] **Libérer la carte graphique après un expert 14B** (idée n°20) : choisi le 12/11/2026 → oOTA décharge le 14B juste après sa réponse (`keep_alive = 0`). Bancs après le changement : 76/76 et 23/23.
- [x] (abandonné par l'utilisateur le 12/11/2026) **Mettre la carte à jour chaque semaine** : elle se refait déjà toute seule si elle a plus de 7 jours, au moment où on s'en sert. Une tâche planifiée Windows serait plus propre, mais c'est à toi de la créer (Claude Code n'en a pas le droit).
- [x] (abandonné par l'utilisateur le 12/11/2026, catégories gardées telles quelles) **Catégories de logiciels** : elles sont devinées d'après le nom. Regarde la ligne « CATÉGORIE » de `connaissances\carte_machine.md` et dis-moi si un logiciel est mal rangé.

## Fichiers modifiés (une copie .bak-nuit existe pour chacun)
`assistant.ps1`, `outils.json`, `amelioration\banc-essai.json`, `amelioration\sauvegarde.ps1`, `amelioration\journal-echecs.ps1`, `equipe\bac_a_sable.py`, `IDEES_AMELIORATIONS.md`, `.goosehints` (copie `.bak-20261112`), fiche `enqueter-sur-le-pc`.
Nouveaux : `outils\carte-machine.ps1`, `outils\trouver-sur-pc.ps1`, `connaissances\carte_machine.md/.json`, `amelioration\juge-banc.ps1`, `amelioration\juge-jeu.json`, fiches `connaitre-ma-machine` et `ouvrir-programme-ou-parametre`.
Tout est détaillé dans `JOURNAL_DU_PROJET.md` (2 entrées de la nuit, problèmes n°46 à 50).
