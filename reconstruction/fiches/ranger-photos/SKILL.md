---
name: ranger-photos
description: Trier, ranger, organiser des photos et vidéos par date, contexte et lieu dans une copie (l'original ne bouge pas), images d'Internet à part, doublons copiés une fois (« trie mes photos », « organise mes images »).
---

# Ranger des photos : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\ranger-photos.py`
Il lit les dates de l'appareil photo, le GPS (ville la plus proche, hors ligne) et le nom des dossiers, puis COPIE dans un nouveau dossier. Il ne déplace, ne renomme et ne supprime jamais l'original. N'écris pas ton propre script de tri.

## Étape 1 — Simuler (toujours d'abord, rien n'est copié)
```powershell
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\ranger-photos.py" simuler "C:\chemin\du\dossier"
```
« mes images » à la place du chemin = le dossier Images de Windows. Si l'utilisateur donne seulement un nom de dossier, trouve d'abord son chemin (fiche localiser).

## Étape 2 — Montrer le plan et demander
Dis à l'utilisateur : combien de photos perso, sans date, images d'Internet, doublons, la taille à copier et le dossier prévu (« … - TRIÉES »). Demande : « je lance la copie ? ».

## Étape 3 — Copier (après son accord)
```powershell
python -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\ranger-photos.py" copier "C:\chemin\du\dossier"
```
Ailleurs qu'à côté de l'original : ajoute `--vers "D:\Photos triées"`. 13 Go prennent plusieurs minutes.

## Lire le résultat
- `FAIT : … copiés et vérifiés … original intact` : donne le dossier trié et le fichier `index - origine vers nouveau.csv` (d'où vient chaque fichier).
- `ÉCHEC : … existe déjà et n'est pas vide` : propose un autre dossier avec `--vers`.
- `ÉCHEC : pas assez de place` : propose un autre disque avec `--vers`.

## Pièges
- `python -E -P`, pas `-I` : Pillow est dans le dossier Python de l'utilisateur.
- Seuls les photos et vidéos sont copiés ; les autres fichiers restent dans l'original (le dire).
- « Pillow manque » : `python -m pip install pillow`.
