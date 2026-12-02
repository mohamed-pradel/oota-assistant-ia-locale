# mesurer-fichiers.ps1 : répond EXACTEMENT aux questions chiffrées sur des fichiers et des dossiers (lecture seule, ne modifie rien).
# 14/11/2026 (idée n°34) : un agent où le 4B écrit lui-même ses commandes PowerShell a été mesuré en vrai : rapide mais 1 bonne
# réponse sur 4 (« 0 fichier .md » au lieu de 18, une taille de 106 Ko au lieu de 23 Go). Ici, c'est le PROGRAMME qui compte ;
# le modèle choisit seulement 3 paramètres (ce qu'il fait bien : banc des outils 23/23).
# Usage :
#   mesurer-fichiers.ps1 -Dossier "téléchargements" -Operation plus-gros
#   mesurer-fichiers.ps1 -Dossier "projet oOTA" -Filtre "*.md" -Operation compter
#   mesurer-fichiers.ps1 -Dossier "images" -Filtre photos -Operation compter -SousDossiers oui
# Opérations : compter, plus-gros, plus-recent, plus-ancien, taille, lister, dossiers, contient (avec -Texte)
# Filtre : un motif (*.md, *.pdf, *rapport*) ou une catégorie : photos, videos, musiques, documents, tout
# 23/11/2026 (test en vrai) : « dans quel fichier de essai generalisation on parle de Karim ? » -> recherche par sujet dans l'index
# des documents (5 fichiers sans rapport, Karim jamais trouvé). Opération « contient » : le programme LIT chaque fichier du dossier
# (textes, pages, tableaux .csv, Word .docx) et donne ceux qui contiennent le mot, avec la ligne où il apparaît.
#   mesurer-fichiers.ps1 -Dossier "essai generalisation" -Operation contient -Texte "Karim" [-SousDossiers oui]
param([Parameter(Mandatory = $true)][string]$Dossier, [string]$Filtre = 'tout', [string]$Operation = 'compter', [string]$SousDossiers = 'non', [int]$Nombre = 5, [string]$Texte = '')

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$racine = Split-Path $PSScriptRoot
$u = $env:USERPROFILE
# Téléchargements : l'emplacement choisi dans Windows (il peut être sur un autre disque, ex. D:\Téléchargements depuis le 22/11/2026)
$dl = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
if (-not $dl -or -not (Test-Path -LiteralPath $dl)) { $dl = "$u\Downloads" }

