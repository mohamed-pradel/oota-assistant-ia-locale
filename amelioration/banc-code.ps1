# Banc de CODE d'oOTA (13/11/2026, demande de l'utilisateur : « phi4 est lent, propose mieux »).
# Rejoue les 6 vraies pages cassées de la nuit du 12-13/11 (dossier banc-code\), comme le fait oOTA en mode modification :
# le modèle reçoit la page + les défauts trouvés par le testeur, répond par blocs AVANT / APRES, oOTA les applique
# (Appliquer-Modifs, la VRAIE fonction d'assistant.ps1), reteste ; 1 correction au plus si ça rate.
# Mesure : page réparée ou non, nombre de défauts restants, fonctions gardées (vies, pause, score), durée.
# Usage : .\banc-code.ps1 -Modeles phi4:14b,qwen3:8b [-Cas serpent-1] [-Corrections 1]
param([string[]]$Modeles = @('qwen3:8b'), [string]$Cas = '', [int]$Corrections = 1, [int]$Ctx = 8192, [string]$Renfort = '', [int]$CorrRenfort = 2)
$ErrorActionPreference = 'Stop'
$Modeles = @($Modeles | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # avec -File, « a,b » arrive en un seul texte
$racine = Split-Path $PSScriptRoot -Parent
$testeur = Join-Path $racine 'equipe\tester_web.js'

# fonctions et consigne prises dans assistant.ps1 (pour tester exactement ce qu'oOTA fait)
$src = [IO.File]::ReadAllText((Join-Path $racine 'assistant.ps1')); $e = $null; $tk = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tk, [ref]$e)
foreach ($f in $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -in 'Appliquer-Modifs', 'Lignes-Proches', 'Aide-Blocs-Rates' }, $true)) { . ([scriptblock]::Create($f.Extent.Text)) }
$affect = $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.AssignmentStatementAst] -and $a.Left.Extent.Text -eq '$consigneModifs' }, $true) | Select-Object -First 1
$consigneModifs = . ([scriptblock]::Create($affect.Right.Extent.Text))
$lecons = ''
try { $lecons = ((Get-Content -Raw -Encoding UTF8 'C:\Users\<utilisateur>\.agents\skills\creer-page-web\SKILL.md') -split '(?m)^## Le[cç]ons apprises.*$', 2)[1] } catch {}
$sys = "Tu es oOTA, l'assistante de l'utilisateur. $consigneModifs`n`nLEÇONS APPRISES PAR oOTA (erreurs déjà faites : ne les refais pas) :$($lecons.TrimEnd())`n`nRéponds en français. Tutoie l'utilisateur."

function Tester([string]$code) {
    $tmp = Join-Path $env:TEMP 'oota_banc_code.html'
    [IO.File]::WriteAllText($tmp, $code, (New-Object Text.UTF8Encoding $false))
    $o = (& node $testeur $tmp | Out-String) | ConvertFrom-Json
    [pscustomobject]@{ ok = ($o.statut -eq 'ok'); defauts = @($o.details | Where-Object { $_ -notmatch '^minuteries actives' }) }
}
function Demander([string]$modele, [string]$user) {
    $corps = @{ model = $modele; stream = $false; think = $false; keep_alive = '10m'
                options = @{ num_ctx = $Ctx; num_predict = 2800 }
                messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $user }) } | ConvertTo-Json -Depth 6
    $ch = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-RestMethod -Uri 'http://localhost:11434/api/chat' -Method Post -Body ([Text.Encoding]::UTF8.GetBytes($corps)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 1800
    [pscustomobject]@{ texte = [string]$r.message.content; s = [math]::Round($ch.Elapsed.TotalSeconds); tokens = $r.eval_count; vitesse = $(if ($r.eval_duration) { [math]::Round($r.eval_count / ($r.eval_duration / 1e9), 1) } else { 0 }) }
}
$fonctions = @(@{ r = '(?i)\b(vies?|lives)\b'; n = 'vies' }, @{ r = '(?i)\bpause\b'; n = 'pause' }, @{ r = '(?i)localStorage'; n = 'record' }, @{ r = '(?i)\bscore\b'; n = 'score' })

