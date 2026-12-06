# Rejoue les VRAIES demandes de l'utilisateur (parcours.jsonl, hors banc) dans le code du jour, avec les vrais modèles, en simulation
# (-Simuler : rien n'est modifié sur le PC, Goose n'est jamais lancé). Les demandes à moins de 30 min d'écart forment une
# conversation : son fil est gardé d'une demande à l'autre (OOTA_CONVERSATION, fichier temporaire).
# Résultat : amelioration\rapports\rejeu-<date>.md (lisible) et .json (pour comparer deux rejeux : -Comparer).
# Usage : rejouer-vraies-demandes.ps1 [-Depuis 2026-11-23] [-Jusqu 2026-11-28] [-Max 0] [-Delai 600]
#         rejouer-vraies-demandes.ps1 -Comparer rapports\rejeu-A.json,rapports\rejeu-B.json
# 28/11/2026 : écrit pour mesurer la refonte de l'aiguillage.
# 28/11/2026 (soir, plan fiabilité, étape 2) : la 1re version tapait toute la conversation dans UNE fenêtre d'oOTA par l'entrée
# standard ; elle jouait 75 demandes en 76 s (la fenêtre lisait l'entrée redirigée de travers et s'arrêtait). Maintenant : UNE
# demande = UN oOTA lancé avec -Question (le chemin des bancs), le fil gardé par le fichier de conversation, un délai par demande.
# Sécurité : -Simuler partout ; les commandes « ! » (« !retiens » écrirait le profil) sont sautées ; le carnet des lieux est une
# copie (localiser ne retient rien dans le vrai) ; OOTA_ESSAI : rien n'est ajouté aux réalisations d'oOTA.
param([string]$Depuis = '2026-11-23', [string]$Jusqu = '2026-11-28', [int]$Max = 0, [int]$Delai = 600, [string[]]$Comparer)
$ici = $PSScriptRoot
$racine = Split-Path $ici
$assistant = Join-Path $racine 'assistant.ps1'
$fParcours = Join-Path (Split-Path $ici) 'donnees\parcours.jsonl'

function Lire-Rejeu([string]$f) { [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | ConvertFrom-Json }
function Stats($lignes, [string]$champDuree) {
    $dur = @($lignes | ForEach-Object { [double]($_.$champDuree) } | Where-Object { $_ -ge 0 })
    $tri = @($dur | Sort-Object); $med = if ($tri.Count) { $tri[[int][math]::Floor($tri.Count / 2)] } else { 0 }
    [pscustomobject]@{ n = $dur.Count; total_min = [math]::Round(($dur | Measure-Object -Sum).Sum / 60, 1); mediane_s = [math]::Round($med, 1)
                       max_s = [math]::Round(($dur | Measure-Object -Maximum).Maximum); plus_2min = @($dur | Where-Object { $_ -gt 120 }).Count; plus_5min = @($dur | Where-Object { $_ -gt 300 }).Count }
}
if ($Comparer) {
    $a = Lire-Rejeu $Comparer[0]; $b = Lire-Rejeu $Comparer[1]
    foreach ($x in @(@('A', $a, $Comparer[0]), @('B', $b, $Comparer[1]))) {
        $s = Stats $x[1].demandes 'apres_s'
        $nIa = @($x[1].demandes | ForEach-Object { [int]$_.apres_ia }); $moy = if ($nIa.Count) { [math]::Round(($nIa | Measure-Object -Average).Average, 2) } else { 0 }
        $jug = @($x[1].demandes | Where-Object { $_.verdict }); $justes = @($jug | Where-Object { $_.verdict -eq 'juste' }).Count
        Write-Output ("{0} ({1}) : {2} demandes, {3} min, médiane {4} s, max {5} s, > 2 min : {6}, IA par demande : {7}, justes à la relecture : {8}/{9}" -f $x[0], (Split-Path $x[2] -Leaf), $s.n, $s.total_min, $s.mediane_s, $s.max_s, $s.plus_2min, $moy, $justes, $jug.Count)
    }
    exit 0
}

$demandes = @(Get-Content $fParcours -Encoding UTF8 | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} } |
    Where-Object { -not $_.banc -and -not $_.essai -and $_.date -ge $Depuis -and $_.date -lt $Jusqu -and $_.demande })
if ($Max -gt 0) { $demandes = @($demandes | Select-Object -First $Max) }
$convs = New-Object System.Collections.ArrayList; $cour = $null; $avant = $null
foreach ($d in $demandes) {
    $t = [datetime]$d.date
    if (-not $cour -or ($t - $avant).TotalMinutes -gt 30) { $cour = New-Object System.Collections.ArrayList; [void]$convs.Add($cour) }
    [void]$cour.Add($d); $avant = $t
}
Write-Host "$($demandes.Count) demandes, $($convs.Count) conversations" -ForegroundColor Cyan

