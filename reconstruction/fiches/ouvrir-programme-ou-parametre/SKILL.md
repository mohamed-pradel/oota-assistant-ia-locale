---
name: ouvrir-programme-ou-parametre
description: Ouvrir un programme, une application, un raccourci, un dossier, une page des Paramètres Windows (ms-settings:) ou un panneau classique (gestionnaire des tâches, gestionnaire de périphériques…) en le trouvant dans la carte du PC. À utiliser pour « ouvre / lance / affiche … » quand il faut seulement OUVRIR, pas changer un réglage.
---

# Ouvrir un programme ou une page de Paramètres

Ouvrir n'est pas modifier : pas besoin de demander la permission.
Pour CHANGER un réglage (volume, luminosité, Bluetooth on/off…), utilise plutôt la fiche parametres-windows.

## Étapes

1. Trouve ET ouvre en une seule commande (le script cherche dans la carte du PC et lance le meilleur résultat) :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\trouver-sur-pc.ps1" -Quoi "paramètres bluetooth" -Ouvrir
   Exemples de -Quoi : "calculatrice", "gimp", "steam", "paramètres wifi", "réglages du son", "gestionnaire des tâches", "mes téléchargements", "windows update".

2. Lis la sortie :
   - « OUVERT : Start-Process … » = c'est ouvert. Dis à l'utilisateur ce qui a été ouvert (le nom de la ligne).
   - « PAS TROUVÉ » = va à l'étape 3.
   - « Pas ouvert automatiquement (outil sensible) » = dis-le, et donne la commande à l'utilisateur.

3. Si rien n'est trouvé, essaie un autre mot (le nom exact du logiciel, ou un mot plus court), sans -Ouvrir pour voir la liste :
   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\trouver-sur-pc.ps1" -Quoi "vlc"
   Puis copie la commande écrite après « lancer : » et lance-la telle quelle, par exemple :
   Start-Process "ms-settings:bluetooth"

4. Toujours rien : cherche dans le menu Démarrer, puis lance par l'AppID :
   Get-StartApps | Where-Object Name -like "*mot*"
   Start-Process "shell:AppsFolder\<AppID>"

## Pages de Paramètres utiles (si la carte manque)
ms-settings:bluetooth · ms-settings:network-wifi · ms-settings:sound · ms-settings:display · ms-settings:notifications · ms-settings:powersleep · ms-settings:windowsupdate · ms-settings:appsfeatures · ms-settings:defaultapps · ms-settings:startupapps · ms-settings:printers · ms-settings:colors · ms-settings:taskbar · ms-settings:dateandtime · ms-settings:windowsdefender
Panneaux : taskmgr.exe (gestionnaire des tâches) · devmgmt.msc (périphériques) · control.exe (panneau de configuration) · ncpa.cpl (cartes réseau)

## Pièges
- N'ouvre jamais regedit, diskpart, cmd ou powershell « pour voir » : le script les bloque exprès.
- N'écris pas « c'est ouvert » sans la ligne « OUVERT : » dans la sortie.
- Si deux résultats sont à égalité, le premier est ouvert : vérifie que c'est bien ce que l'utilisateur voulait.

## Vérifier
La sortie contient « OUVERT : Start-Process … » et le nom correspond à la demande.
