# Fichiers en masse (idée n°62, 21/11/2026) : renommer par lot, déplacer, compresser en zip, décompresser.
# Les arguments s'écrivent « nom=valeur » (un argument vide ne décale jamais les autres) :
#   fichiers-en-masse.ps1 plan  renommer     source=Images  filtre=photos  cible="Vacances 2024"   -> PLAN montré, rien ne bouge
#   fichiers-en-masse.ps1 faire renommer     source=Images  …                                      -> fait EXACTEMENT le dernier plan (après l'accord)
#   fichiers-en-masse.ps1 plan  deplacer     source=Téléchargements filtre=*.pdf cible="Documents\Factures"
#   fichiers-en-masse.ps1 faire compresser   source="Documents\Factures" [cible=nom.zip]           -> nouveau zip, les originaux restent
#   fichiers-en-masse.ps1 faire decompresser source=archive.zip [cible=dossier]                     -> nouveau dossier, rien n'est écrasé
#   fichiers-en-masse.ps1 annuler                                                                    -> remet comme avant le dernier renommage / déplacement
# Modèles pour renommer (cible) : « Vacances 2024 » -> « Vacances 2024 - 001.jpg » (dans l'ordre des dates) ; « remplacer:IMG_=>Photo_ » ;
#   « prefixe:2024 » ; « suffixe:copie » ; « date » (« 2024-07-14 nom.jpg ») ; « minuscules ».
# Règles : jamais écraser un fichier (conflit = laissé et signalé), jamais à travers un lien de dossier, journal d'annulation.
# Preuve (verdict_ok) : « FAIT : … vérifié » n'est écrit qu'après avoir contrôlé chaque fichier à sa nouvelle place.
param([string]$Action = '', [string]$Operation = '', [Parameter(ValueFromRemainingArguments = $true)][string[]]$Reste)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$p = @{ source = ''; filtre = ''; cible = '' }
foreach ($a in @($Reste)) { if ($a -match '^(\w+)=(.*)$' -and $p.ContainsKey($Matches[1].ToLower())) { $p[$Matches[1].ToLower()] = $Matches[2].Trim().Trim('"', "'") } }
$etat = if ($env:OOTA_MASSE_ETAT) { $env:OOTA_MASSE_ETAT } else { Join-Path $env:LOCALAPPDATA 'oOTA\masse' }
New-Item -ItemType Directory -Force $etat | Out-Null
$fPlan = Join-Path $etat 'plan.json'; $fDernier = Join-Path $etat 'derniere-operation.json'
$racine = Split-Path $PSScriptRoot
$u = $env:USERPROFILE
# Téléchargements : l'emplacement choisi dans Windows (il peut être sur un autre disque, ex. D:\Téléchargements depuis le 22/11/2026)
$dl = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
if (-not $dl -or -not (Test-Path -LiteralPath $dl)) { $dl = "$u\Downloads" }
$Action =$Action.ToLower().Trim(); $Operation = ($Operation.ToLower().Trim() -replace 'é', 'e')
function Ecrire-Json($obj, $f) { [IO.File]::WriteAllText($f, ($obj | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $false)) }
function Lire-Json($f) { if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | ConvertFrom-Json } }

# Dossier : noms courants (Images, Téléchargements…), chemin complet, chemin relatif à un nom courant (« Documents\Factures »), puis localiser.ps1
$connus = [ordered]@{ '^(telechargements?|downloads?)$' = $dl; '^(images?|photos?|pictures?)$' = "$u\Pictures"; '^(bureau|desktop)$' = "$u\Desktop"
    '^(documents?)$' = "$u\Documents"; '^(videos?)$' = "$u\Videos"; '^(musiques?|music)$' = "$u\Music"; '^((projet )?oota)$' = $racine }
