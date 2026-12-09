# Tests de non-régression d'oOTA (16/11/2026, demande de l'utilisateur : « pour pas qu'il y ait des cassures »).
#   lancer-tests.ps1            -> ~760 tests SANS IA (~8 min au 20/11/2026) : tri par règles (82 questions), suites de tâche, fonctions
#                                  d'assistant.ps1, IA simulée (code autour du modèle), outils + serveur MCP, garde-fous de Goose,
#                                  fiches, journal des échecs, équipe (bac à sable, mémoire), voix, syntaxe, JSON
#   lancer-tests.ps1 -Complet   -> + bancs AVEC IA (aiguillage 102, conversations 7 : ~5 min)
#                                  + vérification de l'anonymisation de la copie GitHub (rien n'est envoyé)
# Les bancs avec IA ne servent plus qu'à mesurer le MODÈLE : après un changement de consigne, de modèle, de description de
# fiche ou de .goosehints. Pour un changement de code, les tests sans IA suffisent.
# Code de sortie : 0 = tout passe ; 1 = au moins un test raté (publier-github.ps1 refuse alors d'envoyer).
# À lancer après CHAQUE modification d'oOTA, avant de dire « c'est fait ».
param([switch]$Complet)
$ici = $PSScriptRoot
$projet = Split-Path $ici
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$chrono = [Diagnostics.Stopwatch]::StartNew()
$bilan = New-Object System.Collections.ArrayList
function Noter-Bilan([string]$nom, [int]$ok, [int]$total, [string[]]$rates) {
    [void]$bilan.Add([pscustomobject]@{ nom = $nom; ok = $ok; total = $total; rates = @($rates) })
    $c = if ($ok -eq $total -and $total -gt 0) { 'Green' } else { 'Red' }
    Write-Host ("  {0,-34} {1}/{2}" -f $nom, $ok, $total) -ForegroundColor $c
    foreach ($r in $rates) { Write-Host "      RATÉ : $r" -ForegroundColor Red }
}

Write-Host "`n=== Tests unitaires (sans IA) ===" -ForegroundColor Cyan
# Pester : dans un PowerShell à part (assistant.ps1 chargé par les tests y laisse ses variables)
$cmdPester = { param($f, $res) "Import-Module Pester -RequiredVersion 3.4.0; `$r = Invoke-Pester -Script '$($f.FullName)' -PassThru -Quiet; " +
            "@{ ok = `$r.PassedCount; total = `$r.TotalCount; rates = @(`$r.TestResult | Where-Object { -not `$_.Passed } | ForEach-Object { `$_.Describe + ' > ' + `$_.Name + ' : ' + ((`$_.FailureMessage -split [char]10)[0]) }) } | ConvertTo-Json | Set-Content '$res' -Encoding UTF8" }