# copies jetables : conversation, carnet des lieux
$tmp = Join-Path $env:TEMP "oota_rejeu_$PID"; New-Item -ItemType Directory -Force $tmp | Out-Null
$fConv = Join-Path $tmp 'conversation.json'
$fCarnet = Join-Path $tmp 'lieux.json'
$vraiCarnet = Join-Path $racine 'connaissances\lieux.json'
if (Test-Path $vraiCarnet) { Copy-Item $vraiCarnet $fCarnet -Force }
$envRejeu = @{ OOTA_SANS_TABLEAU = '1'; OOTA_CONVERSATION = $fConv; OOTA_CARNET = $fCarnet; OOTA_ESSAI = '1'; OOTA_SANS_WT = '1'; OOTA_SANS_VOIX = '1' }

function Nombre-IA($p) { $n = 0; foreach ($e in @($p.etapes)) { $n += @($e.appels | Where-Object { $_ }).Count }; $n }
function Modeles-De($p) { @(@($p.etapes) | ForEach-Object { @($_.appels) | ForEach-Object { $_.modele } } | Where-Object { $_ } | Select-Object -Unique) }
function Chemin-De($p) { if ($p.chemin) { [string]$p.chemin } else { (@($p.etapes) | ForEach-Object { $_.quoi } | Where-Object { $_ }) -join ' > ' } }
function Reponse-De($p) { $r = @($p.etapes | Where-Object { $_.quoi -eq 'reponse' -and $_.texte }) | Select-Object -Last 1; if ($r) { ([string]$r.texte -replace '\s+', ' ').Trim() } else { '' } }
function Decision-De($p) { $d = @($p.etapes | Where-Object { $_.quoi -eq 'decision' }) | Select-Object -Last 1; if ($d) { "$($d.type)$(if ($d.sujet -and $d.sujet -ne 'aucun') { "/$($d.sujet)" })$(if ($d.outil) { " outil=$($d.outil)" })$(if ($d.fiche -and $d.fiche -ne 'aucune') { " fiche=$($d.fiche)" })" } else { '' } }

