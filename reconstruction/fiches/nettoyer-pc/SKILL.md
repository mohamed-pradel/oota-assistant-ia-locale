---
name: nettoyer-pc
description: Nettoyer le PC, libérer de la place : fichiers temporaires, caches des navigateurs, corbeille (« nettoie mon PC », « vide la corbeille »). Mesure d'abord, nettoie après l'accord, prouve la place gagnée.
---

# Nettoyer le PC : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\nettoyer-pc.ps1`
Il ne touche qu'à ce que Windows et les navigateurs recréent tout seuls : fichiers temporaires de plus de 24 h, caches d'Edge, Chrome, Firefox. La corbeille seulement si l'utilisateur la nomme, car c'est sa dernière chance de récupérer un fichier. N'écris pas ta propre commande de suppression : un `Remove-Item` à la main peut toucher ses documents.

## Étape 1 — Mesurer (toujours d'abord, rien n'est supprimé)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\nettoyer-pc.ps1" mesurer
```
Corbeille demandée : ajoute `corbeille` (ou `tout,corbeille`) après `mesurer`.

## Étape 2 — Montrer les chiffres et demander
Recopie les lignes du résultat (Go et nombre de fichiers par catégorie, place libre sur C:). Demande : « je nettoie ? ». Tu attends sa réponse : la suppression ne se fait jamais dans le même tour que la mesure.

## Étape 3 — Nettoyer (après son accord)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\nettoyer-pc.ps1" nettoyer
```
Avec la corbeille : `nettoyer corbeille` ou `nettoyer tout,corbeille`, comme à l'étape 1.

## Lire le résultat
- `FAIT : 1,9 Go libérés sur C: (place libre mesurée : 58,4 Go -> 60,3 Go)` : c'est la preuve, recopie-la telle quelle.
- `RIEN À LIBÉRER` : dis-le simplement, il n'y avait presque rien à nettoyer.
- `… en cours d'utilisation laissés` : normal, un programme ouvert les utilise ; fermer le navigateur permet d'en enlever plus.
- Pas : « j'ai nettoyé ton PC, tout est propre ». Mais : « c'est fait : 1,9 Go libérés, place libre 58,4 → 60,3 Go ».

## Ce que l'outil ne fait pas
Les fichiers temporaires de Windows et des mises à jour demandent les droits administrateur : propose « Nettoyage de disque » (`cleanmgr`) si l'utilisateur veut aller plus loin. Pour désinstaller un logiciel, c'est la fiche installer-logiciel-verifie.