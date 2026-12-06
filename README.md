# oOTA — assistant IA 100 % local

<img src="image/logo-oota-256.png" alt="Logo oOTA" width="128">

oOTA est une assistante IA qui tourne entièrement sur un PC Windows, sans abonnement ni cloud :
**Goose** (agent qui agit sur le PC) + **Ollama** (modèles Qwen3 4b / 8b, et en option 14b, phi4, deepseek-r1, gemma4).
Elle répond aux questions, agit sur l'ordinateur (réglages, logiciels, fichiers, photos, téléphone Android),
cherche sur Internet et dans les documents, écrit et teste du code, et apprend de ses tâches réussies.
Elle lit aussi le texte des images et des PDF scannés (reconnaissance de texte de Windows), corrige un texte en quelques secondes
(« corrige-moi ça : … »), retient tes habitudes pour aller plus vite, et rejoue chaque nuit tes vraies demandes pour repérer
toute seule une régression.
Tout ce qu'elle fait sur le PC est vérifié, et rien de ce qui existait ne se supprime sans permission.

> ⚠️ **oOTA n'est pas un logiciel parfait.** C'est un projet personnel, en construction : il reste des
> bugs, des limites et des choses à améliorer. **Toute amélioration est la bienvenue** — idée, correction,
> test, documentation. N'hésitez pas à ouvrir une *issue* ou une *pull request* (voir [Contribuer](#contribuer)).

**Des IA plus libres** : quand ils sont installés, oOTA utilise des modèles passés par
[Heretic](https://github.com/p-e-w/heretic), un outil qui retire les refus d'un modèle en le changeant le moins possible.
Le 4B refuse ainsi 3 % des demandes du test au lieu de 99 %. Le 8B (`qwen3-8b-libre`, réponses courantes et recherches sur
Internet) refuse 10 % des demandes au lieu de 100 %. Elle peut aller beaucoup plus loin, surtout dans ses
recherches sur Internet et pour le savoir-faire pratique. Elle ne répond plus « je ne peux pas » à une demande légitime.

`!libre <demande>` fait répondre directement le modèle libre. Une réponse qui refuse ou qui esquive est redonnée au
modèle libre. Sans ces modèles, oOTA garde les modèles d'origine. Pour les fabriquer, voir
[INSTALLATION.md](INSTALLATION.md#modèles-libres-heretic-facultatif) et le dossier `heretic-outils/`.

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
| `modules/` | parties d'oOTA : aiguillage, juge, Goose, dossier de demande, habitudes, correcteur rapide… |
| `experts.json`, `outils.json` | experts et outils sûrs qu'oOTA lance elle-même |
| `oota_identite.md` | identité et règles d'oOTA |
| `equipe/` | outils de vérification et mémoire : bac à sable du code Python, testeur de pages web, mémoire du profil |
| `amelioration/` | outils de mesure (ne tournent pas dans oOTA) : bancs, bilan du soir, rejeu de nuit, journal des échecs, sauvegarde |
| `donnees/` | (local, pas sur GitHub) les deux journaux qu'oOTA écrit en marche : `parcours.jsonl` et `oota-reponses.jsonl` |
| `outils/` | carte de la machine, recherche sur le PC, permissions, corbeille, auto-évolution |
| `tests/` | tests de non-régression (~1 400 tests sans IA, dont un faux Goose qui rejoue des sessions ; `tests\lancer-tests.ps1`) |
| `heretic-outils/` | scripts pour fabriquer les modèles libres avec Heretic (lancement de nuit, choix du meilleur essai, conversion pour Ollama) et leurs Modelfiles |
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

## Licence

oOTA est un logiciel libre sous **GNU General Public License v3.0** (voir le fichier [LICENSE](LICENSE)).
Vous pouvez l'utiliser, l'étudier, le modifier et le redistribuer. En contrepartie, toute version
modifiée que vous distribuez doit elle aussi rester libre sous la même licence (GPLv3) : les
améliorations profitent à tout le monde.

## Contribuer

Les améliorations sont bienvenues.

- **Une idée, un bug, une question ?** Ouvrez une *issue* sur GitHub (onglet « Issues »).
- **Une amélioration de code ?** *Forkez* le dépôt, créez une branche, puis ouvrez une *pull request* :
  elle sera relue avant d'être intégrée. Rien n'est fusionné sans relecture.
- Avant de proposer du code, lancez les tests de non-régression : `tests\lancer-tests.ps1` doit afficher
  « TOUT PASSE » (environ 2 minutes, sans IA).
- Gardez le projet exempt de données personnelles : aucun chemin de compte réel, nom, e-mail ou clé
  dans une contribution.
