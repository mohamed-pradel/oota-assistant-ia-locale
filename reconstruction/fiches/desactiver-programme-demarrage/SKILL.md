---
name: desactiver-programme-demarrage
description: Empêcher un programme de se lancer seul au démarrage de Windows (comme « Désactiver » du Gestionnaire des tâches), sans rien supprimer. Quand on dit « enlève-le du démarrage » ou qu'une erreur s'affiche à chaque allumage.
---

# Désactiver un programme au démarrage de Windows

Principe : on ne supprime rien. On met la même marque « désactivé » que le Gestionnaire des tâches (réversible).

1. Trouver le nom de l'entrée de démarrage (remplace `motcle` par un mot du nom du programme ou de son dossier) :
```powershell
foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') { Get-ItemProperty $k -ErrorAction SilentlyContinue | Out-String -Stream | Select-String 'motcle' | ForEach-Object { "$k -> $_" } }
```
   Le nom de l'entrée est le texte avant les « : » (il peut être différent du nom du programme).

2. Choisir la clé « StartupApproved » selon l'endroit trouvé :
   - `HKCU:\...\Run` → `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run`
   - `HKLM:\...\Run` → `HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run`
   - `HKLM:\...\WOW6432Node\...\Run` → `HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32`

3. Pour HKCU (pas besoin d'administrateur), remplace NOM par le nom de l'entrée :
```powershell
$k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }; Set-ItemProperty -Path $k -Name 'NOM' -Value ([byte[]](@(3,0,0,0)+[BitConverter]::GetBytes((Get-Date).ToFileTime()))) -Type Binary
```

4. Pour HKLM, il faut les droits administrateur : lance la commande dans un PowerShell élevé (une fenêtre de confirmation Windows s'ouvre, l'utilisateur clique « Oui ») :
```powershell
$s = '$k=''HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32''; if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }; Set-ItemProperty -Path $k -Name NOM -Value ([byte[]](@(3,0,0,0)+[BitConverter]::GetBytes((Get-Date).ToFileTime()))) -Type Binary'; Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList '-NoProfile','-Command',$s
```
   (Remplace `Run32` par `Run` si l'entrée était dans `HKLM:\...\Run` sans WOW6432Node.)

## Vérifier
```powershell
(Get-ItemProperty 'CLE_STARTUPAPPROVED').NOM[0]
```
`3` = désactivé, `2` = activé. Le programme apparaît aussi « Désactivé » dans Gestionnaire des tâches > Applications de démarrage.

## Pièges
- Écrire dans HKLM sans droits administrateur donne « Accès au registre demandé non autorisé » : passe à l'étape 4.
- Pour réactiver : même commande avec `@(2,0,0,0)` au lieu de `@(3,0,0,0)`.
- Un programme déjà ouvert reste ouvert : la désactivation compte au prochain démarrage.