function Sans-Accents([string]$s) { ($s.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() }
function Chemin-Connu([string]$d) {
    $n = Sans-Accents $d.Trim() -replace '^(mon|ma|mes|le|la|les|dossier)\s+', '' -replace '^(mon|ma|mes|le|la|les|dossier)\s+', ''
    foreach ($k in $connus.Keys) { if ($n -match $k) { return $connus[$k] } }
    $tete, $suite = ($d.Trim() -split '[\\/]', 2)
    if ($suite) { $base = Chemin-Connu $tete; if ($base -and $base -ne $tete) { return (Join-Path $base $suite) } }
    return $null
}
function Trouver-Dossier([string]$d) {
    if (-not $d) { return $null }
    $c = Chemin-Connu $d; if ($c -and (Test-Path -LiteralPath $c -PathType Container)) { return $c }
    if (Test-Path -LiteralPath $d -PathType Container) { return (Resolve-Path -LiteralPath $d).Path }
    $loc = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'localiser.ps1') -Quoi $d -Rapide 2>$null | Out-String)
    if ($loc -match 'MEILLEUR RÉSULTAT : (.+?)\s+\(dossier') { return $Matches[1].Trim() }
    return $null
}
$categories = @{ 'photos' = '\.(jpe?g|png|gif|bmp|heic|webp|tiff?|raw|cr2|nef)$'; 'images' = '\.(jpe?g|png|gif|bmp|heic|webp|tiff?|svg)$'
    'videos' = '\.(mp4|mkv|avi|mov|wmv|webm|m4v|flv)$'; 'musiques' = '\.(mp3|wav|flac|m4a|ogg|aac|wma)$'; 'documents' = '\.(pdf|docx?|odt|txt|md|rtf|xlsx?|ods|pptx?|odp|csv)$' }
function Filtrer($liste, [string]$filtre) {
    $f = (Sans-Accents $filtre).Trim()
    if (-not $f -or $f -in 'tout', 'tous', '*', '*.*') { return @($liste) }
    $cat = if ($categories.ContainsKey($f)) { $f } elseif ($categories.ContainsKey($f.TrimEnd('s'))) { $f.TrimEnd('s') } elseif ($categories.ContainsKey("$f" + 's')) { "$f" + 's' } else { '' }
    if ($cat) { return @($liste | Where-Object { $_.Name -match $categories[$cat] }) }
    if ($f -match '^\.?(pdf|jpe?g|png|docx?|xlsx?|txt|mp3|mp4|zip|csv|pptx?|gif|heic|mov)$') { $f = "*.$($Matches[1])" }
    if ($f -notmatch '[*?]') { $f = "*$f*" }
    return @($liste | Where-Object { (Sans-Accents $_.Name) -like $f })
}
function Taille([double]$o) { if ($o -ge 1GB) { '{0:N1} Go' -f ($o / 1GB) } elseif ($o -ge 1MB) { '{0:N1} Mo' -f ($o / 1MB) } else { '{0:N0} Ko' -f [math]::Max(1, $o / 1KB) } }
# $liberes : fichiers du lot qui vont changer de nom : leur nom actuel sera libre (renommage en deux temps dans « faire »)
function Nom-Libre([string]$dossier, [string]$nom, $pris, $liberes = $null) {
    $b = [IO.Path]::GetFileNameWithoutExtension($nom); $e = [IO.Path]::GetExtension($nom); $c = $nom; $i = 2
    while (((Test-Path -LiteralPath (Join-Path $dossier $c)) -and -not ($liberes -and $liberes.Contains((Join-Path $dossier $c).ToLower()))) -or ($pris -and $pris.Contains((Join-Path $dossier $c).ToLower()))) { $c = "$b ($i)$e"; $i++ }
    return $c
}

