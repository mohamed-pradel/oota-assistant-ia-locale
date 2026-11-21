---
name: sauvegarder-mes-dossiers
description: Sauvegarder les dossiers de l'utilisateur (Documents, Images, Bureau…) sur une clé USB ou un disque externe avec robocopy, ou créer un point de restauration Windows. Plan d'abord, copie après l'accord, vérification qu'il ne reste rien à copier.
---

# Sauvegarder mes dossiers : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\sauvegarder.ps1` (arguments `nom=valeur`).
La copie va dans `<disque>\Sauvegarde oOTA\<nom du PC>\`. Elle ne supprime jamais rien sur le disque de sauvegarde : un fichier effacé par erreur sur le PC y reste. Une 2e sauvegarde ne copie que ce qui a changé.

## Étape 1 — Le plan (rien n'est copié)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\sauvegarder.ps1" plan dossiers=documents,images,bureau
```
Sans `vers=`, il trouve seul la clé ou le disque branché. S'il n'y en a pas, il le dit : demande de brancher une clé, puis recommence (une sauvegarde sur le même disque ne protège pas d'une panne).

## Étape 2 — Montrer et demander
Recopie : disque trouvé, nombre de fichiers et taille par dossier, place libre. Demande « je lance la sauvegarde ? ».

## Étape 3 — Sauvegarder (après le oui)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\sauvegarder.ps1" sauvegarder dossiers=documents,images,bureau
```

## Point de restauration (permission administrateur)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\sauvegarder.ps1" point-restauration
```
Windows n'en crée qu'un par 24 h : `DÉJÀ FAIT AUJOURD'HUI` n'est pas une erreur.

## Lire le résultat
- `FAIT : sauvegarde vérifiée … une 2e vérification ne trouve plus rien à copier` : c'est la preuve, recopie-la.
- `ÉCHEC PARTIEL` : des fichiers ouverts par un programme ; il suffit de les fermer et de relancer (seuls les manquants seront copiés).
- Pas : « tout est sauvegardé ». Mais : « c'est fait : 1 245 fichiers (8,2 Go) copiés sur E:, vérifiés ».
