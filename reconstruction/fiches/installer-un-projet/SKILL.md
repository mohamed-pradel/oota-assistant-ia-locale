---
name: installer-un-projet
description: Installer et faire marcher un projet de code (site Symfony/PHP, Node, outil Python en ligne de commande, outil d'IA avec PyTorch) puis vérifier qu'il marche (« installe OOTA-V2 », « installe heretic », « lance le projet »).
---

# Installer un projet et le faire marcher

L'utilisateur t'a confié toute l'installation : fais toutes les étapes toi-même, sans lui demander « je continue ? » entre deux étapes.
Demande-lui seulement un mot de passe ou un choix personnel.

## Étape 1 — Repérage (une seule commande)
Si ton message contient déjà le repérage (« Repérage du projet déjà fait » ou « oOTA a déjà fait le repérage »), saute cette étape : ta mémoire est petite, et refaire le repérage la remplit avant que tu aies avancé.
Un projet déjà installé à relancer (« lance mon site ») : le repérage dit ce qui n'est pas lancé (base, serveur) ; fais seulement l'étape 3 pour ces lignes, puis l'étape 5.
Dépôt GitHub (nom seul ou compte/nom) :
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\inspecter-projet.ps1" -Depot "NOM-DU-DEPOT"
```
Dossier déjà sur le PC : remplace `-Depot "…"` par `-Dossier "C:\chemin\du\projet"`.
Le script affiche : PROJET (le dossier où travailler), TYPE, BESOIN, DÉJÀ INSTALLÉ, MANQUE, CONFIGURATION (état réel), ÉTAPES, LANCEMENT.
Relance-le seulement pour vérifier un changement (après avoir réglé une ligne de MANQUE ou de CONFIGURATION).

## Étape 2 — Si l'utilisateur demande seulement si c'est possible
« tu serais capable… ? », « c'est possible de… ? » : réponds avec le repérage (oui ou non, ce qui est là, ce qui MANQUE), puis demande « je lance l'installation ? ». N'installe rien.

## Étape 3 — Régler ce qui MANQUE et la CONFIGURATION
- Un logiciel (Symfony CLI, MariaDB, Node…) : fiche `installer-logiciel-verifie`. Un logiciel installé n'est pas forcément lancé : la ligne CONFIGURATION dit s'il tourne (service, port).
  Un serveur (base de données…) sans service Windows : lance toi-même son « programme serveur » (ligne CONFIGURATION) avec l'outil `pc__lancer_en_fond` (programme et arguments séparés : pas de problème de guillemets). L'outil dit s'il tourne et quel port il écoute ; s'il s'est arrêté, la raison est dans sa sortie. Ses options (fichier de réglages, dossier des données) se lisent dans son aide (`--help`) ou se cherchent sur Internet. Créer un service Windows demande les droits administrateur, que tu n'as pas.
  Si CONFIGURATION donne un « dossier des données modifiable par toi », garde ce dossier : il contient déjà les tables du serveur. Un dossier de données neuf est vide : le serveur s'arrête (« Table 'mysql.…' doesn't exist ») tant qu'il n'a pas été préparé par l'outil d'installation du serveur.
- Une extension PHP (intl, gd…) : outil `pc__php_extensions` (activer = `intl,gd,fileinfo`). Il gère seul le `php.ini` protégé (sans droits administrateur), vérifie avec `php -m`, et dit quels serveurs PHP relancer. N'écris pas de `php.ini` à la main.
- La connexion à la base : suis le README (souvent un fichier `.env.local` à créer dans le dossier du projet).

## Étape 4 — Installer le projet
Travaille toujours dans le dossier PROJET, jamais dans le dossier d'oOTA (`Desktop\All projects\Assistant oOTA`) :
```powershell
Set-Location "C:\Users\<utilisateur>\Projets\NOM"; composer install --no-interaction
```
Une étape longue (plus de 1 min) : en arrière-plan avec un .log, puis `Start-Sleep 30; Get-Content <log> -Tail 15`.
Un projet s'installe une seule fois, dans le dossier PROJET du repérage (il reprend une copie déjà présente) : une deuxième copie ou un deuxième environnement ailleurs embrouille la suite.

### Projet Python (outil en ligne de commande, outil d'IA)
Suis les ÉTAPES du repérage dans l'ordre : elles installent tout dans le `.venv` du projet, parce que le Python de l'utilisateur sert à d'autres programmes. Pas : `pip install --user …`. Mais : `.venv\Scripts\python -m pip install -e .`
PyTorch s'installe AVANT le reste, avec l'index de la carte graphique donné par le repérage ; puis la commande de vérification doit afficher `True`. Un avertissement dans une sortie (« No GPU detected », « CUDA not available ») veut dire que la carte n'est pas utilisée : corrige-le avant de continuer.
La taille d'un modèle à charger se choisit avec la ligne « carte graphique » du repérage. Pas : un 7B en bf16 sur 6 Go. Mais : un modèle d'environ 4B, en 4 bits.

## Étape 5 — Lancer et vérifier
Regarde d'abord la ligne TYPE. Un « programme en ligne de commande » n'est pas un site : il n'a ni adresse ni port, inutile de chercher `127.0.0.1:8000`. Lance la commande de la ligne LANCEMENT (`--help`), lis son aide et les exemples du README, puis lance-le comme ils le montrent. La preuve qu'il marche est sa propre sortie, sans erreur.
Pour un site : lance le serveur web avec l'outil `pc__lancer_en_fond` : la commande de la ligne LANCEMENT du repérage (PHP : programme `php`, arguments `-S 127.0.0.1:8000 -t public "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\routeur-php.php"` ; ce routeur sert les vrais fichiers et passe le reste à l'application : sans lui, le CSS et le JS de Symfony répondent 404 et le site s'affiche sans style), dossier = le dossier PROJET. Puis vérifie la page avec l'outil `pc__tester_page` (adresse `http://127.0.0.1:8000`, dossier = le dossier PROJET).
Le site marche seulement si l'outil dit « CODE HTTP : 200 » ET « RESSOURCES : … toutes OK » (sinon il s'affiche sans style) : ouvre-le alors avec `Start-Process http://127.0.0.1:8000`. Une erreur 500 : l'outil affiche le MESSAGE D'ERREUR exact de la page (Invoke-WebRequest le cache) ; c'est lui qui dit quoi corriger.

