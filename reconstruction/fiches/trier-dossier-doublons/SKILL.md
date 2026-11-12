---
name: trier-dossier-doublons
description: Ranger un dossier par type de fichier et détecter les doublons (même contenu), avec sauvegarde avant tout déplacement. À utiliser pour trier, classer, organiser des fichiers ou chercher des doublons.
---

# Trier un dossier et trouver les doublons

## Étape 1 — État des lieux (lecture seule)
```powershell
$src = "<dossier>"
Get-ChildItem $src -File -Recurse | Group-Object Extension | Sort-Object Count -Descending | Select Name,Count
"{0:N1} Go" -f ((Get-ChildItem $src -File -Recurse | Measure-Object Length -Sum).Sum/1GB)
```

## Étape 2 — Doublons (même contenu, pas seulement même nom)
```powershell
Get-ChildItem $src -File -Recurse | Get-FileHash -Algorithm SHA256 | Group-Object Hash | Where-Object Count -gt 1 | ForEach-Object { "--- doublon :"; $_.Group.Path }
```
Montrer la liste à l'utilisateur. NE RIEN SUPPRIMER sans son accord explicite, fichier par fichier ou groupe par groupe.

## Étape 3 — Présenter le plan de rangement AVANT d'agir
Exemple : Images (.jpg .png .heic), Documents (.pdf .docx .txt .xlsx), Vidéos (.mp4 .mov), Audio (.mp3 .wav), Archives (.zip .rar .7z), Autres.
Attendre la validation.

## Étape 4 — Sauvegarde puis rangement
```powershell
$bk = "C:\Users\<utilisateur>\GooseBackups\tri_$(Get-Date -f yyyyMMdd_HHmm)"; Copy-Item $src $bk -Recurse
$map = @{ Images='.jpg','.jpeg','.png','.gif','.heic','.webp'; Documents='.pdf','.docx','.doc','.txt','.xlsx','.pptx','.md'; Videos='.mp4','.mov','.mkv','.avi'; Audio='.mp3','.wav','.m4a','.flac'; Archives='.zip','.rar','.7z' }
Get-ChildItem $src -File | ForEach-Object { $f=$_; $cat = ($map.Keys | Where-Object { $map[$_] -contains $f.Extension.ToLower() } | Select -First 1); if (-not $cat) { $cat='Autres' }
  New-Item -ItemType Directory -Force (Join-Path $src $cat) | Out-Null; Move-Item $f.FullName (Join-Path $src $cat) }
```
Move-Item refuse d'écraser un fichier du même nom : signaler ces cas au lieu de forcer.

## Étape 5 — Vérifier et rendre compte
Recompter les fichiers (le total doit être identique à l'étape 1), indiquer le chemin de la sauvegarde et la liste des doublons trouvés.
