---
name: site-local
description: Lancer, relancer, arrêter un site web local déjà installé (projet du dossier Projets, comme oOTA-v2) ou vérifier s'il marche (« lance mon site », « relance-le », « mon site marche ? »).
---

# Site local : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\site-local.ps1`
Il lance la base de données si le site en a besoin, puis le serveur, teste la page ET ses ressources, et ouvre le navigateur. N'écris pas tes propres commandes `php -S` ou `Start-Process`.

## Étape 1 — Lancer (ou relancer)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\site-local.ps1" lancer oota-v2
```

## Autres actions
- Savoir s'il marche (ne change rien) : `... site-local.ps1 etat oota-v2`
- L'arrêter : `... site-local.ps1 arreter oota-v2`

## Lire le résultat
- `LANCÉ ET VÉRIFIÉ` ou `DÉJÀ EN MARCHE` : donne l'adresse http://127.0.0.1:8000 à l'utilisateur.
- `ÉTAT : MARCHE / ARRÊTÉ / CASSÉ / NE RÉPOND PAS` : dis-le tel quel.
- `ÉCHEC` avec un MESSAGE D'ERREUR : la cause est écrite dans ce message et dans le JOURNAL. Pour réparer, suis la fiche installer-un-projet.
- `projet introuvable` : la liste des projets présents est donnée ; demande lequel.

## Pièges
- Installer un projet neuf ou le réparer : ce n'est pas cet outil (fiche installer-un-projet).
- Un site d'Internet (adresse en .com, .fr…) n'est pas un site local.
