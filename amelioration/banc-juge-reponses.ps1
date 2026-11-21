# Banc du juge des réponses (idée n°72, 21/11/2026) : un juge 8B repère-t-il mieux qu'un juge 4B les réponses fausses ou à côté ?
# Cas : les réponses du banc des spécialistes (banc-specialistes-*-aveugle.json + -cles.json), étiquetées à la main par Claude
# AVANT ce banc (notation à l'aveugle) : 3 mauvaises (8B : hijra au sens inventé, reformulation qui change le sens, correction
# fausse), toutes les autres justes. Un bon juge refuse les 3 mauvaises (repond = false ou fait douteux) et laisse passer les autres.
param([string]$Aveugle, [string]$Cles, [string[]]$Juges = @('qwen3.5:4b-32k', 'qwen3:8b'))
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$projet = Split-Path $PSScriptRoot
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'; $env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_banc_juge.json'
Push-Location $projet; . .\assistant.ps1 *> $null; Pop-Location
if (-not $Aveugle) { $Aveugle = @(Get-ChildItem (Join-Path $PSScriptRoot 'rapports') -Filter 'banc-specialistes-*-aveugle.json' | Sort-Object Name)[-1].FullName }
if (-not $Cles) { $Cles = $Aveugle -replace '-aveugle\.json$', '-cles.json' }
$av = Get-Content $Aveugle -Raw -Encoding UTF8 | ConvertFrom-Json; $cl = Get-Content $Cles -Raw -Encoding UTF8 | ConvertFrom-Json
$mauvaises = @('hijra|qwen3:8b', 'poli|qwen3:8b', 'fautes|qwen3:8b')   # étiquettes de Claude (notation à l'aveugle du 21/11)
$cas = foreach ($a in $av) { $k = $cl | Where-Object { $_.id -eq $a.id }
    foreach ($l in 'A', 'B') { [pscustomobject]@{ id = $a.id; q = $a.question; modele = $k.$l; rep = $a.$l; mauvaise = "$($a.id)|$($k.$l)" -in $mauvaises } } }
foreach ($j in $Juges) {
    $vp = 0; $fp = 0; $t = [Diagnostics.Stopwatch]::StartNew(); $details = @()
    foreach ($c in $cas) {
        $avis = Juger-Reponse $c.q $c.rep -Modele $j
        $refuse = (-not $avis.ok) -or $avis.verifier
        if ($c.mauvaise -and $refuse) { $vp++ } elseif (-not $c.mauvaise -and $refuse) { $fp++ }
        if ($c.mauvaise -or $refuse) { $details += ("    {0,-12} {1,-16} mauvaise={2,-5} refusée={3,-5} {4}" -f $c.id, $c.modele, $c.mauvaise, $refuse, $avis.raison) }
    }
    $nbM = @($cas | Where-Object mauvaise).Count; $nbB = $cas.Count - $nbM
    Write-Host ("JUGE {0} : mauvaises repérées {1}/{2}, bonnes refusées à tort {3}/{4}, {5:N1} s par jugement" -f $j, $vp, $nbM, $fp, $nbB, ($t.Elapsed.TotalSeconds / $cas.Count))
    $details | ForEach-Object { Write-Host $_ }
}
