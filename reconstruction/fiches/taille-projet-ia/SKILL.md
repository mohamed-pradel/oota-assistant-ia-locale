---
name: taille-projet-ia
description: Mesurer la place que prend le projet d'IA locale (Ollama, modèles, Goose, adb, oOTA) sur le disque C:. À utiliser quand l'utilisateur demande « combien de place prend le projet / les modèles / l'IA ».
---

# Mesurer la place du projet d'IA locale

Cette fiche ne fait que lire. Elle ne supprime rien.

Le plus simple (fait les étapes 1 à 3 d'un coup) :
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\<utilisateur>\.agents\skills\taille-projet-ia\taille.ps1"
```

1. Mesure tous les dossiers du projet d'un coup :
```powershell
$d = @("$env:USERPROFILE\.ollama", "$env:LOCALAPPDATA\Programs\Ollama", "$env:LOCALAPPDATA\Ollama", "$env:USERPROFILE\.local\bin\goose.exe", "$env:APPDATA\Block\goose", "$env:LOCALAPPDATA\Android\platform-tools", "$env:USERPROFILE\Desktop\All projects\Assistant oOTA", "$env:USERPROFILE\.agents", "$env:USERPROFILE\GooseBackups", "$env:LOCALAPPDATA\GooseConnaissances", "$env:APPDATA\Python"); $t = 0; foreach ($x in $d) { if (Test-Path $x) { $s = (Get-ChildItem $x -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum; $t += $s; "{0,8:N2} Go  {1}" -f ($s/1GB), $x } }; "TOTAL {0:N2} Go" -f ($t/1GB)
```

2. Affiche la taille de chaque modèle :
```powershell
ollama list
```

3. Affiche la place libre sur C: :
```powershell
"{0:N1} Go libres" -f ((Get-PSDrive C).Free/1GB)
```

## Pièges
- La mesure peut prendre 1 à 2 minutes. C'est normal.
- `C:\Users\<utilisateur>\.ollama` contient les modèles. C'est presque toute la place (≈ 54 Go le 11/11/2026).
- `AppData\Local\Ollama\updates_v2` peut contenir une mise à jour d'Ollama déjà téléchargée (≈ 1,7 Go).
- Ne compte pas Python 3.14 (`C:\Python314`) : il était installé avant le projet.
- Ne supprime jamais un modèle sans l'accord de l'utilisateur.

## Vérification
Le total doit tourner autour de 59 Go (mesure du 11/11/2026). Réponds en français, avec un tableau qui donne chaque dossier, le total et la place libre.