$listeCas = @(Get-ChildItem (Join-Path $PSScriptRoot 'banc-code') -Filter *.html | Where-Object { -not $Cas -or $_.Name -like "*$Cas*" } | Sort-Object Name)
$lignes = @()
foreach ($m in $Modeles) {
    Write-Host "== $m ==" -ForegroundColor Cyan
    foreach ($c in $listeCas) {
        $code = [IO.File]::ReadAllText($c.FullName)
        $t0 = Tester $code
        $avantF = @($fonctions | Where-Object { $code -match $_.r } | ForEach-Object { $_.n })
        $user = "Vérifie ton jeu ($($c.Name)) et corrige-le s'il a des défauts. Garde les vies, la pause et le meilleur score.`n`nFICHIERS LUS PAR oOTA SUR LE PC :`n`n===== FICHIER : $($c.Name) =====`n$code`n===== TEST AUTOMATIQUE DE CETTE PAGE (faux navigateur) : DÉFAUTS : $($t0.defauts -join ' | ') ====="
        $total = 0; $tours = 0; $appl = ''; $vit = @()
        $t = $t0
        # équipe (-Renfort) : le modèle principal fait 1 + $Corrections réponses, puis le renfort reprend la page là où elle en est
        $plan = @(for ($z = 0; $z -le $Corrections; $z++) { $m }) + @(if ($Renfort) { for ($z = 0; $z -lt $CorrRenfort; $z++) { $Renfort } })
        for ($tour = 0; $tour -lt $plan.Count; $tour++) {
            try { $r = Demander $plan[$tour] $user } catch { Write-Host "  $($c.Name) : erreur $($_.Exception.Message)" -ForegroundColor Red; break }
            $total += $r.s; $tours++; $vit += $r.vitesse
            $a = Appliquer-Modifs $code $r.texte
            $appl += "$($a.appliques)/$($a.total) "
            # comme oOTA : sans blocs, une page ENTIÈRE réécrite est acceptée si elle est complète (sans « ... »)
            $bw = [regex]::Match($r.texte, '(?s)```[ \t]*(?:html|htm)[^\n]*\n(.*?)(?:```|\z)').Groups[1].Value
            if ($a.total -eq 0 -and $bw.Length -ge 0.8 * $code.Length -and $bw -match '(?i)</html>' -and $bw -notmatch '(?m)^\s*(//\s*|<!--\s*)?(\.\.\.|…)|\.\.\.\s*(\(|le |reste|code|inchang)|(reste|code) (du code )?inchang') { $a = [pscustomobject]@{ code = $bw; rates = @() }; $appl = $appl.TrimEnd() + "(page) " }
            $code = $a.code
            $t = Tester $code
            if ($t.ok) { break }
            $user = "oOTA a appliqué tes blocs et testé le fichier dans un faux navigateur. Défauts qui restent : $($t.defauts -join ' | ')$(if ($a.rates.Count) { "`nCes blocs AVANT n'ont PAS été trouvés (recopie EXACTEMENT) : $($a.rates -join ' ; ')$(Aide-Blocs-Rates $a.proches)" })`n`nFICHIER ACTUEL ($($c.Name)) :`n``````html`n$code`n```````n`nCorrige SEULEMENT ces défauts, avec des blocs AVANT / APRES. Garde tout ce qui marche."
        }
        $perdues = @($avantF | Where-Object { $n = $_; -not ($code -match ($fonctions | Where-Object { $_.n -eq $n }).r) })
        $l = [pscustomobject]@{ modele = $m; cas = $c.BaseName; repare = $t.ok; defauts = "$($t0.defauts.Count) → $($t.defauts.Count)"; perdues = ($perdues -join ','); blocs = $appl.Trim(); tours = $tours; secondes = $total; tok_s = (($vit | Measure-Object -Average).Average) }
        if ($Renfort) { $l.modele = "$m + $Renfort" }; $lignes += $l
        Write-Host ("  {0,-24} {1,-6} défauts {2,-7} blocs {3,-9} {4,5} s  {5} tok/s {6}" -f $l.cas, $(if ($l.repare) { 'RÉPARÉ' } else { 'raté' }), $l.defauts, $l.blocs, $l.secondes, [math]::Round($l.tok_s, 1), $(if ($l.perdues) { "PERDU : $($l.perdues)" })) -ForegroundColor $(if ($l.repare -and -not $l.perdues) { 'Green' } else { 'Yellow' })
    }
}
# synthèse et rapport
$stamp = Get-Date -Format 'yyyyMMdd_HHmm'
$md = "# Banc de code ($stamp)`n`nCas : $($listeCas.Count) pages cassées réelles · corrections permises : $Corrections · contexte : $Ctx`n`n| Modèle | Réparées | Fonctions perdues | Temps total | Temps moyen par cas | Vitesse (tokens/s) |`n|---|---|---|---|---|---|`n"
foreach ($g in ($lignes | Group-Object modele)) {
    $rep = @($g.Group | Where-Object { $_.repare -and -not $_.perdues }).Count
    $md += "| $($g.Name) | **$rep/$($g.Count)** | $(@($g.Group | Where-Object { $_.perdues }).Count) | $([math]::Round(($g.Group | Measure-Object secondes -Sum).Sum / 60, 1)) min | $([math]::Round(($g.Group | Measure-Object secondes -Average).Average)) s | $([math]::Round(($g.Group | Measure-Object tok_s -Average).Average, 1)) |`n"
    Write-Host ("{0} : {1}/{2} réparées, {3} min" -f $g.Name, $rep, $g.Count, [math]::Round(($g.Group | Measure-Object secondes -Sum).Sum / 60, 1)) -ForegroundColor Cyan
}
$md += "`n## Détail`n`n| Modèle | Cas | Réparé | Défauts | Blocs appliqués | Tours | Secondes | Perdu |`n|---|---|---|---|---|---|---|---|`n"
foreach ($l in $lignes) { $md += "| $($l.modele) | $($l.cas) | $(if ($l.repare) { 'oui' } else { 'non' }) | $($l.defauts) | $($l.blocs) | $($l.tours) | $($l.secondes) | $($l.perdues) |`n" }
$rap = Join-Path $PSScriptRoot "rapports\code-$stamp.md"
[IO.File]::WriteAllText($rap, $md, (New-Object Text.UTF8Encoding $true))
Write-Host "Rapport : $rap"