$series = @(foreach ($f in Get-ChildItem $ici -Filter '*.Tests.ps1') {
    # 20/11/2026 : $PID dans le nom + fichier retiré avant : deux séries de tests lancées en même temps (deux sessions de travail)
    # lisaient le résultat l'une de l'autre, et un résultat resté d'une série interrompue passait pour celui du jour.
    $res = Join-Path $env:TEMP "oota_pester_$($f.BaseName)_$PID.json"
    Remove-Item $res -ErrorAction SilentlyContinue
    $code = & $cmdPester $f $res
    & powershell -NoProfile -ExecutionPolicy Bypass -Command $code | Out-Null
    [pscustomobject]@{ f = $f; res = $res }
})
foreach ($s in $series) {
    if (Test-Path $s.res) { $j = Get-Content $s.res -Raw -Encoding UTF8 | ConvertFrom-Json; Noter-Bilan $s.f.BaseName $j.ok $j.total @($j.rates); Remove-Item $s.res }
    else { Noter-Bilan $s.f.BaseName 0 1 @('Pester ne s''est pas lancé') }
}
# Python (-E -P et pas -I : -I ignore les paquets de l'utilisateur, numpy pour la voix)
$python = 'C:\Python314\python.exe'; if (-not (Test-Path $python)) { $python = (Get-Command python -ErrorAction SilentlyContinue).Source }
Push-Location $projet
$sortiePy = & $python -E -P -m unittest discover -s tests -p 'test_*.py' 2>&1 | ForEach-Object { "$_" }
Pop-Location
$nbPy = if (($sortiePy -join "`n") -match 'Ran (\d+) test') { [int]$Matches[1] } else { 0 }
$ratesPy = @($sortiePy | Where-Object { $_ -match '^(FAIL|ERROR): ' })
Noter-Bilan 'test_python' ($nbPy - $ratesPy.Count) ([math]::Max($nbPy, 1)) $ratesPy
# Syntaxe de tous les scripts (une faute de frappe dans un .ps1 casse oOTA au démarrage)
$fautes = @()
foreach ($s in Get-ChildItem $projet -Recurse -Include '*.ps1' -File | Where-Object { $_.FullName -notmatch '\\(reconstruction|sauvegardes|Anciens raccourcis)\\' }) {
    $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($s.FullName, [ref]$null, [ref]$e)
    if ($e) { $fautes += "$($s.FullName.Substring($projet.Length + 1)) : $($e[0].Message)" }
}
$nbPs1 = @(Get-ChildItem $projet -Recurse -Include '*.ps1' -File | Where-Object { $_.FullName -notmatch '\\(reconstruction|sauvegardes|Anciens raccourcis)\\' }).Count
Noter-Bilan 'syntaxe des scripts .ps1' ($nbPs1 - $fautes.Count) $nbPs1 $fautes
# JSON de réglages (experts, outils, banc…) : un fichier illisible casse oOTA ou le banc
$jsons = @(Get-ChildItem $projet -Recurse -Include '*.json' -File | Where-Object { $_.FullName -notmatch '\\(reconstruction|sauvegardes|donnees|rapports|connaissances|conseil_logs)\\' })
$fautesJ = @(foreach ($j in $jsons) { try { [IO.File]::ReadAllText($j.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json | Out-Null } catch { "JSON illisible : $($j.FullName.Substring($projet.Length + 1))" } })
Noter-Bilan 'fichiers JSON lisibles' ($jsons.Count - $fautesJ.Count) $jsons.Count $fautesJ

if ($Complet) {
    Write-Host "`n=== Bancs avec IA (~5 min) ===" -ForegroundColor Cyan
    $m = Join-Path $projet 'amelioration'
    $s = & powershell -NoProfile -ExecutionPolicy Bypass -File "$m\banc-essai.ps1" -Aiguillage 6>&1 | Out-String
    if ($s -match 'Aiguillage : (\d+)/(\d+)') { Noter-Bilan 'banc aiguillage (IA)' $Matches[1] $Matches[2] @([regex]::Matches($s, '\[RATÉ\][^\r\n]*') | ForEach-Object Value) } else { Noter-Bilan 'banc aiguillage (IA)' 0 1 @('pas de score') }
    # (banc-suites.ps1 n'est plus lancé : 18 cas sur 19 sont dans tests\suites.Tests.ps1, sans IA)
    foreach ($b in @(, @('banc-conversations.ps1', 'Conversations : (\d+)/(\d+)'))) {
        $s = & powershell -NoProfile -ExecutionPolicy Bypass -File "$m\$($b[0])" 6>&1 | Out-String
        if ($s -match $b[1]) { Noter-Bilan $b[0] $Matches[1] $Matches[2] @([regex]::Matches($s, '\[RATÉ\][^\r\n]*') | ForEach-Object Value) } else { Noter-Bilan $b[0] 0 1 @('pas de score') }
    }
    Write-Host "`n=== Anonymisation de la copie GitHub (rien n'est envoyé) ===" -ForegroundColor Cyan
    $pub = Join-Path $projet 'publier-github.ps1'
    if (Test-Path $pub) {
        $s = & powershell -NoProfile -ExecutionPolicy Bypass -File $pub -SansEnvoi 2>&1 | Out-String
        Noter-Bilan 'anonymisation' $(if ($LASTEXITCODE -eq 0) { 1 } else { 0 }) 1 @(if ($LASTEXITCODE -ne 0) { ($s -split "`n" | Select-Object -Last 6) -join ' / ' })
    }
}

$totalOk = ($bilan | Measure-Object ok -Sum).Sum; $total = ($bilan | Measure-Object total -Sum).Sum
$rate = @($bilan | Where-Object { $_.ok -ne $_.total }).Count
Write-Host ("`n{0} : {1}/{2} en {3} s" -f $(if ($rate) { 'ÉCHEC' } else { 'TOUT PASSE' }), $totalOk, $total, [int]$chrono.Elapsed.TotalSeconds) -ForegroundColor $(if ($rate) { 'Red' } else { 'Green' })
$hist = Join-Path $projet 'amelioration\rapports\historique-tests.csv'
try { [pscustomobject]@{ date = (Get-Date -Format 'yyyy-MM-dd HH:mm'); complet = [bool]$Complet; reussis = $totalOk; total = $total; secondes = [int]$chrono.Elapsed.TotalSeconds } | Export-Csv $hist -Delimiter ';' -NoTypeInformation -Encoding UTF8 -Append } catch {}
exit $(if ($rate) { 1 } else { 0 })
