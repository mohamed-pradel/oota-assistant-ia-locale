---
name: deplacer-vers-autre-disque
description: "Libérer de la place sur C: en déplaçant de gros dossiers vers un autre disque (D:…) sans rien casser (« déplace mes téléchargements sur D », « j'ai besoin de place, mets ça sur l'autre disque »)."
---

# Déplacer de gros dossiers vers un autre disque

Rien ne se déplace sans l'accord de l'utilisateur : montre d'abord la liste (étapes 1 et 2), puis attends son « oui ».

## Étapes

1. Place libre sur chaque disque :
   ```powershell
   Get-PSDrive -PSProvider FileSystem | Select-Object Name, @{n='LibreGo';e={[math]::Round($_.Free/1GB,1)}}
   ```
2. Taille d'un dossier, sans rien copier (robocopy /L ne fait que lister) :
   ```powershell
   robocopy "C:\<ancien-PC>" C:\__rien__ /L /S /XJ /NJH /NFL /NDL /NC /NS /NP /BYTES /R:0 /W:0 | Select-String 'Octets'
   ```
3. Type du disque de destination :
   ```powershell
   Get-PhysicalDisk | Select-Object FriendlyName, MediaType, BusType
   ```
   Un disque `HDD` est lent : n'y mets pas les modèles d'Ollama (`.ollama\models`) ni un programme utilisé tous les jours.
4. Déplacer un dossier de données (<ancien-PC>, sauvegardes, photos) :
   ```powershell
   robocopy "C:\<ancien-PC>" "D:\<ancien-PC>" /E /MOVE /COPY:DAT /DCOPY:DAT /XJ /R:1 /W:1 /MT:8 /NP /NFL /NDL
   ```
5. Déplacer un dossier dont un logiciel a besoin (AppData, sauvegardes de jeu) : même commande, puis une jonction à l'ancienne place, pour que le logiciel le trouve toujours :
   ```powershell
   cmd /c mklink /J "C:\Users\<utilisateur>\AppData\Local\Larian Studios" "D:\Déplacé de C\Larian Studios"
   ```
   Seulement si l'ancien dossier est vide après robocopy (sinon un fichier était ouvert : ferme le programme et relance l'étape 4).
6. Le dossier Téléchargements de Windows : déplace son contenu (étape 4), puis :
   ```powershell
   Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -Name '{374DE290-123F-4565-9164-39C4925E467B}' -Value 'D:\Téléchargements' -Type ExpandString
   ```

## Pièges
- Ne déplace jamais Windows, Program Files, ProgramData, un jeu ou un logiciel en cours d'installation (`setup.tmp` dans le Gestionnaire des tâches), ni ce que l'utilisateur a exclu.
- Un raccourci du Bureau vers l'ancien chemin : change sa cible (`(New-Object -ComObject WScript.Shell).CreateShortcut(...)`, `TargetPath`, `Save()`).

## Vérifier
- Le résumé de robocopy : colonne « ÉCHEC » à 0 sur la ligne « Fichiers ».
- L'ancien dossier n'existe plus (ou est une jonction) : `Test-Path "C:\<ancien-PC>"`.
- La place libre a augmenté (étape 1).
