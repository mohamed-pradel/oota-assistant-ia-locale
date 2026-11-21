---
name: mises-a-jour
description: Voir et faire les mises à jour des logiciels (winget, source officielle) et l'état de Windows Update (« y a-t-il des mises à jour ? », « mets tout à jour »). Liste d'abord, met à jour après l'accord, vérifie chaque logiciel.
---

# Mises à jour : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\mises-a-jour.ps1`
N'écris pas ta propre commande `winget upgrade --all` : sans vérification, on ne sait pas ce qui a vraiment changé.

## Étape 1 — Lister (lecture seule)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\mises-a-jour.ps1" lister
```
Recopie le nombre de logiciels, les plus connus avec « ancienne -> nouvelle version », et les mises à jour Windows en attente. Demande : « je lance la mise à jour ? ».

## Étape 2 — Mettre à jour (après son accord)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\mises-a-jour.ps1" mettre-a-jour "Notepad++.Notepad++"
```
`tout` à la place de l'id = tous, un par un (long : plusieurs minutes).

## Lire le résultat
- `OK : … mis à jour en …, vérifié` : la preuve, recopie-la.
- `ÉCHEC : … n'est pas à jour` : souvent le programme est ouvert, ou une fenêtre administrateur attend un clic : dis-le.
- `BILAN : 20 à jour, 2 en échec` : donne ce bilan, pas « tout est à jour ».
- Windows Update s'installe depuis Paramètres > Windows Update (droits administrateur) : tu le signales, tu ne le forces pas.