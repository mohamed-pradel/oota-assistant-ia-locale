# Nettoyer le PC (idée n°57, 21/11/2026) : fichiers temporaires, caches des navigateurs, corbeille.
# Seulement des dossiers que Windows et les navigateurs recréent tout seuls ; jamais un document de l'utilisateur.
#   nettoyer-pc.ps1 mesurer [temp,caches,corbeille]   -> simulation : ce qui peut être libéré, RIEN n'est supprimé
#   nettoyer-pc.ps1 nettoyer [temp,caches,corbeille]  -> supprime (après l'accord de l'utilisateur), place libre mesurée avant / après
# Par défaut : temp + caches. La corbeille seulement si on la nomme (c'est la dernière chance de récupérer un fichier).
# Preuve de réussite (verdict_ok dans outils.json) : la ligne « FAIT : … libérés » n'est écrite que si la place libre mesurée a vraiment changé.
param([string]$Action = 'mesurer', [string]$Quoi = '', [int]$AgeHeures = 24, [string]$RacineTest = '')   # -RacineTest : tests seulement (ce dossier remplace TEMP, ni caches ni corbeille)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$Action = $Action.ToLower().Trim()
if ($Action -notin 'mesurer', 'nettoyer') { "ERREUR : action inconnue « $Action » (mesurer ou nettoyer)"; exit 1 }
$choix = @(($Quoi -split '[,; ]+') | Where-Object { $_ } | ForEach-Object { $_.ToLower() })
if (-not $choix.Count -or 'tout' -in $choix) { $choix = @('temp', 'caches') + $(if ('tout' -in $choix -and 'corbeille' -in $choix) { 'corbeille' } else { @() }) }
$limite = (Get-Date).AddHours(-$AgeHeures)

function Taille([double]$o) { if ($o -ge 1GB) { '{0:N1} Go' -f ($o / 1GB) } elseif ($o -ge 1MB) { '{0:N0} Mo' -f ($o / 1MB) } else { '{0:N0} Ko' -f ($o / 1KB) } }
function Libre-C { [double](Get-PSDrive C).Free }

