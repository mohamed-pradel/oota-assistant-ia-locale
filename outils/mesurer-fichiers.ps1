# mesurer-fichiers.ps1 : répond EXACTEMENT aux questions chiffrées sur des fichiers et des dossiers (lecture seule, ne modifie rien).
# 14/11/2026 (idée n°34) : un agent où le 4B écrit lui-même ses commandes PowerShell a été mesuré en vrai : rapide mais 1 bonne
# réponse sur 4 (« 0 fichier .md » au lieu de 18, une taille de 106 Ko au lieu de 23 Go). Ici, c'est le PROGRAMME qui compte ;
# le modèle choisit seulement 3 paramètres (ce qu'il fait bien : banc des outils 23/23).
# Usage :
#   mesurer-fichiers.ps1 -Dossier "téléchargements" -Operation plus-gros
#   mesurer-fichiers.ps1 -Dossier "projet oOTA" -Filtre "*.md" -Operation compter
#   mesurer-fichiers.ps1 -Dossier "images" -Filtre photos -Operation compter -SousDossiers oui
# Opérations : compter, plus-gros, plus-recent, plus-ancien, taille, lister
# Filtre : un motif (*.md, *.pdf, *rapport*) ou une catégorie : photos, videos, musiques, documents, tout
param([Parameter(Mandatory = $true)][string]$Dossier, [string]$Filtre = 'tout', [string]$Operation = 'compter', [string]$SousDossiers = 'non', [int]$Nombre = 5)

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$racine = Split-Path $PSScriptRoot
$u = $env:USERPROFILE

# 1) le dossier : noms courants, puis chemin complet, puis localiser.ps1 (carnet des lieux, disque)
$d = $Dossier.Trim().Trim('"', "'")
$norm = ($d.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() -replace '^(mon|ma|mes|le|la|les|dossier|repertoire)\s+', '' -replace '^(mon|ma|mes|le|la|les|dossier|repertoire)\s+', ''
$connus = [ordered]@{
    '^(telechargements?|downloads?)$' = "$u\Downloads"; '^(images?|photos?|pictures?)$' = "$u\Pictures"; '^(bureau|desktop)$' = "$u\Desktop"
    '^(documents?)$' = "$u\Documents"; '^(videos?)$' = "$u\Videos"; '^(musiques?|music)$' = "$u\Music"
    '^((projet )?oota|assistant oota|(le )?projet)$' = $racine; '^(onedrive)$' = "$u\OneDrive"
}
$chemin = $null
foreach ($k in $connus.Keys) { if ($norm -match $k) { $chemin = $connus[$k]; break } }
if (-not $chemin -and (Test-Path -LiteralPath $d -PathType Container)) { $chemin = (Resolve-Path -LiteralPath $d).Path }
if (-not $chemin) {
    $loc = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'localiser.ps1') -Quoi $d 2>$null | Out-String)
    if ($loc -match 'MEILLEUR RÉSULTAT : (.+?)\s+\(dossier') { $chemin = $Matches[1].Trim() }
}
if (-not $chemin -or -not (Test-Path -LiteralPath $chemin -PathType Container)) { Write-Output "ÉCHEC : dossier « $Dossier » introuvable. Donne son chemin complet, ou un nom comme Téléchargements, Images, Bureau, Documents, projet oOTA."; exit 1 }

