# Mises à jour des logiciels (idée n°67, 21/11/2026) : winget (source officielle) + état de Windows Update.
#   mises-a-jour.ps1 lister                 -> les logiciels qui ont une nouvelle version (lecture seule) + mises à jour Windows en attente
#   mises-a-jour.ps1 mettre-a-jour <Id>     -> met à jour CE logiciel (après l'accord de l'utilisateur), puis vérifie
#   mises-a-jour.ps1 mettre-a-jour tout     -> tous, un par un, chacun vérifié
# Preuve (verdict_ok dans outils.json) : « OK : … » n'est écrit que si winget ne propose plus de nouvelle version pour ce logiciel.
param([string]$Action = 'lister', [string]$Quoi = '', [switch]$SansWindows)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$commun = @('--accept-source-agreements', '--disable-interactivity')

# Le tableau de winget (« Nom  ID  Version  Disponible  Source ») -> objets. Les colonnes se lisent à la position des titres.
function Lire-Tableau($lignes) {
    $l = @($lignes | ForEach-Object { "$_" -replace "`r", '' } | Where-Object { $_ -match '\S' })
    $iTitre = -1; for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match '^\s*(Nom|Name)\s+(ID|Id)\s+Version\s+(Disponible|Available)') { $iTitre = $i; break } }
    if ($iTitre -lt 0) { return @() }
    $t = $l[$iTitre]
    $cId = [regex]::Match($t, '\b(ID|Id)\b').Index; $cVer = [regex]::Match($t, '\bVersion\b').Index
    $cDisp = [regex]::Match($t, '\b(Disponible|Available)\b').Index; $cSrc = [regex]::Match($t, '\bSource\b').Index
    foreach ($x in $l[($iTitre + 1)..($l.Count - 1)]) {
        if ($x -match '^[\s\-]+$' -or $x.Length -lt $cDisp -or $x -match '^\d+ (mises? [àa] niveau|upgrades?)') { continue }
        $c = { param($a, $b) if ($x.Length -le $a) { '' } elseif ($b -le 0 -or $b -gt $x.Length) { $x.Substring($a).Trim() } else { $x.Substring($a, $b - $a).Trim() } }
        $o = [pscustomobject]@{ nom = (& $c 0 $cId); id = (& $c $cId $cVer); version = (& $c $cVer $cDisp); disponible = (& $c $cDisp $cSrc) }
        if ($o.id -and $o.disponible -and $o.id -notmatch '\s') { $o }
    }
}
function A-Mettre-A-Jour { Lire-Tableau (winget upgrade @commun 2>&1) }

$Action = $Action.ToLower().Trim()
if ($Action -eq 'lister') {
    $liste = @(A-Mettre-A-Jour)
    if (-not $liste.Count) { "À JOUR : winget ne propose aucune nouvelle version pour tes logiciels." }
    else {
        "MISES À JOUR DISPONIBLES : $($liste.Count) logiciel(s) (rien n'a été installé) :"
        $liste | ForEach-Object { "- $($_.nom) : $($_.version) -> $($_.disponible)  (id : $($_.id))" }
    }
    if (-not $SansWindows) {
        # Windows Update : lecture seule, 90 s au plus (la recherche peut être lente)
        $j = Start-Job { try { $s = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher(); $r = $s.Search('IsInstalled=0 and IsHidden=0 and Type=''Software'''); @($r.Updates | ForEach-Object { $_.Title }) } catch { "ERREUR: $($_.Exception.Message)" } }
        if (Wait-Job $j -Timeout 90) {
            $w = @(Receive-Job $j)
            if ($w.Count -eq 1 -and $w[0] -like 'ERREUR:*') { "Windows Update : pas pu vérifier ($($w[0] -replace '^ERREUR: ', ''))." }
            elseif (-not $w.Count) { "Windows Update : rien en attente." }
            else { "Windows Update : $($w.Count) mise(s) à jour en attente (à installer depuis Paramètres > Windows Update, droits administrateur) :"; $w | Select-Object -First 8 | ForEach-Object { "- $_" } }
        } else { "Windows Update : la vérification prend trop de temps (plus de 90 s) : regarde dans Paramètres > Windows Update." }
        Remove-Job $j -Force -ErrorAction SilentlyContinue
    }
    "Pour mettre à jour : « mets à jour <nom> » ou « mets tout à jour » (je te demande d'abord ton accord)."
    exit 0
}
if ($Action -ne 'mettre-a-jour') { "ERREUR : action inconnue « $Action » (lister ou mettre-a-jour)"; exit 1 }
if (-not $Quoi) { "ERREUR : dis quel logiciel mettre à jour (son id, ex. Notepad++.Notepad++) ou « tout »"; exit 1 }
$avant = @(A-Mettre-A-Jour)
$cibles = if ($Quoi -match '^(tout|tous|all)$') { $avant } else { @($avant | Where-Object { $_.id -eq $Quoi -or $_.id -like "*$Quoi*" -or $_.nom -like "*$Quoi*" } | Select-Object -First 1) }
if (-not $cibles.Count) { "RIEN À FAIRE : « $Quoi » n'a pas de nouvelle version d'après winget (déjà à jour, ou nom inconnu)."; exit 0 }
$ok = 0; $rate = 0
foreach ($c in $cibles) {
    "… $($c.nom) : $($c.version) -> $($c.disponible)"
    $sortie = (winget upgrade --id $c.id --exact --silent @commun 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match '\w' -and $_ -notmatch '^[\s\-\\|/█▒■]+$' } | Select-Object -Last 3) -join ' | '
    $encore = @(A-Mettre-A-Jour | Where-Object { $_.id -eq $c.id })
    if ($encore.Count) { $rate++; "ÉCHEC : $($c.nom) n'est pas à jour (winget : $sortie). Il faut peut-être fermer le programme ou accepter la fenêtre administrateur." }
    else { $ok++; "OK : $($c.nom) mis à jour en $($c.disponible), vérifié (winget ne propose plus de nouvelle version)." }
}
"BILAN : $ok à jour, $rate en échec, sur $($cibles.Count)."
