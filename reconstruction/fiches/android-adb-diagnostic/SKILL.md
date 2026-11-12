---
name: android-adb-diagnostic
description: Diagnostiquer un téléphone Android branché en USB avec adb (infos, batterie, stockage, applis, sauvegarde de fichiers). À utiliser pour toute demande sur le téléphone. Lecture seule par défaut.
---

# Diagnostic Android avec adb

adb et fastboot sont dans le PATH (C:\Users\<utilisateur>\AppData\Local\Android\platform-tools).

## Étape 1 — Vérifier la connexion
```powershell
adb devices -l
```
- Liste vide : demander à l'utilisateur d'activer Options pour les développeurs > Débogage USB, et de rebrancher le câble.
- « unauthorized » : demander d'accepter la fenêtre « Autoriser le débogage USB » sur le téléphone.
- Plusieurs appareils : ajouter `-s <numero_de_serie>` à chaque commande.

## Étape 2 — Informations de base (lecture seule)
```powershell
adb shell getprop ro.product.manufacturer; adb shell getprop ro.product.model; adb shell getprop ro.build.version.release
adb shell dumpsys battery | Select-String 'level|health|temperature|status'
adb shell df -h /data
adb shell pm list packages -3        # applis installées par l'utilisateur
```
Température de batterie : la valeur est en dixièmes de °C (350 = 35,0 °C).

## Étape 3 — Copier des fichiers du téléphone vers le PC (sauvegarde)
```powershell
$d = "C:\Users\<utilisateur>\GooseBackups\android_$(Get-Date -f yyyyMMdd_HHmm)"; New-Item -ItemType Directory -Force $d
adb pull /sdcard/DCIM "$d\DCIM"
```

## INTERDIT sans confirmation explicite de l'utilisateur
- `adb uninstall`, `adb shell pm clear`, `adb shell rm`
- `adb reboot bootloader`, et toute commande `fastboot flash`, `fastboot erase`, `fastboot oem unlock`, `fastboot flashing unlock` : elles peuvent EFFACER le téléphone ou le rendre inutilisable.
Avant ce type de commande : expliquer le risque, proposer une sauvegarde (étape 3), attendre un « oui ».

## Compte rendu
Résumer : modèle, version Android, batterie (niveau, santé, température), stockage libre, nombre d'applis, ce qui a été fait.
