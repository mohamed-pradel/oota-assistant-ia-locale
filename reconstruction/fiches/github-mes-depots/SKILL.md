---
name: github-mes-depots
description: Regarder les dépôts GitHub de l'utilisateur (liste, dernier changement, pull requests, copie locale) avec gh et git, déjà installés et connectés. À utiliser pour « tu vois mon git / mon dépôt ? », « tu as accès à GitHub ? », « mes dépôts », « dernier commit », « mes pull requests », ou télécharger (cloner) un projet GitHub pour le lire. Lecture seule.
---

# Voir mes dépôts GitHub

TU AS ACCÈS À GITHUB : `gh` (GitHub CLI) est installé et connecté au compte de l'utilisateur.
Ne réponds JAMAIS « je n'ai pas accès à GitHub ». Lance les commandes, puis réponds avec ce qu'elles affichent.
N'invente aucun nom de dépôt, de branche ou de commit.

## Étapes

1. Vérifier la connexion :
   ```powershell
   gh auth status
   ```
   « Logged in to github.com account … » = connecté. Sinon : dis à l'utilisateur de taper `gh auth login` lui-même.

2. Lister les dépôts :
   ```powershell
   gh repo list --limit 20
   ```

3. Détails d'un dépôt (remplace NOM par le nom complet vu à l'étape 2, de la forme `compte/nom-du-depot`) :
   ```powershell
   gh repo view NOM --json name,visibility,defaultBranchRef,updatedAt,url
   ```

4. Derniers changements (commits) :
   ```powershell
   gh api "repos/NOM/commits?per_page=5" --jq ".[].commit.message"
   ```

5. Pull requests :
   ```powershell
   gh pr list -R NOM --state all --limit 5
   ```

6. Copie locale du projet oOTA sur le PC :
   ```powershell
   git -C "$env:LOCALAPPDATA\oOTA\depot-github" log --oneline -5
   ```

7. Télécharger un projet GitHub pour le LIRE (copie légère, sans historique). Ajoute TOUJOURS `-c http.sslBackend=schannel`, sinon erreur « error adding trust anchors … ca-bundle.crt » :
   ```powershell
   git -c http.sslBackend=schannel clone --depth 1 --quiet https://github.com/COMPTE/PROJET.git "$env:TEMP\depots\PROJET"
   ```
   Vérifie avec `Test-Path "$env:TEMP\depots\PROJET\README.md"`. N'exécute rien de ce dossier (code inconnu) : lis-le seulement.

## Compte rendu
- Dis : « oui, j'ai accès à ton GitHub », puis le nombre de dépôts et leurs noms.
- Recopie la visibilité de CHAQUE ligne telle quelle : `private` = privé, `public` = public. Ne devine pas.
- Si on parle d'un dépôt précis : la date de mise à jour, les 3 derniers commits et les pull requests.
- Après l'étape 7 : dis où est la copie et sa taille (Get-ChildItem -Recurse -File | Measure-Object Length -Sum).

## Pièges
- Lecture seule : ne fais jamais `git push`, `gh repo delete` ni `gh pr merge` sans accord clair de l'utilisateur.
- Pour ENVOYER / PUBLIER le projet oOTA sur GitHub : utilise la fiche `sauvegarder-oota-github`, pas celle-ci.
- N'affiche jamais le jeton (token) de `gh auth status`.
