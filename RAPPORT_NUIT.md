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