# 2) les fichiers
$categories = @{
    'photos' = '\.(jpe?g|png|gif|bmp|heic|webp|tiff?|raw|cr2|nef)$'; 'images' = '\.(jpe?g|png|gif|bmp|heic|webp|tiff?|svg)$'
    'videos' = '\.(mp4|mkv|avi|mov|wmv|webm|m4v|flv)$'; 'musiques' = '\.(mp3|wav|flac|m4a|ogg|aac|wma)$'
    'documents' = '\.(pdf|docx?|odt|txt|md|rtf|xlsx?|ods|pptx?|odp|csv)$'
}
$f = ($Filtre.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower().Trim()
if ($f -match '^(\.)?([a-z0-9]{1,5})$' -and -not $categories.ContainsKey($f) -and $f -notin 'tout', 'tous') { $f = "*.$($Matches[2])" }   # « md » ou « .md » -> *.md
$recurse = $SousDossiers -match '^(oui|true|1|yes|o)$'
$fichiers = @(Get-ChildItem -LiteralPath $chemin -File -Force -Recurse:$recurse -ErrorAction SilentlyContinue)
if ($categories.ContainsKey($f) -or $categories.ContainsKey($f.TrimEnd('s'))) { $re = if ($categories.ContainsKey($f)) { $categories[$f] } else { $categories[$f.TrimEnd('s')] }; $fichiers = @($fichiers | Where-Object { $_.Name -match $re }) }
elseif ($f -and $f -notin 'tout', 'tous', '*', '*.*') { $fichiers = @($fichiers | Where-Object { $_.Name -like $f }) }

function Taille([double]$o) { if ($o -ge 1GB) { '{0:N2} Go' -f ($o / 1GB) } elseif ($o -ge 1MB) { '{0:N1} Mo' -f ($o / 1MB) } elseif ($o -ge 1KB) { '{0:N0} Ko' -f ($o / 1KB) } else { "$o octets" } }
$portee = if ($recurse) { 'avec les sous-dossiers' } else { 'directement dans le dossier (sans les sous-dossiers)' }
Write-Output "Dossier : $chemin ($portee) ; filtre : $Filtre"

# 3) l'opération (calculée par le programme : les chiffres sont exacts)
switch -Regex ($Operation.ToLower()) {
    '^compt|^nombre' { Write-Output "RÉSULTAT : $($fichiers.Count) fichier(s)." ; if (-not $recurse) { $tous = @(Get-ChildItem -LiteralPath $chemin -File -Recurse -Force -ErrorAction SilentlyContinue).Count; Write-Output "(Avec les sous-dossiers, tous types confondus : $tous fichier(s).)" } }
    'gros|lourd' { $x = $fichiers | Sort-Object Length -Descending | Select-Object -First $Nombre; if (-not $x) { Write-Output 'RÉSULTAT : aucun fichier.' } else { Write-Output "RÉSULTAT : le plus gros est $($x[0].Name) ($(Taille $x[0].Length))."; $x | ForEach-Object { Write-Output "  - $($_.Name) : $(Taille $_.Length) ($($_.FullName))" } } }
    'recent|nouveau' { $x = $fichiers | Sort-Object LastWriteTime -Descending | Select-Object -First $Nombre; if (-not $x) { Write-Output 'RÉSULTAT : aucun fichier.' } else { Write-Output "RÉSULTAT : le plus récent est $($x[0].Name) (modifié le $($x[0].LastWriteTime.ToString('dd/MM/yyyy HH:mm')))."; $x | ForEach-Object { Write-Output "  - $($_.Name) : $($_.LastWriteTime.ToString('dd/MM/yyyy HH:mm'))" } } }
    'ancien|vieux' { $x = $fichiers | Sort-Object LastWriteTime | Select-Object -First $Nombre; if (-not $x) { Write-Output 'RÉSULTAT : aucun fichier.' } else { Write-Output "RÉSULTAT : le plus ancien est $($x[0].Name) (modifié le $($x[0].LastWriteTime.ToString('dd/MM/yyyy HH:mm')))."; $x | ForEach-Object { Write-Output "  - $($_.Name) : $($_.LastWriteTime.ToString('dd/MM/yyyy HH:mm'))" } } }
    'taille|poids|place' { $s = ($fichiers | Measure-Object Length -Sum).Sum; Write-Output "RÉSULTAT : $(Taille ([double]$s)) au total, pour $($fichiers.Count) fichier(s)." ; if (-not $recurse) { $t = (Get-ChildItem -LiteralPath $chemin -File -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum; Write-Output "(Avec les sous-dossiers : $(Taille ([double]$t)).)" } }
    'liste|lister' { Write-Output "RÉSULTAT : $($fichiers.Count) fichier(s)."; $fichiers | Sort-Object Name | Select-Object -First ([math]::Max($Nombre, 20)) | ForEach-Object { Write-Output "  - $($_.Name) ($(Taille $_.Length))" } }
    default { Write-Output "ÉCHEC : opération « $Operation » inconnue (compter, plus-gros, plus-recent, plus-ancien, taille, lister)."; exit 1 }
}
exit 0