$resultats = New-Object System.Collections.ArrayList
$chronoTout = [Diagnostics.Stopwatch]::StartNew()
$i = 0; $k = 0
foreach ($c in $convs) {
    $i++
    Remove-Item $fConv -ErrorAction SilentlyContinue
    foreach ($d in $c) {
        $k++
        $q = ([string]$d.demande -replace '\s*\r?\n\s*', ' ').Trim()
        $ligne = [ordered]@{ n = $k; conv = $i; date = $d.date; demande = $q; avant_s = [double]$d.duree_s; avant_chemin = (Chemin-De $d); avant_decision = (Decision-De $d)
                             avant_ia = (Nombre-IA $d); avant_reponse = (Reponse-De $d); apres_s = -1; apres_chemin = ''; apres_decision = ''; apres_categorie = ''; apres_ia = 0
                             apres_modeles = @(); apres_reponse = ''; affiche = ''; statut = ''; verdict = ''; remarque = '' }
        if ($q -match '^\s*!') { $ligne.statut = 'sautée (commande « ! »)'; [void]$resultats.Add([pscustomobject]$ligne); continue }
        $nbAvant = @(Get-Content $fParcours -Encoding UTF8).Count
        $fSortie = Join-Path $tmp "sortie_$k.txt"
        $si = New-Object Diagnostics.ProcessStartInfo 'powershell.exe', ('-NoProfile -ExecutionPolicy Bypass -Command "[Console]::OutputEncoding = [Text.Encoding]::UTF8; & ''' + $assistant + ''' -Question $env:OOTA_REJEU_Q -Simuler *>&1 | Out-File -LiteralPath $env:OOTA_REJEU_SORTIE -Encoding utf8"')
        $si.UseShellExecute = $false; $si.CreateNoWindow = $true
        foreach ($e in $envRejeu.Keys) { $si.EnvironmentVariables[$e] = $envRejeu[$e] }
        $si.EnvironmentVariables['OOTA_REJEU_Q'] = $q; $si.EnvironmentVariables['OOTA_REJEU_SORTIE'] = $fSortie
        $chrono = [Diagnostics.Stopwatch]::StartNew()
        $pr = [Diagnostics.Process]::Start($si)
        if (-not $pr.WaitForExit($Delai * 1000)) { & taskkill /T /F /PID $pr.Id 2>$null | Out-Null; $ligne.statut = "coupée après $Delai s" } else { $ligne.statut = 'jouée' }
        $ligne.apres_s = [math]::Round($chrono.Elapsed.TotalSeconds, 1)
        if (Test-Path $fSortie) { $ligne.affiche = ((Get-Content $fSortie -Encoding UTF8 | Where-Object { $_ -notmatch "^=== oOTA|^\s+! = commandes|je me souviens de notre conversation|^'stop' = m'arr" }) -join "`n").Trim() }
        $nouv = @(Get-Content $fParcours -Encoding UTF8 | Select-Object -Skip $nbAvant | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} } | Where-Object { $_.banc })
        $p = $nouv | Select-Object -Last 1
        if ($p) {
            $ligne.apres_chemin = Chemin-De $p; $ligne.apres_decision = Decision-De $p; $ligne.apres_categorie = [string]$p.categorie
            $ligne.apres_ia = 0; foreach ($x in $nouv) { $ligne.apres_ia += Nombre-IA $x }
            $ligne.apres_modeles = @($nouv | ForEach-Object { Modeles-De $_ } | Select-Object -Unique); $ligne.apres_reponse = Reponse-De $p
        }
        [void]$resultats.Add([pscustomobject]$ligne)
        Write-Host ("[{0}/{1}] conv {2} : {3} s, {4} IA, {5} | {6}" -f $k, $demandes.Count, $i, $ligne.apres_s, $ligne.apres_ia, $ligne.apres_chemin, $(if ($q.Length -gt 60) { $q.Substring(0, 60) + '…' } else { $q }))
    }
}
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

# --- rapport ---
$horo = Get-Date -Format 'yyyyMMdd_HHmm'
$fJson = Join-Path $ici "rapports\rejeu-$horo.json"
[IO.File]::WriteAllText($fJson, ([pscustomobject]@{ depuis = $Depuis; jusqu = $Jusqu; fait_le = (Get-Date -Format 's'); duree_min = [math]::Round($chronoTout.Elapsed.TotalMinutes, 1); demandes = @($resultats) } | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $true))
$joues = @($resultats | Where-Object { $_.statut -ne 'sautée (commande « ! »)' })
$sAv = Stats $joues 'avant_s'; $sAp = Stats $joues 'apres_s'
$iaAv = [math]::Round((@($joues | ForEach-Object { [int]$_.avant_ia }) | Measure-Object -Average).Average, 2)
$iaAp = [math]::Round((@($joues | ForEach-Object { [int]$_.apres_ia }) | Measure-Object -Average).Average, 2)
$l = @("# Rejeu des vraies demandes ($Depuis -> $Jusqu), $(Get-Date -Format 'dd/MM/yyyy HH:mm')", '',
       "Simulation : Goose n'est pas lancé et les actions ne sont pas faites, donc « après » ne compte que l'aiguillage, les outils en lecture, les réponses et le juge. Durée du rejeu : $([math]::Round($chronoTout.Elapsed.TotalMinutes)) min. Données : ``$(Split-Path $fJson -Leaf)``.", '',
       '| | Avant (vrai usage) | Après (code du jour, simulation) |', '|---|---|---|',
       "| Demandes jouées | $($sAv.n) | $($sAp.n) ($(@($resultats | Where-Object { $_.statut -like 'coupée*' }).Count) coupées, $(@($resultats | Where-Object { $_.statut -like 'sautée*' }).Count) sautées) |",
       "| Durée totale | $($sAv.total_min) min | $($sAp.total_min) min |", "| Médiane | $($sAv.mediane_s) s | $($sAp.mediane_s) s |", "| Plus longue | $($sAv.max_s) s | $($sAp.max_s) s |",
       "| > 2 min / > 5 min | $($sAv.plus_2min) / $($sAv.plus_5min) | $($sAp.plus_2min) / $($sAp.plus_5min) |", "| Appels d'IA par demande (moyenne) | $iaAv | $iaAp |", '',
       '## Chemins pris (après)')
foreach ($g in @($joues | Group-Object { ($_.apres_decision -split ' ')[0] } | Sort-Object Count -Descending)) { $l += "- $(if ($g.Name) { $g.Name } else { '(aucune décision notée)' }) : $($g.Count)" }
$l += ''; $l += '## Détail'
foreach ($r in $resultats) {
    $l += "### $($r.n). $($r.demande)"
    $l += "- avant : $([math]::Round($r.avant_s)) s, $($r.avant_ia) IA, $($r.avant_decision) | $($r.avant_chemin)"
    $l += "  - réponse : $(if ($r.avant_reponse.Length -gt 300) { $r.avant_reponse.Substring(0, 300) + '…' } else { $r.avant_reponse })"
    $l += "- après : $($r.statut), $([math]::Round($r.apres_s)) s, $($r.apres_ia) IA ($($r.apres_modeles -join ', ')), $($r.apres_decision) | $($r.apres_chemin)"
    $rep = if ($r.apres_reponse) { $r.apres_reponse } else { (($r.affiche -split "`n") | Select-Object -Last 4) -join ' / ' }
    $l += "  - réponse : $(if ($rep.Length -gt 400) { $rep.Substring(0, 400) + '…' } else { $rep })"
}
$fMd = Join-Path $ici "rapports\rejeu-$horo.md"
[IO.File]::WriteAllText($fMd, ($l -join "`r`n"), (New-Object Text.UTF8Encoding $true))
Write-Host "Rapport : $fMd" -ForegroundColor Cyan