## Quand une commande échoue
Lis le message d'erreur mot à mot. S'il n'est pas clair, cherche-le tel quel sur Internet (`internet__recherche_internet`), puis relance le repérage.
Pas : « could not find driver » → installer un autre serveur de base. Mais : chercher ce que dit ce message, regarder la ligne CONFIGURATION.
La même commande qui a échoué échouera encore : avant de la relancer, change quelque chose (méthode, chemin entre guillemets, réglage).

## Compte rendu
Ce qui marche (avec la preuve : code 200, `php -m`…), l'adresse du site, et ce qui bloque encore avec le message exact.
Une cause se dit seulement si une commande l'a montrée ; sinon, dis que tu ne l'as pas vue. Pas : « il manquait une extension » sans l'avoir vu. Mais : « le style répondait 404 (pc__tester_page) ; relancé avec le routeur, tout répond 200 ».
Ne dis « c'est prêt » qu'après le code 200.

## Pièges
- Les fichiers du dépôt (`composer.json`, `.env`, `templates\…`, `config\…`) appartiennent au projet : ne les modifie pas, tes réglages vont dans `.env.local`. Une erreur d'installation vient de l'environnement (extension, réglage, logiciel), pas du code. Pas : remplacer `locale='fr'` par `'en'` pour faire taire « install the intl extension ». Mais : activer `intl`. `git -C "<PROJET>" status` montre ce que tu as changé ; un fichier du dépôt abîmé ou vidé se remet comme à l'origine avec `git -C "<PROJET>" restore <fichier>` (pas besoin d'Internet).
- Une commande qui marche se lance directement : pas de script d'essai (`install2.ps1`, `install_fixed.ps1`…) dans le dossier du projet, parce qu'il s'y mélange avec le dépôt. Tes fichiers de travail (réglages d'un serveur) vont dans un dossier à toi, et les essais ratés se suppriment.
- Ne mets jamais un mot de passe dans un fichier sans que l'utilisateur te le donne ; `root` sans mot de passe est le réglage local habituel de MariaDB.
- Pour seulement REGARDER les dépôts (liste, commits) : fiche `github-mes-depots`.
