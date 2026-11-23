---
name: fichiers-en-masse
description: Renommer ou déplacer plusieurs fichiers d'un coup (plan montré d'abord, accord, annulation possible), créer un zip ou décompresser un zip. Rien n'est jamais écrasé ni supprimé.
---

# Fichiers en masse : utilise la boîte à outils

Script : `C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\fichiers-en-masse.ps1`
Les arguments s'écrivent `nom=valeur`. Renommer et déplacer touchent des fichiers qui existent : on montre le plan, puis on attend l'accord, parce qu'un fichier mal renommé est difficile à retrouver.

## Étape 1 — Le plan (rien ne bouge)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\fichiers-en-masse.ps1" plan renommer source=Images filtre=photos "cible=Vacances 2024"
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\fichiers-en-masse.ps1" plan deplacer source=Téléchargements filtre=pdf "cible=Documents\Factures"
```
Modèles pour renommer : `Vacances 2024` (numéros dans l'ordre des dates), `remplacer:IMG_=>Photo_` (pour ENLEVER un morceau : rien après `=>`, ex. `remplacer:2026-11-22 =>`), `date`, `prefixe:X`, `suffixe:X`, `minuscules`.

## Étape 2 — Montrer et demander
Recopie les lignes du plan (nombre de fichiers, exemples « avant -> après ») et demande « je le fais ? ». La suite se fait au tour suivant.

## Étape 3 — Faire exactement ce plan (après le oui)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\fichiers-en-masse.ps1" faire renommer source=Images
```
Revenir en arrière : `… fichiers-en-masse.ps1 annuler`.

## Zip (crée du nouveau : pas besoin de plan)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\fichiers-en-masse.ps1" faire compresser "source=Documents\Factures"
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\fichiers-en-masse.ps1" faire decompresser source=dernier
```

## Lire le résultat
- `FAIT : 12 fichier(s) renommé(s), vérifié(s) un par un` : recopie-le.
- `Pas fait : … (le nom est déjà pris : rien n'est écrasé)` : dis-le, ce n'est pas une panne.
- Pas : « tes fichiers sont rangés ». Mais : « c'est fait : 12 photos renommées Vacances 2024 - 001 à 012 ; dis « annule » pour revenir en arrière ».

Trier des photos par date et lieu : fiche ranger-photos. Supprimer : jamais avec cet outil.