# ---------------- annuler ----------------
if ($Action -eq 'annuler') {
    $der = Lire-Json $fDernier
    if (-not $der -or -not @($der.faits).Count) { "RIEN À ANNULER : aucun renommage ni déplacement enregistré."; exit 0 }
    $ok = 0; $rate = @()
    # en deux temps, comme le renommage : un fichier du lot peut occuper l'ancien nom d'un autre
    $provisoires = @()
    foreach ($x in @($der.faits)) {
        if (-not (Test-Path -LiteralPath $x.vers)) { $rate += "$(Split-Path $x.vers -Leaf) (plus à sa place)"; continue }
        $tmp = "$($x.vers).oota-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
        try { Move-Item -LiteralPath $x.vers -Destination $tmp -ErrorAction Stop; $provisoires += [pscustomobject]@{ de = $x.de; tmp = $tmp; vers = $x.vers } } catch { $rate += "$(Split-Path $x.vers -Leaf) ($($_.Exception.Message))" }
    }
    foreach ($x in $provisoires) {
        if (Test-Path -LiteralPath $x.de) { Move-Item -LiteralPath $x.tmp -Destination $x.vers; $rate += "$(Split-Path $x.vers -Leaf) (son ancien nom est repris par un autre fichier : rien n'est écrasé)"; continue }
        try { New-Item -ItemType Directory -Force (Split-Path $x.de) | Out-Null; Move-Item -LiteralPath $x.tmp -Destination $x.de -ErrorAction Stop; $ok++ }
        catch { Move-Item -LiteralPath $x.tmp -Destination $x.vers -ErrorAction SilentlyContinue; $rate += "$(Split-Path $x.vers -Leaf) ($($_.Exception.Message))" }
    }
    $verifies = @(@($der.faits) | Where-Object { Test-Path -LiteralPath $_.de }).Count
    # les fichiers pas remis restent dans le journal : « annule » peut être redemandé
    $restent = @(@($der.faits) | Where-Object { Test-Path -LiteralPath $_.vers } | Where-Object { -not (Test-Path -LiteralPath $_.de) })
    if ($rate.Count -and $restent.Count) { Ecrire-Json ([pscustomobject]@{ operation = $der.operation; date = $der.date; faits = $restent }) $fDernier }
    else { Remove-Item -LiteralPath $fDernier -ErrorAction SilentlyContinue }
    if ($rate.Count) { "Pas remis : $($rate.Count) : $(($rate | Select-Object -First 5) -join ' ; ')" }
    if ($ok -and $verifies -ge $ok) { "FAIT : annulation vérifiée : $ok fichier(s) remis comme avant ($($der.operation) du $($der.date))." } else { "ÉCHEC : rien n'a pu être remis comme avant." }
    exit 0
}
if ($Action -notin 'plan', 'faire') { "ERREUR : action inconnue « $Action » (plan, faire ou annuler)"; exit 1 }
if ($Operation -notin 'renommer', 'deplacer', 'compresser', 'decompresser') { "ERREUR : opération inconnue « $Operation » (renommer, deplacer, compresser, decompresser)"; exit 1 }

