# oOTA — assistant IA 100 % local

<img src="image/logo-oota-256.png" alt="Logo oOTA" width="128">

oOTA est une assistante IA qui tourne entièrement sur un PC Windows, sans abonnement ni cloud :
**Goose** (agent qui agit sur le PC) + **Ollama** (modèles Qwen3 4b / 8b, et en option 14b, phi4, deepseek-r1, gemma4).
Elle répond aux questions, agit sur l'ordinateur (réglages, logiciels, fichiers, photos, téléphone Android),
cherche sur Internet et dans les documents, écrit et teste du code, et apprend de ses tâches réussies.
Tout ce qu'elle fait sur le PC est vérifié, et rien de ce qui existait ne se supprime sans permission.

![Aperçu du démarrage](image/apercu-demarrage.gif)

## Installer oOTA (le plus simple)

1. Télécharge **un seul fichier** : [**Installer-oOTA.cmd**](../../releases/latest/download/Installer-oOTA.cmd)
   (ou, dans la liste des fichiers ci-dessus : `Installer-oOTA.cmd` → bouton « Download raw file »).
2. **Double-clique dessus.** Si Windows affiche « Windows a protégé votre ordinateur » : *Informations complémentaires*
   → *Exécuter quand même*.
3. Laisse la fenêtre travailler (20 min à 1 h : ~20 Go de modèles d'IA à télécharger). Tout se fait tout seul :
   téléchargement d'oOTA, Python, Goose, Ollama, modèles, réglages, raccourci **oOTA** sur le Bureau.
4. Double-clique sur **oOTA** sur le Bureau et pose ta question.

Il faut Windows 10 ou 11 (64 bits), 16 Go de mémoire vive (32 conseillés), 25 Go libres, et de préférence une carte
NVIDIA de 6 Go ou plus. **Pas besoin d'être administrateur.** Détails et options : **[INSTALLATION.md](INSTALLATION.md)**.

> Tant que ce dépôt est **privé**, il faut un compte GitHub invité sur le dépôt : l'installeur installe l'outil
> officiel de GitHub (`gh`) et ouvre la connexion dans le navigateur, une seule fois.

## Mettre oOTA à jour

Dis-lui simplement : **« mets-toi à jour »** (ou `!maj`).
Elle cherche sa dernière version ici, sur GitHub, et l'installe toute seule :

1. elle sauvegarde la version actuelle (`sauvegardes\avant-mise-a-jour-<date>`), ses fiches et la configuration de Goose ;
2. elle copie les nouveaux fichiers (tes conversations, ta mémoire et tes données restent sur ton PC, intactes) ;
3. elle installe ce qui manque (nouveaux modèles, réglages, fiches) ;
4. elle lance ses tests : si la nouvelle version casse quelque chose qui marchait, **elle revient toute seule à l'ancienne** ;
5. elle redémarre avec la nouvelle version et dit ce qui a changé.

**« es-tu à jour ? »** vérifie seulement, sans rien installer. Relancer `Installer-oOTA.cmd` fait aussi la mise à jour.

## Installation manuelle (pour les développeurs)

```powershell
# après avoir récupéré le dépôt (git clone ou « Code → Download ZIP »)
powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1 -Essai   # voir ce qui sera fait, sans rien installer
powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1          # installer
```

## Contenu du dépôt

| Élément | Rôle |
|---|---|
| `Installer-oOTA.cmd` | **installeur en un clic** : télécharge oOTA depuis GitHub et lance `installer.ps1` |
| `installer.ps1`, `INSTALLATION.md` | installation (et réinstallation pendant une mise à jour) : logiciels vérifiés, réglages, modèles |
| `outils/mettre-a-jour.ps1` | mise à jour depuis GitHub (« mets-toi à jour ») avec sauvegarde, tests et retour en arrière |
| `assistant.ps1`, `lancer.ps1` | point d'entrée d'oOTA (tri des demandes, préfixes `!goose`, `!8b`, `!docs`, `!web`, `!conseil`, `!expert`) |
| `conseil.ps1` | débat entre plusieurs IA |
| `experts.json`, `outils.json` | experts et outils sûrs qu'oOTA lance elle-même |
| `oota_identite.md` | identité et règles d'oOTA |
| `equipe/` | outils de vérification et mémoire : bac à sable du code Python, testeur de pages web, mémoire du profil |
| `amelioration/` | banc d'essai, juge, journal des échecs, sauvegarde |
| `outils/` | carte de la machine, recherche sur le PC, permissions, corbeille, auto-évolution |
| `tests/` | tests de non-régression (~450 tests sans IA, ~2 min : `tests\lancer-tests.ps1`) |
| `reconstruction/` | tout pour réinstaller : config Goose, fiches de procédure (skills), Modelfile |
| `voix/` | écoute et parole hors ligne |
| `image/` | logos et animation |
| `LISEZ-MOI.md` | fiche récapitulative (raccourcis, commandes) |
| `JOURNAL_DU_PROJET.md` | historique complet et guide de reconstruction |

## Ce qui n'est pas dans le dépôt

Les données personnelles et traces d'utilisation restent sur le PC :
mémoire, conversations, rapports, carte de la machine, profil utilisateur, sauvegardes.

Cette copie est anonymisée : dans les chemins, `<utilisateur>` remplace le nom du compte Windows
(par exemple `C:\Users\<utilisateur>\.ollama`). L'installation le remplace toute seule par le bon chemin.