# 1) le dossier : noms courants, puis chemin complet, puis localiser.ps1 (carnet des lieux, disque)
$d = $Dossier.Trim().Trim('"', "'")
$norm = ($d.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() -replace '^(mon|ma|mes|le|la|les|dossier|repertoire)\s+', '' -replace '^(mon|ma|mes|le|la|les|dossier|repertoire)\s+', ''
$connus = [ordered]@{
    '^(telechargements?|downloads?)$' = $dl; '^(images?|photos?|pictures?)$' = "$u\Pictures"; '^(bureau|desktop)$' = "$u\Desktop"
    '^(documents?)$' = "$u\Documents"; '^(videos?)$' = "$u\Videos"; '^(musiques?|music)$' = "$u\Music"
    '^((projet )?oota|assistant oota|(le )?projet)$' = $racine; '^(onedrive)$' = "$u\OneDrive"
}
function Taille([double]$o) { if ($o -ge 1GB) { '{0:N2} Go' -f ($o / 1GB) } elseif ($o -ge 1MB) { '{0:N1} Mo' -f ($o / 1MB) } elseif ($o -ge 1KB) { '{0:N0} Ko' -f ($o / 1KB) } else { "$o octets" } }
# filtre (catégorie ou motif), partagé par les deux modes ci-dessous
$categories = @{
    'photos' = '\.(jpe?g|png|gif|bmp|heic|webp|tiff?|raw|cr2|nef)$'; 'images' = '\.(jpe?g|png|gif|bmp|heic|webp|tiff?|svg)$'
    'videos' = '\.(mp4|mkv|avi|mov|wmv|webm|m4v|flv)$'; 'musiques' = '\.(mp3|wav|flac|m4a|ogg|aac|wma)$'
    'documents' = '\.(pdf|docx?|odt|txt|md|rtf|xlsx?|ods|pptx?|odp|csv)$'
}
$f = ($Filtre.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower().Trim()
if ($f -match '^(\.)?([a-z0-9]{1,5})$' -and -not $categories.ContainsKey($f) -and $f -notin 'tout', 'tous') { $f = "*.$($Matches[2])" }   # « md » ou « .md » -> *.md
function Filtrer($liste) {
    if ($categories.ContainsKey($f) -or $categories.ContainsKey($f.TrimEnd('s'))) { $re = if ($categories.ContainsKey($f)) { $categories[$f] } else { $categories[$f.TrimEnd('s')] }; return @($liste | Where-Object { $_.Name -match $re }) }
    if ($f -and $f -notin 'tout', 'tous', '*', '*.*') { return @($liste | Where-Object { $_.Name -like $f }) }
    return @($liste)
}

# 0) TOUT l'ordinateur (bilan du 18/11/2026) : « les fichiers les plus volumineux sur mon ordinateur » -> l'outil ne savait viser
# qu'UN dossier ; le modèle a mesuré la taille de 4 dossiers un par un (7 min) et répondu par des dossiers, pas par des fichiers.
# Ici, le programme parcourt tous les disques ; robocopy /L (liste sans rien copier) avec une taille minimale : ~20 s pour C:.
$disques = @()
if ($norm -match '^(tout )?(l.|mon |le |du )?(ordinateur|ordi|pc|disques?( durs?)?|tout|partout|tous les disques|machine)$') {
    $disques = @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Used -gt 0 -and $_.Root -match '^[A-Z]:\\$' } | ForEach-Object { $_.Root })
} elseif ($d -match '^([A-Za-z]):?\\?$' -or $norm -match '^(disque|lecteur) ([a-z]):?$') {
    $lettre = if ($d -match '^([A-Za-z]):?\\?$') { $Matches[1] } else { $null }; if (-not $lettre -and $norm -match '^(disque|lecteur) ([a-z])') { $lettre = $Matches[2] }
    if (Test-Path -LiteralPath "$($lettre.ToUpper()):\") { $disques = @("$($lettre.ToUpper()):\") }
}
if ($disques.Count) {
    Write-Output "Dossier : tout l'ordinateur ($($disques -join ', '), avec les sous-dossiers) ; filtre : $Filtre"
    switch -Regex ($Operation.ToLower()) {
        'taille|poids|place' {
            foreach ($r in $disques) { $p = Get-PSDrive -Name $r.Substring(0, 1); Write-Output "RÉSULTAT : disque $r : $(Taille ([double]$p.Used)) utilisés, $(Taille ([double]$p.Free)) libres." }
        }
        'gros|lourd' {
            $oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
            $ancien = [Console]::OutputEncoding; try { [Console]::OutputEncoding = $oem } catch {}
            $trouves = @()
            foreach ($min in 1GB, 100MB, 10MB, 1MB) {   # seuil qui baisse si le disque (ou le filtre) n'a pas assez de gros fichiers
                $trouves = Filtrer @(foreach ($r in $disques) {
                    robocopy $r 'C:\__oota_rien__' /L /S /NJH /NJS /BYTES /FP /NC /NDL /XJ /R:0 /W:0 "/MIN:$([int64]$min)" | ForEach-Object {
                        if ($_ -match '^\s*(\d+)\s+(\S.*)$') { [pscustomobject]@{ Length = [int64]$Matches[1]; FullName = $Matches[2].Trim(); Name = (Split-Path $Matches[2].Trim() -Leaf) } } }
                })
                if ($trouves.Count -ge $Nombre) { break }
            }
            try { [Console]::OutputEncoding = $ancien } catch {}
            $x = @($trouves | Sort-Object Length -Descending | Select-Object -First $Nombre)
            if (-not $x.Count) { Write-Output 'RÉSULTAT : aucun fichier.' } else {
                Write-Output "RÉSULTAT : le plus gros est $($x[0].Name) ($(Taille $x[0].Length))."
                $x | ForEach-Object { $note = if ($_.Name -match '^(pagefile|hiberfil|swapfile)\.sys$') { ' [fichier de Windows : mémoire virtuelle ou veille prolongée, ne se supprime pas à la main]' } elseif ($_.FullName -match '\\\.ollama\\models\\') { " [modèle d'IA d'Ollama, utilisé par oOTA]" } else { '' }; Write-Output "  - $($_.Name) : $(Taille $_.Length) ($($_.FullName))$note" }
            }
        }
        default { Write-Output "ÉCHEC : sur tout l'ordinateur, l'outil sait faire « plus-gros » et « taille ». Pour « $Operation », indique un dossier (Images, Téléchargements, Documents… ou un chemin)."; exit 1 }
    }
    exit 0
}

$chemin = $null
foreach ($k in $connus.Keys) { if ($norm -match $k) { $chemin = $connus[$k]; break } }
if (-not $chemin -and (Test-Path -LiteralPath $d -PathType Container)) { $chemin = (Resolve-Path -LiteralPath $d).Path }
# 28/11/2026 (soir, rejeu des vraies demandes) : « Documents/essai oOTA 22-11 » -> introuvable, alors que le dossier existe : un nom
# courant SUIVI d'un sous-dossier (« Documents\x », « Bureau/x », « mes documents\x ») n'était reconnu qu'écrit seul.
if (-not $chemin -and $d -match '[\\/]' -and $d -notmatch '^[A-Za-z]:') {
    $parts = @(($d -replace '/', '\').Split('\') | Where-Object { $_.Trim() })
    $tete = ($parts[0].Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() -replace '^(mon|ma|mes|le|la|les|dossier|repertoire)\s+', ''
    foreach ($k in $connus.Keys) { if ($tete -match $k) { $essai = Join-Path $connus[$k] (($parts | Select-Object -Skip 1) -join '\'); if (Test-Path -LiteralPath $essai -PathType Container) { $chemin = (Resolve-Path -LiteralPath $essai).Path }; break } }
}
if (-not $chemin) {
    $loc = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'localiser.ps1') -Quoi $d -Rapide 2>$null | Out-String)
    if ($loc -match 'MEILLEUR RÉSULTAT : (.+?)\s+\(dossier') { $chemin = $Matches[1].Trim() }
}
if (-not $chemin -or -not (Test-Path -LiteralPath $chemin -PathType Container)) { Write-Output "ÉCHEC : dossier « $Dossier » introuvable. Donne son chemin complet, ou un nom comme Téléchargements, Images, Bureau, Documents, projet oOTA."; exit 1 }

# 1 bis) 22/11/2026 (test en vrai) : « et dans mon ancien pc ya quoi comme dossiers ? » -> aucun outil ne listait des DOSSIERS
# (« lister » donne des fichiers) : Goose a tourné plus de 5 min, et le juge a refusé sa liste. Les sous-dossiers directs, avec le
# nombre d'éléments de chacun, sont donnés par le programme en quelques secondes (sans parcourir tout l'arbre).
if ($Operation -match '^(sous-)?dossiers?$') {
    $sous = @(Get-ChildItem -LiteralPath $chemin -Directory -Force -ErrorAction SilentlyContinue | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::Hidden) } | Sort-Object Name)
    $nbFich = @(Get-ChildItem -LiteralPath $chemin -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' }).Count
    Write-Output "Dossier : $chemin (seulement ce qu'il contient directement)"
    Write-Output "RÉSULTAT : $($sous.Count) sous-dossier(s) et $nbFich fichier(s) directement dedans."
    foreach ($s in ($sous | Select-Object -First 40)) { $n = @(Get-ChildItem -LiteralPath $s.FullName -Force -ErrorAction SilentlyContinue).Count; Write-Output "  - $($s.Name)  ($n élément(s) dedans)" }
    if ($sous.Count -gt 40) { Write-Output "  … et $($sous.Count - 40) autre(s)." }
    exit 0
}

# 2) les fichiers
$recurse =$SousDossiers -match '^(oui|true|1|yes|o)$'
$fichiers = Filtrer @(Get-ChildItem -LiteralPath $chemin -File -Force -Recurse:$recurse -ErrorAction SilentlyContinue)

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
    '^contien|^cherche|^mot' {
        if (-not $Texte.Trim()) { Write-Output "ÉCHEC : dis quel mot chercher (-Texte)."; exit 1 }
        $mot = $Texte.Trim().Trim('"', "'", '«', '»').Trim()
        $re = '(?i)' + [regex]::Escape($mot)
        if (-not $recurse) { $fichiers = Filtrer @(Get-ChildItem -LiteralPath $chemin -File -Force -Recurse -ErrorAction SilentlyContinue | Select-Object -First 3000) }   # un mot se cherche aussi dans les sous-dossiers
        $trouves = @()
        foreach ($x in $fichiers) {
            if ($x.Length -gt 20MB) { continue }
            $contenu = $null
            if ($x.Extension -match '^\.(txt|md|csv|tsv|log|json|xml|html?|css|js|ps1|py|ini|cfg|yml|yaml|rtf|srt)$') { try { $contenu = [IO.File]::ReadAllText($x.FullName) } catch {} }
            elseif ($x.Extension -eq '.docx') {
                try { Add-Type -AssemblyName System.IO.Compression.FileSystem; $z = [IO.Compression.ZipFile]::OpenRead($x.FullName)
                      $e = $z.Entries | Where-Object { $_.FullName -eq 'word/document.xml' }; if ($e) { $r = New-Object IO.StreamReader($e.Open()); $contenu = ($r.ReadToEnd() -replace '</w:p>', "`n" -replace '<[^>]+>', ''); $r.Close() }; $z.Dispose() } catch {}
            }
            if ($contenu -and $contenu -match $re) {
                $ligne = @($contenu -split "`r?`n" | Where-Object { $_ -match $re } | Select-Object -First 1)[0].Trim()
                if ($ligne.Length -gt 160) { $ligne = $ligne.Substring(0, 160) + '…' }
                $trouves += [pscustomobject]@{ f = $x; ligne = $ligne }
            }
        }
        if (-not $trouves.Count) { Write-Output "RÉSULTAT : aucun fichier ne contient « $mot » (fichiers texte, pages, .csv et Word lus ; les PDF et images ne sont pas lus ici)." }
        else {
            Write-Output "RÉSULTAT : $($trouves.Count) fichier(s) contiennent « $mot »."
            $trouves | Select-Object -First ([math]::Max($Nombre, 10)) | ForEach-Object { Write-Output "  - $($_.f.Name) ($($_.f.FullName)) : « $($_.ligne) »" }
        }
    }
    default { Write-Output "ÉCHEC : opération « $Operation » inconnue (compter, plus-gros, plus-recent, plus-ancien, taille, lister, dossiers, contient)."; exit 1 }
}
exit 0
