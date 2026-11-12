---
name: powertoys
description: Utiliser PowerToys (installé) : activer/désactiver un module, redimensionner des images, savoir quel programme bloque un fichier, garder le PC éveillé (Awake), extraire le texte d'une image (OCR), coller en texte brut, zones de fenêtres (FancyZones), et expliquer les raccourcis PowerToys. À utiliser dès que l'utilisateur parle de PowerToys ou d'un de ses outils.
---

# PowerToys (version 0.102, installé pour l'utilisateur)

Dossier : `C:\Users\<utilisateur>\AppData\Local\PowerToys` — les outils en ligne de commande sont dans `bin\`.
Lance chaque commande complète en UNE seule fois.

## 1. Activer / désactiver un module
```powershell
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.Settings.CLI.exe" list
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.Settings.CLI.exe" enable PowerOcr
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.Settings.CLI.exe" disable ZoomIt
```
Noms des modules : AdvancedPaste, AlwaysOnTop, Awake, CmdPal, ColorPicker, CropAndLock, EnvironmentVariables, FancyZones, FileLocksmith, FindMyMouse, Hosts, ImageResizer, KeyboardManager, LightSwitch, MeasureTool, MouseHighlighter, MouseJump, MouseWithoutBorders, NewPlus, Peek, PowerAccent, PowerDisplay, PowerLauncher, PowerOcr, PowerRename, RegistryPreview, ShortcutGuide, Workspaces, ZoomIt.

## 2. Ouvrir la fenêtre des réglages PowerToys
```powershell
Start-Process "C:\Users\<utilisateur>\AppData\Local\PowerToys\PowerToys.exe"
```
(Si PowerToys tourne déjà, ça ouvre ses réglages.)

## 3. Redimensionner des images
```powershell
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.ImageResizer.CLI.exe" --width 1280 --height 720 --fit Ajuster -d "C:\Users\<utilisateur>\Pictures\Redimensionnees" "C:\Users\<utilisateur>\Pictures\photo.jpg"
```
En pourcentage : `-w 50 -h 50 -u Pourcentage`. Sans `-d`, les copies sont créées à côté. N'utilise `--replace` que si l'utilisateur veut écraser les originaux.

## 4. Quel programme bloque ce fichier ? (« impossible de supprimer, fichier ouvert »)
```powershell
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.FileLocksmith.CLI.exe" "C:\chemin\fichier"
```
Pour fermer ces programmes : ajoute `--kill` (seulement si l'utilisateur est d'accord : il perd le travail non enregistré).

## 5. Garder le PC éveillé un certain temps (Awake)
```powershell
Start-Process "C:\Users\<utilisateur>\AppData\Local\PowerToys\PowerToys.Awake.exe" -ArgumentList '--time-limit','7200' -WindowStyle Hidden
```
7200 = 2 heures (en secondes). Ajoute `'--display-on','true'` pour garder aussi l'écran allumé. Pour arrêter : `Stop-Process -Name PowerToys.Awake`.

## 6. Texte d'une image ou transformation du presse-papiers (Advanced Paste)
```powershell
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.AdvancedPaste.CLI.exe" transform image-to-text --input "C:\chemin\image.png" --stdout
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.AdvancedPaste.CLI.exe" transform plain-text
```
Actions : plain-text, markdown, json (CSV/XML/INI → JSON), image-to-text (OCR Windows, sans IA), paste-as-txt-file, paste-as-png-file, transcode-to-mp3, transcode-to-mp4 (avec `--input` et `--output`).

## 7. Zones de fenêtres (FancyZones)
Première fois : ouvre l'éditeur et choisis une disposition.
```powershell
& "C:\Users\<utilisateur>\AppData\Local\PowerToys\bin\PowerToys.FancyZones.CLI.exe" open-editor
```
Ensuite : `get-layouts`, puis `set-layout <nom>`.

## 8. Raccourcis clavier (à expliquer à l'utilisateur, c'est lui qui les tape)
| Raccourci | Outil |
|---|---|
| Alt + Espace | PowerToys Run : lancer un programme / chercher un fichier / calculer |
| Win + Ctrl + T | Garder une fenêtre au premier plan (Always On Top) |
| Win + Maj + C | Pipette à couleurs (Color Picker) |
| Win + Maj + V | Collage avancé (Advanced Paste) ; Win + Ctrl + Alt + V = coller en texte brut |
| Ctrl + Espace | Aperçu rapide du fichier sélectionné dans l'Explorateur (Peek) |
| Win + Maj + ` | Éditeur de zones FancyZones (puis Maj en déplaçant une fenêtre) |
| Win + Ctrl + Maj + M | Règle à l'écran (Measure Tool) |
| Win + Maj + F / Win + Maj + H | Retrouver la souris / surligner les clics |
| Win + Ctrl + Maj + R | Découper et garder une partie de fenêtre (Crop And Lock) |
| Win + Ctrl + ` | Workspaces (ouvrir un ensemble d'applications) |
| Win + Maj + / | Guide de tous les raccourcis Windows |
| Win + Maj + T | Extraire le texte de l'écran (activer d'abord le module PowerOcr) |
| clic droit sur des fichiers | PowerRename (renommer en masse), Image Resizer, « Qu'est-ce qui utilise ce fichier ? » |

## Pièges
- Si un raccourci ne fait rien : vérifie que le module est activé (`list`) puis `enable <Module>`.
- Les éditeurs Hosts et Variables d'environnement système demandent les droits admin.
