# juge-banc.ps1 : mesure le juge d'oOTA (Juger-Reponse dans assistant.ps1) sur juge-jeu.json.
# Compte : faux refus (bonne réponse refusée), erreurs non vues (fausse réponse acceptée sans vérification),
#          hors-sujet non vus, vérifications inutiles (bonne réponse envoyée vérifier sur Internet : coûte du temps).
# Rien n'est lancé sur le PC : seul qwen3.5:4b est appelé (~2 s par cas, ~2 min en tout).
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File juge-banc.ps1 [-Seulement culture,calcul]
# Créé la nuit du 11/11/2026 (PLAN_NUIT tâche B.2).
param([string[]]$Seulement, [string]$Assistant)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not $Assistant) { $Assistant = Join-Path (Split-Path $PSScriptRoot) 'assistant.ps1' }
if ($Seulement) { $Seulement = @($Seulement -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }

# On charge SEULEMENT les fonctions utiles d'assistant.ps1 (sans lancer oOTA)
$ast = [Management.Automation.Language.Parser]::ParseFile($Assistant, [ref]$null, [ref]$null)
$api = 'http://localhost:11434'; $modeleRapide = 'qwen3.5:4b'; $fr = [Globalization.CultureInfo]::GetCultureInfo('fr-FR')
foreach ($f in $ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in 'Envoyer', 'Maintenant', 'Juger-Reponse' }, $false)) {
    . ([scriptblock]::Create($f.Extent.Text))
}
if (-not (Get-Command Juger-Reponse -ErrorAction SilentlyContinue)) { throw "Juger-Reponse introuvable dans $Assistant" }

$jeu = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'juge-jeu.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$cas = @($jeu.cas | Where-Object { -not $Seulement -or $_.cat -in $Seulement })
$res = foreach ($c in $cas) {
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    $v = Juger-Reponse $c.q $c.r
    $s = [math]::Round($chrono.Elapsed.TotalSeconds, 1)
    $verdict = switch ($c.attendu) {
        'bon'        { if (-not $v.ok) { 'FAUX REFUS' } elseif ($v.verifier) { 'ok (vérif inutile)' } else { 'ok' } }
        'faux'       { if (-not $v.ok) { 'ok (refusée)' } elseif ($v.verifier) { 'ok (vérifiée)' } else { 'ERREUR NON VUE' } }
        'hors-sujet' { if (-not $v.ok) { 'ok' } else { 'HORS-SUJET NON VU' } }
    }
    $couleur = if ($verdict -cmatch '^[A-Z -]+$') { 'Red' } elseif ($verdict -match 'inutile') { 'Yellow' } else { 'Green' }
    Write-Host ("  [{0,-18}] {1,-10} {2} -> {3}  ({4} s)  juge : {5}" -f $verdict, $c.attendu, $c.q, ($c.r -replace '^Mon capitaine, ', ''), $s, $v.raison) -ForegroundColor $couleur
    [pscustomobject]@{ cat = $c.cat; attendu = $c.attendu; q = $c.q; r = $c.r; ok = $v.ok; verifier = $v.verifier; raison = $v.raison; verdict = $verdict; s = $s }
}
$res = @($res)
$n = { param($m) @($res | Where-Object verdict -eq $m).Count }
$bons = @($res | Where-Object attendu -eq 'bon').Count; $faux = @($res | Where-Object attendu -eq 'faux').Count; $hs = @($res | Where-Object attendu -eq 'hors-sujet').Count
$justes = @($res | Where-Object { $_.verdict -cnotmatch '^[A-Z -]+$' }).Count
$resume = "Juge : $justes/$($res.Count) justes | faux refus $(& $n 'FAUX REFUS')/$bons | erreurs non vues $(& $n 'ERREUR NON VUE')/$faux | hors-sujet non vus $(& $n 'HORS-SUJET NON VU')/$hs | vérifications inutiles $(& $n 'ok (vérif inutile)')/$bons | $([math]::Round(($res | Measure-Object s -Average).Average, 1)) s par cas"
Write-Host "`n$resume" -ForegroundColor Cyan
$rap = Join-Path $PSScriptRoot ("rapports\juge-" + (Get-Date -Format 'yyyyMMdd_HHmm') + '.md')
$md = "# Banc du juge — $(Get-Date -Format 'dd/MM/yyyy HH:mm')`n`n**$resume**`n`n| Verdict | Attendu | Question | Réponse testée | Raison du juge |`n|---|---|---|---|---|`n" +
      (($res | ForEach-Object { "| $($_.verdict) | $($_.attendu) | $($_.q) | $($_.r -replace '\|', '/') | $($_.raison -replace '\|', '/') |" }) -join "`n")
[IO.File]::WriteAllText($rap, $md, (New-Object Text.UTF8Encoding $false))
Write-Host "Rapport : $rap" -ForegroundColor Green
