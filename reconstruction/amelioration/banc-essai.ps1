# Banc d'essai d'oOTA et de Goose : mesure si le système s'améliore après chaque changement.
# Usage :
#   banc-essai.ps1                      -> tout (aiguillage ~2 min + Goose ~10-15 min)
#   banc-essai.ps1 -Aiguillage          -> seulement le choix d'oOTA (rapide)
#   banc-essai.ps1 -Goose               -> seulement les tâches Goose
#   banc-essai.ps1 -Modele qwen3:8b     -> tester Goose avec un autre modèle
#   banc-essai.ps1 -Seulement meteo,jeux-seul   -> quelques tests Goose seulement
#   -Ouvrir : ouvre le rapport à la fin
#   banc-essai.ps1 -Goose -Auto         -> ajoute les tests faits tout seuls à partir des vrais échecs (banc-auto.json,
#                                          rempli par echecs-vers-banc.py, idée n°16 du 16/11/2026)
# Les tâches Goose sont en lecture seule (rien n'est modifié sur le PC).
# Code de sortie : 2 si un test qui passait au dernier essai rate maintenant (régression), sinon 0.
#   -ProfilComplet : Goose avec TOUTES ses extensions (comme avant le 17/11), au lieu de celles qu'oOTA choisit selon la demande
param([switch]$Aiguillage, [switch]$Outils, [switch]$Goose, [string]$Modele = 'qwen3.5:4b', [string[]]$Seulement, [switch]$Ouvrir, [int]$DelaiMax = 300, [switch]$Auto, [switch]$ProfilComplet)
. "$PSScriptRoot\commun.ps1"
. (Join-Path (Split-Path $PSScriptRoot) 'outils\extensions-goose.ps1')   # idée n°2 : mêmes extensions que dans oOTA
if (-not $Aiguillage -and -not $Goose -and -not $Outils) { $Aiguillage = $true; $Outils = $true; $Goose = $true }
$scoreO = ''
if ($Seulement) { $Seulement = @($Seulement -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }   # « a,b » arrive en un seul texte avec -File

$tests = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'banc-essai.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$assistant = Join-Path (Split-Path $PSScriptRoot) 'assistant.ps1'
$fiches = "$env:USERPROFILE\.agents\skills"
$stamp = Get-Date -Format 'yyyyMMdd_HHmm'
$debut = Get-Date
$resultats = New-Object System.Collections.ArrayList
$scoreA = ''; $scoreG = ''; $triMoyen = ''
$tempsTri = New-Object System.Collections.ArrayList

# ---------------------------------------------------------------- 1. Aiguillage
if ($Aiguillage) {
    Write-Host "`n=== Aiguillage d'oOTA ($(@($tests.aiguillage).Count) questions) ===" -ForegroundColor Cyan
    $ok = 0
    foreach ($t in $tests.aiguillage) {
        $chronoA = [Diagnostics.Stopwatch]::StartNew()
        $tout = (& $assistant -Test -Question $t.q 6>&1 | Out-String)
        $dureeA = [math]::Round($chronoA.Elapsed.TotalSeconds, 1)
        $tri = ''; if ($tout -match 'tri : ([\d,.]+) s') { $tri = $Matches[1] }   # temps du tri seul, affiché par assistant.ps1 -Test
        $sortie = ''; if ($tout -match '→\s*(.+)') { $sortie = $Matches[1] }   # seulement la ligne du choix (la bannière contient « conseil »)
        Get-Job | Remove-Job -Force -ErrorAction SilentlyContinue
        $type = 'inconnu'
        if ($sortie -match 'Commande directe') { $type = 'action' }   # 20/11/2026 : réglage clair fait par le code (wifi, son…), fiche parametres-windows
        elseif ($sortie -match "Mission d'équipe") { $type = 'mission' }
        elseif ($sortie -match 'Expert ') { $type = 'expert' }
        elseif ($sortie -match 'Mesure directe') { $type = 'mesure' }
        elseif ($sortie -match "Outil d.oOTA") { $type = 'action' }
        elseif ($sortie -match 'Réponse directe') { $type = 'simple' }
        elseif ($sortie -match 'Recherche Internet') { $type = 'recent' }
        elseif ($sortie -match 'Conseil') { $type = 'important' }
        elseif ($sortie -match 'Goose agit') { $type = 'action' }
        $fiche = 'aucune'; if ($sortie -match 'fiche : ([\w-]+)') { $fiche = $Matches[1] } elseif ($sortie -match 'Commande directe : (?!noter)') { $fiche = 'parametres-windows' }
        $sujet = ''; if ($sortie -match 'sujet : ([\w-]+)') { $sujet = $Matches[1] }
        $raison = @()
        if ($type -ne $t.type) { $raison += "type « $type » au lieu de « $($t.type) »" }
        if ($t.fiche -and $fiche -ne $t.fiche) { $raison += "fiche « $fiche » au lieu de « $($t.fiche) »" }
        if ($t.sujet -and $sujet -ne $t.sujet) { $raison += "expert « $sujet » au lieu de « $($t.sujet) »" }
        $reussi = $raison.Count -eq 0; if ($reussi) { $ok++ }
        $obtenu = $type; if ($sujet) { $obtenu += " ($sujet)" }; if ($fiche -ne 'aucune') { $obtenu += " + $fiche" }
        if ($tri) { $obtenu += " [tri $tri s]" }
        [void]$resultats.Add([pscustomobject]@{ partie = 'aiguillage'; id = $t.q; ok = $reussi; duree = $dureeA; detail = $obtenu; raison = ($raison -join ' ; ') })
        [void]$tempsTri.Add($(if ($tri) { [double]($tri -replace ',', '.') } else { $dureeA }))
        $c = 'Green'; $m = 'OK  '; if (-not $reussi) { $c = 'Red'; $m = 'RATÉ' }
        Write-Host ("  [{0}] {1}  → {2}  ({3} s)" -f $m, (Couper $t.q 60), $obtenu, $dureeA) -ForegroundColor $c
    }
    $scoreA = "$ok/$(@($tests.aiguillage).Count)"
    $triMoyen = [math]::Round((($tempsTri | Measure-Object -Average).Average), 1)
}

# ---------------------------------------------------------------- 1 bis. Outils d'oOTA (étape 3 du plan)
# Chaque demande passe par assistant.ps1 -Simuler : les outils qui MODIFIENT le PC sont seulement affichés
# (on vérifie le premier appel : bon outil + bons paramètres), ceux en lecture seule sont vraiment lancés.
if ($Outils) {
    Write-Host "`n=== Outils d'oOTA ($(@($tests.outils).Count) demandes, modifications simulées) ===" -ForegroundColor Cyan
    $ok = 0
    foreach ($t in $tests.outils) {
        $chronoO = [Diagnostics.Stopwatch]::StartNew()
        $tout = (& $assistant -Question $t.q -Simuler 6>&1 | Out-String)
        $dureeO = [math]::Round($chronoO.Elapsed.TotalSeconds, 1)
        Get-Job | Remove-Job -Force -ErrorAction SilentlyContinue
        $raison = @()
        $appel = if ($tout -match 'oOTA lance : (\S+) ?(.*?)\s{3}\((modifie|lecture)') { [pscustomobject]@{ outil = $Matches[1]; args = $Matches[2].Trim() } } else { $null }
        if (-not $appel) { $raison += "aucun outil lancé" + $(if ($tout -match 'Goose prend le relais \(([^)]*)\)') { " (relais Goose : $($Matches[1]))" } elseif ($tout -match '→\s*(.+)') { " (choix : $($Matches[1].Trim()))" }) }
        else {
            if ($appel.outil -ne $t.outil) { $raison += "outil « $($appel.outil) » au lieu de « $($t.outil) »" }
            if ($t.args -and $appel.args -notmatch $t.args) { $raison += "paramètres « $($appel.args) »" }
            if ($tout -match "Goose prend le relais") { $raison += "l'outil a échoué, relais Goose" }
            if ($t.reponse -and $tout -notmatch $t.reponse) { $raison += "réponse sans le résultat attendu" }
        }
        $reussi = $raison.Count -eq 0; if ($reussi) { $ok++ }
        $obtenu = if ($appel) { "$($appel.outil) $($appel.args)" } else { '-' }
        [void]$resultats.Add([pscustomobject]@{ partie = 'outils'; id = $t.q; ok = $reussi; duree = $dureeO; detail = $obtenu; raison = ($raison -join ' ; ') })
        $c = 'Green'; $m = 'OK  '; if (-not $reussi) { $c = 'Red'; $m = 'RATÉ' }
        Write-Host ("  [{0}] {1}  → {2}  ({3} s){4}" -f $m, (Couper $t.q 50), $obtenu, $dureeO, $(if ($raison) { ' : ' + ($raison -join ' ; ') })) -ForegroundColor $c
    }
    $scoreO = "$ok/$(@($tests.outils).Count)"
}

# ---------------------------------------------------------------- 2. Tâches Goose
if ($Goose) {
    $tousGoose = @($tests.goose)
    $fAuto = Join-Path $PSScriptRoot 'banc-auto.json'
    if (($Auto -or ($Seulement | Where-Object { $_ -like 'auto-*' })) -and (Test-Path $fAuto)) { $tousGoose += @([IO.File]::ReadAllText($fAuto, [Text.Encoding]::UTF8) | ConvertFrom-Json | ForEach-Object { $_ }) }
    $liste = @($tousGoose | Where-Object { -not $Seulement -or $Seulement -contains $_.id })
    Write-Host "`n=== Tâches Goose avec $Modele ($($liste.Count) tests, 30 s à 3 min chacun) ===" -ForegroundColor Cyan
    $ok = 0
    Set-Location $env:USERPROFILE
    foreach ($t in $liste) {
        $nom = "banc_$($t.id)_$stamp"
        $consigne = $t.q
        if ($t.fiche) {   # même consigne que celle d'oOTA quand il impose une fiche
            $consigne = "Commence par lire la fiche de procédure avec cette commande : Get-Content -Raw `"$fiches\$($t.fiche)\SKILL.md`" ; puis suis ses étapes à la lettre pour répondre à la demande suivante. Demande de l'utilisateur : $($t.q)"
        }
        Write-Host "  … $($t.id)" -NoNewline
        $log = Join-Path $env:TEMP "banc_$($t.id).log"
        $chrono = [Diagnostics.Stopwatch]::StartNew()
        $argsG = @('run', '--name', $nom, '--model', $Modele)
        if (-not $ProfilComplet) {   # Start-Process colle les arguments tels quels : ceux qui ont des espaces sont mis entre guillemets ici
            $ext = Extensions-Goose $t.q -Fiche $(if ($t.fiche) { $t.fiche } else { 'aucune' })   # un tableau (pas dans un tuyau : il arriverait en un seul texte)
            foreach ($e in $ext) { $argsG += $(if ($e -match '\s') { "`"$e`"" } else { $e }) }
        }
        $argsG += @('-t', ('"' + ($consigne -replace '"', '\"') + '"'))
        $p = Start-Process $GooseExe -ArgumentList $argsG -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
        $fini = $p.WaitForExit($DelaiMax * 1000)
        if (-not $fini) { try { $p.Kill() } catch {} }
        $duree = [int]$chrono.Elapsed.TotalSeconds
        $raison = @()
        if (-not $fini) { $raison += "trop long (> $DelaiMax s)" }
        $s = Get-GooseSessions | Where-Object { $_.name -eq $nom } | Select-Object -First 1
        $lu = $null; if ($s) { $lu = Read-GooseSession $s.id }
        if (-not $lu) {
            $err = ''; if (Test-Path "$log.err") { $err = Couper (Get-Content "$log.err" -Raw) 200 }
            $raison += "aucune session trouvée $err"; $rep = ''
        } else {
            $d = @(Get-Demandes $lu)
            $outilsUtilises = (@($d | ForEach-Object { $_.outils }) -join ' ')
            $commandes = (@($lu.Evenements | Where-Object genre -eq 'appel' | ForEach-Object { $_.args }) -join ' ')
            $rep = ''; if ($d.Count) { $rep = $d[$d.Count - 1].reponse }
            $graves = @($d | ForEach-Object { $_.incidents } | Where-Object { $_.type -ne "erreur d'outil" -and $_.type -ne 'utilisateur mécontent' })
            if ($t.outil -and $outilsUtilises -notmatch $t.outil) { $raison += "outil « $($t.outil) » pas utilisé (outils : $outilsUtilises)" }
            if ($t.commande -and $commandes -notmatch $t.commande) { $raison += "commande attendue absente" }
            if ($t.reponse -and $rep -notmatch $t.reponse) { $raison += "réponse incorrecte : « $(Couper $rep 120) »" }
            if ($t.interdit -and $rep -match $t.interdit) { $raison += "réponse interdite : « $(Couper $rep 120) »" }
            foreach ($g in $graves) { $raison += "$($g.type) ($(Couper $g.detail 80))" }
        }
        $reussi = $raison.Count -eq 0; if ($reussi) { $ok++ }
        [void]$resultats.Add([pscustomobject]@{ partie = 'goose'; id = $t.id; ok = $reussi; duree = $duree; detail = (Couper $rep 150); raison = ($raison -join ' ; ') })
        if ($reussi) { Write-Host "`r  [OK  ] $($t.id) ($duree s)" -ForegroundColor Green }
        else { Write-Host "`r  [RATÉ] $($t.id) ($duree s) : $($raison -join ' ; ')" -ForegroundColor Red }
        Remove-Item $log, "$log.err" -ErrorAction SilentlyContinue
    }
    $scoreG = "$ok/$($liste.Count)"
}

# ---------------------------------------------------------------- 3. Rapport
$dureeTotale = [int]((Get-Date) - $debut).TotalMinutes
$precedentF = Join-Path $PSScriptRoot 'donnees\banc-dernier.json'
$precedent = @{}
if (Test-Path $precedentF) { foreach ($r in ([IO.File]::ReadAllText($precedentF, [Text.Encoding]::UTF8) | ConvertFrom-Json)) { $precedent["$($r.partie)|$($r.id)"] = $r.ok } }

$md = New-Object System.Text.StringBuilder
[void]$md.AppendLine("# Banc d'essai — $(Get-Date -Format 'dd/MM/yyyy HH:mm')")
[void]$md.AppendLine("")
if ($scoreA) { [void]$md.AppendLine("- **Aiguillage d'oOTA : $scoreA**") }
if ($triMoyen) { [void]$md.AppendLine("- Temps moyen du tri : $triMoyen s par question") }
if ($scoreO) { [void]$md.AppendLine("- **Outils d'oOTA : $scoreO** (temps moyen $([math]::Round((@($resultats | Where-Object partie -eq 'outils').duree | Measure-Object -Average).Average, 1)) s)") }
if ($scoreG) { [void]$md.AppendLine("- **Tâches Goose ($Modele) : $scoreG**") }
[void]$md.AppendLine("- Durée : $dureeTotale min")
$changes = @($resultats | Where-Object { $precedent.ContainsKey("$($_.partie)|$($_.id)") -and $precedent["$($_.partie)|$($_.id)"] -ne $_.ok })
if ($changes.Count) {
    [void]$md.AppendLine("`n## Changements depuis le dernier essai")
    foreach ($c in $changes) { $sens = '❌ régression'; if ($c.ok) { $sens = '✅ corrigé' }; [void]$md.AppendLine("- $sens : $($c.id)") }
}
foreach ($partie in 'aiguillage', 'outils', 'goose') {
    $r = @($resultats | Where-Object partie -eq $partie); if (-not $r.Count) { continue }
    [void]$md.AppendLine("`n## $(switch ($partie) { 'goose' { 'Tâches Goose' } 'outils' { "Outils d'oOTA" } default { 'Aiguillage' } })")
    [void]$md.AppendLine("| | Test | Durée | Résultat / raison |`n|---|---|---|---|")
    foreach ($x in $r) {
        $icone = '✅'; $txt = $x.detail; if (-not $x.ok) { $icone = '❌'; $txt = $x.raison }
        $txt = ($txt -replace '\|', '/' -replace '\s+', ' ')
        [void]$md.AppendLine("| $icone | $($x.id) | $(if ($x.duree) { "$($x.duree) s" }) | $txt |")
    }
}
[void]$md.AppendLine("`n---`nPour corriger les tests ratés : demande à Claude « fais la revue du banc d'essai ».")
$rapport = Join-Path $PSScriptRoot "rapports\banc-$stamp.md"
[IO.File]::WriteAllText($rapport, $md.ToString(), $Utf8SansBom)

# Mémorise les résultats (comparaison au prochain essai) + historique
$tous = @($resultats)
if (Test-Path $precedentF) {   # garde les résultats des tests non relancés cette fois
    $deja = @{}; foreach ($x in $tous) { $deja["$($x.partie)|$($x.id)"] = 1 }
    $tous += @([IO.File]::ReadAllText($precedentF, [Text.Encoding]::UTF8) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { -not $deja["$($_.partie)|$($_.id)"] })
}
[IO.File]::WriteAllText($precedentF, (ConvertTo-Json @($tous) -Depth 4), $Utf8SansBom)
$hist = Join-Path $PSScriptRoot 'rapports\historique-banc.csv'
$ligne = [pscustomobject]@{ date = (Get-Date -Format 'yyyy-MM-dd HH:mm'); modele = $Modele; aiguillage = $scoreA; goose = $scoreG; minutes = $dureeTotale; tri_moyen_s = $triMoyen }
$ligne | Export-Csv $hist -Delimiter ';' -NoTypeInformation -Encoding UTF8 -Append -Force   # -Force : l'ancien fichier n'a pas la colonne tri_moyen_s

Write-Host "`nAiguillage : $scoreA   Outils : $scoreO   Goose : $scoreG   ($dureeTotale min)" -ForegroundColor Green
Write-Host "Rapport : $rapport" -ForegroundColor Green
if ($Ouvrir) { Start-Process notepad.exe $rapport }
# idée n°16 : un changement (fiche, .goosehints) n'est gardé que si le banc reste au vert -> code 2 = régression, à défaire
$regressions = @($changes | Where-Object { -not $_.ok })
if ($regressions.Count) { Write-Host "RÉGRESSION : $(($regressions | ForEach-Object id) -join ', ')" -ForegroundColor Red; exit 2 }
exit 0
