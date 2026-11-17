---
name: pieges-powershell
description: Écrire une commande PowerShell 5.1 qui marche du premier coup. À lire quand une commande donne une erreur rouge (« n'est pas reconnu », « jeton inattendu », accents abîmés, chemin avec espaces) ou avant d'écrire un script .ps1.
---

# Pièges de PowerShell 5.1 (Windows 11)

Source : fiches « powershell-windows » et « windows-shell-reliability » d'agentic-awesome-skills (CC-BY 4.0), adaptées à ce PC.

## Avant d'écrire une commande
1. Tu ne connais pas la commande exacte ? Appelle l'outil `pc__carnet_commandes` avec 2 à 5 mots (ex. « fermer un processus »). Il donne des exemples qui marchent sur ce PC.
2. Pas de commande Linux (`ls -la`, `grep`, `cat`, `find`) ni de commande cmd (`dir /b`, `del /f`, `copy`). Utilise :
   - supprimer : `Remove-Item -Force "<chemin>"`
   - copier : `Copy-Item "<source>" "<destination>"`
   - déplacer : `Move-Item "<source>" "<destination>"`
   - créer un dossier : `New-Item -ItemType Directory -Force "<chemin>"`
   - chercher du texte : `Select-String -Path "<fichier>" -Pattern "<mot>"`

## Les pièges et leur correction
3. Chemin avec espaces : toujours entre guillemets. Un programme dont le chemin est entre guillemets se lance avec `&` :
   `& "C:\Program Files\VideoLAN\VLC\vlc.exe"`
4. `-or` / `-and` entre deux commandes : chaque commande entre parenthèses.
   - Pas : `if (Test-Path "a" -or Test-Path "b")`
   - Mais : `if ((Test-Path "a") -or (Test-Path "b"))`
5. `&&` et `||` n'existent pas en PowerShell 5.1. Pour enchaîner : `commande1; if ($?) { commande2 }`.
6. JSON : `ConvertTo-Json -Depth 10` (sans `-Depth`, les objets imbriqués deviennent du texte vide).
7. Accents : un script .ps1 avec des accents s'enregistre en UTF-8 avec BOM, sinon PowerShell 5.1 les abîme.
8. Un programme (.exe) qui échoue ne déclenche pas `catch` : regarde `$LASTEXITCODE` (0 = réussi).
9. « n'est pas reconnu » : le programme n'est pas installé ou pas dans le PATH. Vérifie avec `Get-Command <nom>` ; s'il manque, installe-le avec `winget install <nom>`.
10. « Accès refusé » : le fichier est ouvert par un programme, ou il faut les droits administrateur. Dis-le à l'utilisateur au lieu de réessayer la même commande.

## Vérifier
11. Après une action, prouve le résultat par une commande (ex. `Test-Path "<chemin>"`, `Get-Process <nom> -ErrorAction SilentlyContinue`) avant d'écrire « fait ».
