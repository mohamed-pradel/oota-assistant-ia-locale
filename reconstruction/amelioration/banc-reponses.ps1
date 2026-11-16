# Banc des RÉPONSES d'oOTA (12/11/2026) : de vraies questions, en simulation (aucune action sur le PC),
# avec les mots attendus dans la réponse et le temps mis. Complète banc-essai.ps1 (qui ne teste que l'aiguillage).
# Usage : banc-reponses.ps1  [-Familles culture,calcul]  [-SansLents]  [-Ouvrir]
param([string[]]$Familles, [switch]$SansLents, [switch]$Ouvrir, [int]$Lent = 90)
$ici = $PSScriptRoot
$assistant = Join-Path (Split-Path $ici) 'assistant.ps1'
$cas = [IO.File]::ReadAllText((Join-Path $ici 'banc-reponses.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
if ($Familles) { $Familles = @($Familles -split ',' | ForEach-Object { $_.Trim() }); $cas = @($cas | Where-Object { $_.f -in $Familles }) }
if ($SansLents) { $cas = @($cas | Where-Object { -not $_.lent }) }
$env:OOTA_SANS_TABLEAU = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_banc_conversation.json'   # jamais la vraie mémoire de l'utilisateur
$stamp = Get-Date -Format 'yyyyMMdd_HHmm'
$res = New-Object System.Collections.ArrayList
$i = 0
foreach ($c in $cas) {
    $i++
    Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    $sortie = (& powershell -NoProfile -ExecutionPolicy Bypass -File $assistant -Simuler -Question $c.q | Out-String)
    $s = [math]::Round($chrono.Elapsed.TotalSeconds, 1)
    $route = ''; if ($sortie -match '→\s*([^\r\n]+)') { $route = $Matches[1].Trim() }
    $rep = (($sortie -split "`r?`n") | Where-Object { $_ -notmatch '^===|^\s*Forcer|^\s*→' }) -join "`n"
    $raisons = @()
    if ($rep -notmatch "(?i)$($c.ok)") { $raisons += "mot attendu absent ($($c.ok))" }
    if ($c.non -and $rep -match "(?i)$($c.non)") { $raisons += "contient ce qui est interdit ($($c.non))" }
    if ($rep -match 'Erreur :') { $raisons += 'erreur affichée' }
    if ($rep -match '\[AGIR\]') { $raisons += '[AGIR] laissé dans la réponse' }
    $avert = @()
    $sansCitation = $rep -replace '«[^»]*»|"[^"]*"', ''
    if ($sansCitation -match '(?i)\bvous\b') { $avert += 'vouvoie' }
    if ($rep -notmatch '(?i)capitaine' -and $rep -notmatch 'simulation') { $avert += 'pas de « mon capitaine »' }
    if ($s -gt $Lent -and -not $c.lent) { $avert += "lent ($s s)" }
    $ok = $raisons.Count -eq 0
    [void]$res.Add([pscustomobject]@{ famille = $c.f; question = $c.q; ok = $ok; secondes = $s; route = $route; raisons = ($raisons -join ' ; '); avertissements = ($avert -join ' ; '); reponse = $rep.Trim() })
    $couleur = if (-not $ok) { 'Red' } elseif ($avert) { 'Yellow' } else { 'Green' }
    Write-Host ("[{0}/{1}] {2} {3}  ({4} s)  {5} {6}" -f $i, $cas.Count, $(if ($ok) { 'OK  ' } else { 'RATÉ' }), $c.q, $s, ($raisons -join ' ; '), ($avert -join ' ; ')) -ForegroundColor $couleur
}
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$nOk = @($res | Where-Object ok).Count
$moy = [math]::Round((($res | Where-Object { -not ($cas | Where-Object q -eq $_.question).lent }).secondes | Measure-Object -Average).Average, 1)
$dossierRap = Join-Path $ici 'rapports'; New-Item -ItemType Directory -Force $dossierRap | Out-Null
$json = Join-Path $ici "donnees\banc-reponses-$stamp.json"
$res | ConvertTo-Json -Depth 3 | Set-Content $json -Encoding UTF8
$md = @("# Banc des réponses du $(Get-Date -Format 'dd/MM/yyyy HH:mm')", '', "**Score : $nOk/$($res.Count)**  ·  temps moyen (hors code) : $moy s  ·  avertissements : $(@($res | Where-Object avertissements).Count)", '')
$md += '| Famille | Question | Résultat | Temps | Route | Détail |'; $md += '|---|---|---|---|---|---|'
foreach ($r in $res) { $md += "| $($r.famille) | $($r.question) | $(if ($r.ok) { 'OK' } else { '**RATÉ**' }) | $($r.secondes) s | $($r.route -replace '\|', '/') | $(($r.raisons, $r.avertissements | Where-Object { $_ }) -join ' ; ') |" }
$md += ''; $md += '## Réponses ratées'
foreach ($r in $res | Where-Object { -not $_.ok }) { $md += ''; $md += "### $($r.question)"; $md += '```'; $md += $r.reponse; $md += '```' }
$fichierMd = Join-Path $dossierRap "reponses-$stamp.md"
[IO.File]::WriteAllText($fichierMd, ($md -join "`r`n"), (New-Object Text.UTF8Encoding $true))
Write-Host "`nScore : $nOk/$($res.Count)  ·  temps moyen : $moy s  ·  rapport : $fichierMd" -ForegroundColor Cyan
if ($Ouvrir) { Invoke-Item $fichierMd }
