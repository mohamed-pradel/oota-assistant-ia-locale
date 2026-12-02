# marquer-essais.ps1 (02/12/2026, chantier 4 « habitudes ») : les fenêtres d'essai de Claude (outils\essai-comme-utilisateur.ps1) ne
# marquaient pas leurs dossiers de demande (parcours.jsonl) avant le 02/12 : la liste des habitudes de l'utilisateur mélangeait ses
# vraies demandes et les essais (« désinstalle sumatrapdf » 4 fois, c'était Claude). Ce script retrouve ces dossiers et leur ajoute
# « essai »: true, sans rien effacer ni réécrire le reste de la ligne.
# Un dossier est un essai si sa demande a été TAPÉE dans une fenêtre d'essai (transcription %TEMP%\oota-essai-*\sortie.txt, entre
# son heure de début et sa dernière écriture), ou si oota-reponses.jsonl l'a noté « essai » (depuis le 28/11) à moins de 10 min.
# Une copie du journal est gardée avant (parcours.jsonl.avant-marquage-<date>). Relancer ne change rien de plus (idempotent).
param([switch]$Essai)   # -Essai : compte seulement, n'écrit rien
$projet = Split-Path $PSScriptRoot
$fichier = Join-Path $projet 'amelioration\donnees\parcours.jsonl'
$reponses = Join-Path $projet 'amelioration\donnees\oota-reponses.jsonl'
function Norm([string]$t) { ($t.ToLower() -replace '\s+', ' ').Trim() }
# une fenêtre d'essai encore ouverte tient sa transcription : lecture en partage
function Lire-Partage([string]$f) { $fs = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite'); try { (New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)).ReadToEnd() } finally { $fs.Dispose() } }
# 1. fenêtres d'essai : début, fin, texte tapé
$fenetres = @()
foreach ($d in Get-ChildItem $env:TEMP -Directory -Filter 'oota-essai-*' -ErrorAction SilentlyContinue) {
    $s = Join-Path $d.FullName 'sortie.txt'
    if (-not (Test-Path $s)) { continue }
    if ($d.Name -notmatch 'oota-essai-(\d{8})_(\d{6})') { continue }
    $debut = [datetime]::ParseExact($Matches[1] + $Matches[2], 'yyyyMMddHHmmss', $null)
    $fenetres += [pscustomobject]@{ debut = $debut.AddMinutes(-1); fin = (Get-Item $s).LastWriteTime.AddMinutes(1); texte = Norm (Lire-Partage $s) }
}
# 2. réponses notées « essai » (heure UTC)
$essaisRep = @()
if (Test-Path $reponses) {
    foreach ($l in [IO.File]::ReadAllLines($reponses, [Text.Encoding]::UTF8)) {
        if ($l -notmatch '"essai"\s*:\s*true') { continue }
        try { $o = $l | ConvertFrom-Json; $essaisRep += [pscustomobject]@{ date = ([datetime]$o.date).ToLocalTime(); demande = Norm ([string]$o.demande) } } catch {}
    }
}
$lignes = [IO.File]::ReadAllLines($fichier, [Text.Encoding]::UTF8)
$n = 0
for ($i = 0; $i -lt $lignes.Count; $i++) {
    $l = $lignes[$i]
    if (-not $l.StartsWith('{') -or $l -match '"essai"\s*:\s*true' -or $l -match '"banc"\s*:\s*true') { continue }
    try { $p = $l | ConvertFrom-Json } catch { continue }
    if (-not $p.demande -or -not $p.date) { continue }
    $date = [datetime]$p.date; $dem = Norm ([string]$p.demande)
    $vu = $false
    # (la transcription coupe les longues lignes : le texte tapé n'y est pas toujours entier ; une demande faite PENDANT une fenêtre
    # d'essai ouverte est un essai : Claude vérifie qu'oOTA ne sert pas à l'utilisateur avant d'en ouvrir une)
    foreach ($f in $fenetres) { if ($date -ge $f.debut -and $date -le $f.fin) { $vu = $true; break } }
    if (-not $vu) { foreach ($r in $essaisRep) { if ($r.demande -eq $dem -and [math]::Abs(($r.date - $date).TotalMinutes) -le 10) { $vu = $true; break } } }
    if ($vu) { $lignes[$i] = '{"essai":true,' + $l.Substring(1); $n++ }
}
Write-Host "$n dossier(s) de demande reconnus comme essais de Claude ($($fenetres.Count) fenêtres d'essai, $($essaisRep.Count) réponses notées essai)."
if ($Essai -or -not $n) { return }
Copy-Item $fichier "$fichier.avant-marquage-$(Get-Date -Format 'yyyyMMdd-HHmm')"
[IO.File]::WriteAllText($fichier, (($lignes -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))   # même fin de ligne que Fin-Parcours
Write-Host "Journal mis à jour (copie d'avant gardée à côté)."