# Parcours sans jamais suivre une jonction / un lien de dossier (il pourrait mener hors du cache, vers des documents)
function Fichiers([string]$racine) {
    $pile = New-Object System.Collections.Stack; $pile.Push($racine)
    while ($pile.Count) {
        $d = $pile.Pop()
        try { $info = New-Object IO.DirectoryInfo $d; if ($d -ne $racine -and ($info.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue } } catch { continue }
        try { foreach ($f in $info.EnumerateFiles()) { $f } } catch {}
        try { foreach ($s in $info.EnumerateDirectories()) { if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $pile.Push($s.FullName) } } } catch {}
    }
}
# Les sous-dossiers, avec la même règle (jamais à travers une jonction)
function Dossiers([string]$racine) {
    $pile = New-Object System.Collections.Stack; $pile.Push((New-Object IO.DirectoryInfo $racine))
    while ($pile.Count) {
        $d = $pile.Pop()
        try { foreach ($s in $d.EnumerateDirectories()) { if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $s; $pile.Push($s) } } } catch {}
    }
}# Les dossiers temporaires d'outils en plein travail (Claude Code, oOTA, bancs) sont laissés : ils servent en ce moment même
$exclus = '(?i)\\(claude|oota[^\\]*|goose[^\\]*)(\\|$)'
$zones = [ordered]@{}
if ($RacineTest) { $choix = @('temp'); $exclus = '(?!)' }
if ('temp' -in $choix) { $zones['Fichiers temporaires (plus de ' + $AgeHeures + ' h)'] = @($(if ($RacineTest) { $RacineTest } else { $env:TEMP })) }
if ('caches' -in $choix) {
    $c = @()
    foreach ($nav in 'Microsoft\Edge', 'Google\Chrome', 'BraveSoftware\Brave-Browser') {
        $ud = Join-Path $env:LOCALAPPDATA "$nav\User Data"
        if (Test-Path $ud) { Get-ChildItem $ud -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(Default|Profile \d+)$' } | ForEach-Object { foreach ($s in 'Cache\Cache_Data', 'Code Cache', 'GPUCache') { $p = Join-Path $_.FullName $s; if (Test-Path $p) { $c += $p } } } }
    }
    $ff = Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'
    if (Test-Path $ff) { Get-ChildItem $ff -Directory -ErrorAction SilentlyContinue | ForEach-Object { $p = Join-Path $_.FullName 'cache2'; if (Test-Path $p) { $c += $p } } }
    $zones['Caches des navigateurs'] = $c
}

$avant = Libre-C
$lignes = @(); $totalPossible = 0
foreach ($nom in $zones.Keys) {
    $n = 0; $o = 0; $supprimes = 0; $libere = 0; $bloques = 0
    foreach ($r in $zones[$nom]) {
        foreach ($f in @(Fichiers $r)) {
            if ($f.FullName -match $exclus) { continue }
            if ($nom -like 'Fichiers temporaires*' -and $f.LastWriteTime -gt $limite) { continue }   # récent = peut-être en cours d'usage
            $n++; $o += $f.Length
            if ($Action -eq 'nettoyer') {
                try { $f.IsReadOnly = $false; $f.Delete(); $supprimes++; $libere += $f.Length } catch { $bloques++ }
            }
        }
        if ($Action -eq 'nettoyer') {   # dossiers vides laissés par la suppression (jamais la racine)
            @(Dossiers $r) | Where-Object { $_.FullName -notmatch $exclus } |
                Sort-Object { $_.FullName.Length } -Descending | ForEach-Object { try { if (-not $_.EnumerateFileSystemInfos().GetEnumerator().MoveNext()) { $_.Delete() } } catch {} }
        }
    }
    $totalPossible += $o
    if ($Action -eq 'mesurer') { $lignes += "- $nom : $(Taille $o) ($n fichiers)" }
    else { $lignes += "- $nom : $supprimes fichiers supprimés ($(Taille $libere))$(if ($bloques) { ", $bloques en cours d'utilisation laissés" })" }
}
# Corbeille : taille lue par Windows ; vidée seulement si elle est nommée
if ($RacineTest) { $corb = @(); $corbO = 0 } else {
$sh = New-Object -ComObject Shell.Application
$corb = @($sh.Namespace(10).Items()); $corbO = [double](($corb | ForEach-Object { $_.ExtendedProperty('Size') } | Measure-Object -Sum).Sum) }
if ('corbeille' -in $choix) {
    if ($Action -eq 'mesurer') { $lignes += "- Corbeille : $(Taille $corbO) ($($corb.Count) éléments)"; $totalPossible += $corbO }
    else { try { Clear-RecycleBin -Force -ErrorAction Stop; $lignes += "- Corbeille vidée : $($corb.Count) éléments ($(Taille $corbO))" } catch { $lignes += "- Corbeille : pas vidée ($($_.Exception.Message))" } }
} elseif (-not $RacineTest) { $lignes += "- Corbeille (pas touchée, à vider seulement si tu le demandes) : $(Taille $corbO) ($($corb.Count) éléments)" }

if ($Action -eq 'mesurer') {
    "SIMULATION : rien n'a été supprimé."
    $lignes
    "Total qui peut être libéré : $(Taille $totalPossible). Place libre sur C: : $(Taille $avant)."
    "Non compté : les fichiers temporaires de Windows et des mises à jour (droits administrateur), les fichiers de moins de $AgeHeures h, tes documents."
    exit 0
}
Start-Sleep -Milliseconds 500
$apres = Libre-C; $gain = $apres - $avant
$lignes
if ($gain -ge 1MB) { "FAIT : $(Taille $gain) libérés sur C: (place libre mesurée : $(Taille $avant) -> $(Taille $apres))." }
elseif ($gain -gt -50MB) { "RIEN À LIBÉRER : la place libre n'a presque pas changé ($(Taille $avant) -> $(Taille $apres)) : il n'y avait presque rien à nettoyer, ou tout était en cours d'utilisation." }
else { "ÉCHEC À VÉRIFIER : la place libre a baissé pendant le nettoyage ($(Taille $avant) -> $(Taille $apres)) : un autre programme écrit sur le disque en ce moment." }
