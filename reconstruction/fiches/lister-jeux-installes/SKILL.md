---
name: lister-jeux-installes
description: Compte et liste les jeux installés sur le PC (Steam, Epic Games, Xbox). À utiliser quand l'utilisateur demande « combien de jeux », « quels jeux j'ai », « où sont mes jeux ».
---

# Lister les jeux installés

## Étapes
1. Lance le script (une seule commande, il fait tout) :
   `powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\lister-jeux-installes\jeux.ps1"`
2. Recopie le tableau et le total à l'utilisateur, en français.

## Ce que fait le script
- Steam : lit le chemin dans le registre (HKCU:\Software\Valve\Steam), puis toutes les bibliothèques de `steamapps\libraryfolders.vdf` et les fichiers `appmanifest_*.acf`.
- Epic Games : lit les fichiers `.item` de `C:\ProgramData\Epic\EpicGamesLauncher\Data\Manifests`.
- Xbox / Microsoft Store : les paquets qui contiennent `MicrosoftGame.config`.

## Pièges
- N'utilise PAS `tree` sur `C:\Program Files` : la sortie est énorme et ne donne pas la liste des jeux.
- Steam est souvent dans `C:\Program Files (x86)\Steam`, pas dans `C:\Program Files`.
- Un dossier de jeu vide ou un « launcher » ne compte pas comme un jeu.

## Vérification
Le script termine par la ligne `Total : N jeu(x)`.
