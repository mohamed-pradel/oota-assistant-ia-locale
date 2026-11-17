---
name: acces-a-distance-tailscale
description: Installer ou vérifier l'accès à distance au PC (Tailscale + Bureau à distance RDP + SSH) pour contrôler oOTA depuis un autre ordinateur. À utiliser quand l'utilisateur parle de remote, contrôle à distance, Tailscale, Bureau à distance, SSH ou adresse 100.x.
---

# Accès à distance : Tailscale + Bureau à distance

Tailscale crée un réseau privé chiffré entre les appareils de l'utilisateur. Aucun port n'est ouvert sur la box. Le Bureau à distance (RDP) passe par ce réseau.

## Vérifier l'état (à faire d'abord)

1. Tailscale installé et connecté ?
   `& "C:\Program Files\Tailscale\tailscale.exe" status`
   - Une ligne `100.x.x.x  <nom-du-pc> ...` = connecté.
   - `Logged out.` = aller à l'étape 4.
2. Adresse du PC sur Tailscale :
   `& "C:\Program Files\Tailscale\tailscale.exe" ip -4`
3. Bureau à distance activé ? (0 = oui, 1 = non)
   `(Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server').fDenyTSConnections`

## Installer (si absent)

4. Installer Tailscale :
   `winget install --id Tailscale.Tailscale -e --silent --accept-package-agreements --accept-source-agreements`
5. Activer le Bureau à distance (droits admin, une fenêtre UAC s'ouvre) :
   `Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile','-Command',"Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0; Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -Value 1; Enable-NetFirewallRule -DisplayGroup 'Bureau à distance'"`
6. Connecter Tailscale au compte (affiche un lien de connexion) :
   `Start-Process "C:\Program Files\Tailscale\tailscale.exe" -ArgumentList 'up','--unattended' -RedirectStandardError "$env:TEMP\ts_login.txt" -WindowStyle Hidden; Start-Sleep 6; Get-Content "$env:TEMP\ts_login.txt"`
7. Ouvrir le lien affiché (`https://login.tailscale.com/a/...`) avec `Start-Process "<lien>"`. L'utilisateur se connecte lui-même dans le navigateur. Questions du site : « Utilisation personnelle », « Utilisateur personnel », puis « Finir ».
8. Refaire l'étape 1 pour vérifier.

## Se connecter depuis l'autre ordinateur

- Installer Tailscale sur l'autre ordinateur, se connecter avec le MÊME compte.
- Lancer `mstsc`, mettre l'adresse 100.x de l'étape 2.
- Identifiant : l'adresse e-mail du compte Microsoft du PC. Mot de passe : celui du compte Microsoft (le code PIN ne marche pas).

## SSH : parler à oOTA dans un terminal à distance

9. SSH installé ? `Get-Service sshd` (Running = oui).
10. Sinon, installer (une fenêtre UAC s'ouvre, l'utilisateur clique Oui) :
    `Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"`"C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\installer-ssh.ps1`""`
    Résultat dans `$env:TEMP\installer-ssh.log` (ligne `RESULTAT: OK`).
11. Vérifier : `Test-NetConnection <adresse 100.x> -Port 22 -InformationLevel Quiet` doit donner `True`.
12. Depuis l'autre ordinateur (PowerShell) : `ssh -t <nom-utilisateur-windows>@<adresse 100.x> oota`, puis le mot de passe du compte Microsoft. La commande `oota` est `C:\Users\<nom>\.local\bin\oota.cmd` (dossier dans le PATH de l'utilisateur).

## Pièges

- `--unattended` garde Tailscale connecté même session Windows fermée : toujours le mettre.
- Le PC doit être allumé et pas en veille pour être joignable.
- Ne jamais ouvrir le port 3389 ni le port 22 sur la box : Tailscale suffit. Le pare-feu n'accepte SSH que depuis 100.64.0.0/10 (réseau Tailscale).