# ---------------- compresser / décompresser : crée du NOUVEAU, ne touche à rien d'existant ----------------
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
if ($Operation -eq 'compresser') {
    $src = Trouver-Dossier $p.source
    $fichiers = @()
    if ($src) { $fichiers = Filtrer @(Get-ChildItem -LiteralPath $src -File -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch '\\\.git\\' }) $p.filtre }
    elseif (Test-Path -LiteralPath $p.source -PathType Leaf) { $f1 = Get-Item -LiteralPath $p.source; $src = $f1.DirectoryName; $fichiers = @($f1) }
    else { "ÉCHEC : « $($p.source) » introuvable (ni dossier ni fichier). Donne un nom comme Documents, Images, ou un chemin complet."; exit 1 }
    if (-not $fichiers.Count) { "RIEN À FAIRE : aucun fichier$(if ($p.filtre) { " « $($p.filtre) »" }) dans $src."; exit 0 }
    $total = ($fichiers | Measure-Object Length -Sum).Sum
    $nomZip = if ($p.cible) { ($p.cible -replace '\.zip$', '') + '.zip' } else { (Split-Path $src -Leaf) + '.zip' }
    $dossierZip = if ([IO.Path]::IsPathRooted($nomZip)) { Split-Path $nomZip } else { Split-Path $src }
    $zip = Join-Path $dossierZip (Nom-Libre $dossierZip (Split-Path $nomZip -Leaf) $null)
    if ($Action -eq 'plan') { "PLAN (rien n'a été fait) : compresser $($fichiers.Count) fichier(s) ($(Taille $total)) de $src dans $zip"; exit 0 }
    $z = [IO.Compression.ZipFile]::Open($zip, 'Create')
    try { foreach ($f in $fichiers) { $rel = $f.FullName.Substring($src.TrimEnd('\').Length + 1); [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f.FullName, $rel, 'Optimal') } } finally { $z.Dispose() }
    $r = [IO.Compression.ZipFile]::OpenRead($zip); $n = @($r.Entries | Where-Object { $_.Name }).Count; $r.Dispose()
    if ($n -ne $fichiers.Count) { "ÉCHEC : le zip contient $n fichier(s) au lieu de $($fichiers.Count) ($zip)"; exit 1 }
    "FAIT : zip créé et vérifié : $zip ($n fichiers, $(Taille $total) -> $(Taille (Get-Item -LiteralPath $zip).Length)). Les originaux n'ont pas bougé."
    exit 0
}
if ($Operation -eq 'decompresser') {
    $zipF = if (Test-Path -LiteralPath $p.source -PathType Leaf) { (Resolve-Path -LiteralPath $p.source).Path } else { $null }
    if (-not $zipF) {
        $cand = @(foreach ($d in $dl, "$u\Desktop", "$u\Documents") { Get-ChildItem -LiteralPath $d -Filter *.zip -File -Recurse -Depth 2 -ErrorAction SilentlyContinue })
        $nom = (Sans-Accents ($p.source -replace '\.zip$', '')).Trim()
        $cand = @($cand | Where-Object { -not $nom -or $nom -match '^(le |mon )?(dernier|zip)' -or (Sans-Accents $_.BaseName) -like "*$nom*" } | Sort-Object LastWriteTime -Descending)
        if (-not $cand.Count) { "ÉCHEC : je ne trouve pas le zip « $($p.source) » (Téléchargements, Bureau, Documents). Donne son nom exact ou son chemin complet."; exit 1 }
        if ($cand.Count -gt 1 -and $nom -notmatch '^(le |mon )?dernier') { "À PRÉCISER : plusieurs zip correspondent (le plus récent en premier) :"; $cand | Select-Object -First 5 | ForEach-Object { "- $($_.FullName)" }; exit 0 }
        $zipF = $cand[0].FullName
    }
    $base = if ($p.cible) { $p.cible } else { Join-Path (Split-Path $zipF) ([IO.Path]::GetFileNameWithoutExtension($zipF)) }
    if (-not [IO.Path]::IsPathRooted($base)) { $c = Chemin-Connu $base; $base = if ($c) { $c } else { Join-Path (Split-Path $zipF) $base } }
    $dest = Join-Path (Split-Path $base) (Nom-Libre (Split-Path $base) (Split-Path $base -Leaf) $null)
    $r = [IO.Compression.ZipFile]::OpenRead($zipF)
    try {
        $entrees = @($r.Entries | Where-Object { $_.Name })
        if ($Action -eq 'plan') { "PLAN (rien n'a été fait) : décompresser $($entrees.Count) fichier(s) de $zipF dans le nouveau dossier $dest"; exit 0 }
        New-Item -ItemType Directory -Force $dest | Out-Null
        $racineDest = [IO.Path]::GetFullPath($dest).TrimEnd('\') + '\'
        foreach ($e in $entrees) {
            $cibleE = [IO.Path]::GetFullPath((Join-Path $dest $e.FullName))
            if (-not $cibleE.StartsWith($racineDest, [StringComparison]::OrdinalIgnoreCase)) { continue }   # un zip piégé (« ..\ ») ne sort jamais du dossier
            New-Item -ItemType Directory -Force (Split-Path $cibleE) | Out-Null
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $cibleE, $false)
        }
    } finally { $r.Dispose() }
    $n = @(Get-ChildItem -LiteralPath $dest -File -Recurse -Force).Count
    if ($n -lt $entrees.Count) { "ÉCHEC : $n fichier(s) sortis sur $($entrees.Count) ($dest)"; exit 1 }
    "FAIT : zip décompressé et vérifié : $n fichier(s) dans $dest. Le zip n'a pas été modifié."
    exit 0
}

# ---------------- renommer / déplacer : PLAN d'abord, puis exactement ce plan ----------------
if ($Action -eq 'faire') {
    $plan = Lire-Json $fPlan
    if (-not $plan -or $plan.operation -ne $Operation) { "ÉCHEC : il n'y a pas de plan de $Operation à faire : montre d'abord le plan (action plan), puis demande l'accord."; exit 1 }
    if (((Get-Date) - [datetime]$plan.date).TotalMinutes -gt 120) { "ÉCHEC : le plan date de plus de 2 h : refais le plan avant (les fichiers ont pu changer)."; exit 1 }
    $faits = @(); $rate = @()
    $etapes = @($plan.etapes)
    # Renommer en deux temps : un fichier du lot peut prendre le nom actuel d'un autre (« Vacances - 001.jpg »). D'abord un nom provisoire
    # pour tous, puis le nom final ; un fichier qui ne peut pas aller au bout reprend son ancien nom.
    if ($Operation -eq 'renommer') {
        $provisoires = @()
        foreach ($x in $etapes) {
            if (-not (Test-Path -LiteralPath $x.de)) { $rate += "$(Split-Path $x.de -Leaf) (n'existe plus)"; continue }
            $tmp = "$($x.de).oota-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
            try { Move-Item -LiteralPath $x.de -Destination $tmp -ErrorAction Stop; $provisoires += [pscustomobject]@{ de = $x.de; tmp = $tmp; vers = $x.vers } } catch { $rate += "$(Split-Path $x.de -Leaf) ($($_.Exception.Message))" }
        }
        foreach ($x in $provisoires) {
            if (Test-Path -LiteralPath $x.vers) {
                # ancien nom déjà redonné à un autre fichier du lot : nom libre voisin, noté pour l'annulation
                if (Test-Path -LiteralPath $x.de) { $libre = Join-Path (Split-Path $x.de) (Nom-Libre (Split-Path $x.de) (Split-Path $x.de -Leaf) $null); Move-Item -LiteralPath $x.tmp -Destination $libre; $faits += [pscustomobject]@{ de = $x.de; vers = $libre } }
                else { Move-Item -LiteralPath $x.tmp -Destination $x.de }
                $rate += "$(Split-Path $x.vers -Leaf) (le nom est déjà pris : rien n'est écrasé)"; continue
            }
            try { Move-Item -LiteralPath $x.tmp -Destination $x.vers -ErrorAction Stop; $faits += [pscustomobject]@{ de = $x.de; vers = $x.vers } }
            catch { Move-Item -LiteralPath $x.tmp -Destination $x.de -ErrorAction SilentlyContinue; $rate += "$(Split-Path $x.de -Leaf) ($($_.Exception.Message))" }
        }
        $etapes = @()
    }
    foreach ($x in $etapes) {
        if (-not (Test-Path -LiteralPath $x.de)) { $rate += "$(Split-Path $x.de -Leaf) (n'existe plus)"; continue }
        if (Test-Path -LiteralPath $x.vers) { $rate += "$(Split-Path $x.vers -Leaf) (le nom est déjà pris : rien n'est écrasé)"; continue }
        try { New-Item -ItemType Directory -Force (Split-Path $x.vers) | Out-Null; Move-Item -LiteralPath $x.de -Destination $x.vers -ErrorAction Stop; $faits += [pscustomobject]@{ de = $x.de; vers = $x.vers } }
        catch { $rate += "$(Split-Path $x.de -Leaf) ($($_.Exception.Message))" }
    }
    if ($faits.Count) { Ecrire-Json ([pscustomobject]@{ operation = $Operation; date = (Get-Date).ToString('dd/MM/yyyy HH:mm'); faits = $faits }) $fDernier }
    Remove-Item -LiteralPath $fPlan -ErrorAction SilentlyContinue
    $nouveaux = @($faits | ForEach-Object { $_.vers.ToLower() })   # l'ancien nom peut être repris par un autre fichier du lot
    $verifies = @($faits | Where-Object { (Test-Path -LiteralPath $_.vers) -and (-not (Test-Path -LiteralPath $_.de) -or $nouveaux -contains $_.de.ToLower()) }).Count
    $verbe = if ($Operation -eq 'renommer') { 'renommé(s)' } else { 'déplacé(s)' }
    $faits | Select-Object -First 5 | ForEach-Object { "- $(Split-Path $_.de -Leaf) -> $($_.vers)" }
    if ($faits.Count -gt 5) { "- … et $($faits.Count - 5) autre(s)" }
    if ($rate.Count) { "Pas fait : $($rate.Count) : $(($rate | Select-Object -First 5) -join ' ; ')" }
    if ($verifies -and $verifies -eq $faits.Count) { "FAIT : $verifies fichier(s) $verbe, vérifié(s) un par un. Pour revenir en arrière : « annule »." }
    elseif ($faits.Count) { "ÉCHEC : $($faits.Count) déplacé(s) mais seulement $verifies retrouvé(s) à leur nouvelle place." }
    else { "ÉCHEC : aucun fichier $verbe." }
    exit 0
}
# plan
# 21/11/2026 (banc c62) : « renomme les photos du dossier Images en Vacances » -> le 4B a mis source="Images en Vacances", cible vide.
# La phrase entière dans « source » se découpe ici : « X en Y » (renommer) ou « X dans / vers Y » (déplacer), si X est un vrai dossier.
if (-not $p.cible -and $p.source) {
    $sep = if ($Operation -eq 'renommer') { '\s+(?:en|sous le nom(?: de)?|comme)\s+' } else { '\s+(?:dans|vers|jusque dans)\s+(?:le dossier\s+)?' }
    $mm = [regex]::Match($p.source, "(?i)^(.+?)$sep(.+)$")
    if ($mm.Success -and (Trouver-Dossier $mm.Groups[1].Value.Trim())) { $p.source = $mm.Groups[1].Value.Trim(); $p.cible = $mm.Groups[2].Value.Trim().Trim('«', '»', ' ') }
}
$src = Trouver-Dossier $p.source
if (-not $src) { "ÉCHEC : dossier « $($p.source) » introuvable. Donne un nom comme Images, Téléchargements, Documents, ou un chemin complet."; exit 1 }
if ($src -match '^[A-Za-z]:\\?$|^[A-Za-z]:\\(Windows|Program Files|Program Files \(x86\)|ProgramData)(\\|$)' -or $src -eq $u) { "REFUS : je ne renomme ni ne déplace en masse dans $src (dossier de Windows ou racine) : choisis un dossier précis."; exit 1 }
$fichiers = @(Filtrer @(Get-ChildItem -LiteralPath $src -File -Force -ErrorAction SilentlyContinue | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::Hidden) }) $p.filtre | Sort-Object LastWriteTime, Name)
if (-not $fichiers.Count) { "RIEN À FAIRE : aucun fichier$(if ($p.filtre) { " « $($p.filtre) »" }) directement dans $src."; exit 0 }
$etapes = @(); $pris = New-Object 'System.Collections.Generic.HashSet[string]'
if ($Operation -eq 'renommer') {
    $m = $p.cible
    if (-not $m) { "ÉCHEC : dis comment les renommer (ex. « Vacances 2024 », « remplacer:IMG_=>Photo_ », « date », « prefixe:2024 »)."; exit 1 }
    # 23/11/2026 (n°214) : « remplacer:2026-11-22 = » (le 4B oublie le « > ») veut dire « remplacer:2026-11-22 => » (enlever ce morceau)
    $m = $m -replace '^\s*(renommer|deplacer|déplacer|cible)\s*[:=]\s*', ''   # n°215 : « renommer:remplacer:… » (le 4B répète l'opération) -> « remplacer:… »
    if ($m -match '^remplacer:([^=]+?)\s*=(?!>)\s*(.*)$') { $m = "remplacer:$($Matches[1])=>$($Matches[2])" }
    $largeur = [math]::Max(3, "$($fichiers.Count)".Length); $i = 0
    $liberes = New-Object 'System.Collections.Generic.HashSet[string]'; foreach ($f in $fichiers) { [void]$liberes.Add($f.FullName.ToLower()) }
    foreach ($f in $fichiers) {
        $i++; $b = $f.BaseName; $e = $f.Extension
        $nouveau = switch -Regex ($m) {
            '^(remplacer:)?(.+?)\s*=>\s*(.*)$' { (($b.Replace($Matches[2], $Matches[3])).Trim() -replace '\s{2,}', ' ') + $e; break }   # n°214 : « 2026-11-22 note 1 » sans la date = « note 1 », pas « ␣note 1 »
            '^prefixe:(.+)$' { "$($Matches[1].Trim()) $b$e"; break }
            '^suffixe:(.+)$' { "$b $($Matches[1].Trim())$e"; break }
            '^date$' { "$($f.LastWriteTime.ToString('yyyy-MM-dd')) $b$e"; break }
            '^minuscules$' { $f.Name.ToLower(); break }
            default { "$m - $(([string]$i).PadLeft($largeur, '0'))$e" }
        }
        $nouveau = $nouveau -replace '[\\/:*?"<>|]', '-'
        if ($nouveau -eq $f.Name) { [void]$liberes.Remove($f.FullName.ToLower()); [void]$pris.Add($f.FullName.ToLower()); continue }
        $nouveau = Nom-Libre $src $nouveau $pris $liberes; [void]$pris.Add((Join-Path $src $nouveau).ToLower())
        $etapes += [pscustomobject]@{ de = $f.FullName; vers = (Join-Path $src $nouveau) }
    }
} else {
    if (-not $p.cible) { "ÉCHEC : dis où les déplacer (ex. Documents\Factures, ou un chemin complet)."; exit 1 }
    $dest = Chemin-Connu $p.cible
    if (-not $dest) { $dest = if ([IO.Path]::IsPathRooted($p.cible)) { $p.cible } else { $t = Trouver-Dossier $p.cible; if ($t) { $t } else { Join-Path $src $p.cible } } }
    if ($dest.TrimEnd('\') -eq $src.TrimEnd('\')) { "RIEN À FAIRE : la destination est le même dossier."; exit 0 }
    foreach ($f in $fichiers) { $n = Nom-Libre $dest $f.Name $pris; [void]$pris.Add((Join-Path $dest $n).ToLower()); $etapes += [pscustomobject]@{ de = $f.FullName; vers = (Join-Path $dest $n) } }
}
if (-not $etapes.Count) { "RIEN À FAIRE : les noms sont déjà comme demandé."; exit 0 }
Ecrire-Json ([pscustomobject]@{ operation = $Operation; date = (Get-Date).ToString('o'); source = $src; etapes = $etapes }) $fPlan
$total = ($fichiers | Measure-Object Length -Sum).Sum
"PLAN (rien n'a été fait) : $(if ($Operation -eq 'renommer') { 'renommer' } else { 'déplacer' }) $($etapes.Count) fichier(s) de $src$(if ($Operation -eq 'deplacer') { " vers $dest$(if (-not (Test-Path -LiteralPath $dest)) { ' (nouveau dossier, il sera créé)' })" }) ($(Taille $total)) :"
$etapes | Select-Object -First 8 | ForEach-Object { "- $(Split-Path $_.de -Leaf) -> $(if ($Operation -eq 'renommer') { Split-Path $_.vers -Leaf } else { $_.vers })" }
if ($etapes.Count -gt 8) { "- … et $($etapes.Count - 8) autre(s)" }
"Rien n'est écrasé ; tout pourra être annulé (« annule »)."
