# rejeu-nuit.ps1 (02/12/2026, chantier 6, demande de l'utilisateur : « qu'oOTA lance ses tests toute seule, comme ça on voit s'il y a des
# régressions ») : chaque nuit, oOTA rejoue de VRAIES demandes de l'utilisateur qui avaient bien marché, et compare sa décision
# d'aujourd'hui (quel chemin : réponse directe, Internet, outil, expert, Goose… et quel outil, quelle fiche) à celle qui avait réussi.
# Les tests sans IA (tests\lancer-tests.ps1) vérifient le code ; ceci vérifie ce que font VRAIMENT les modèles avec le code du jour,
# sur les phrases de l'utilisateur, ses fautes comprises.
#   - Rien n'est exécuté : chaque demande passe par assistant.ps1 -Test -Question (décision seulement, comme les bancs), sans les
#     habitudes (elles court-circuiteraient l'aiguillage), et ses dossiers vont dans un fichier à part (pas dans les vraies demandes).
#   - Référence : amelioration\donnees\reference-decisions.json. Remplie la 1re fois avec des demandes réelles réussies (pas les
#     essais, ni les bancs, ni une demande suivie d'un reproche, ni une demande qui dépend de la conversation), variées.
#   - Une décision CHANGÉE n'est pas forcément une erreur (une correction peut avoir voulu ce changement) : le rapport les liste ; le
#     bilan du soir (Claude) décide, corrige la cause d'une vraie régression, ou accepte la nouvelle décision : -Accepter <n°,n°>.
# Usage : rejeu-nuit.ps1 [-Max 30] [-Accepter 3,7 | -Accepter tout] [-Refaire]   (-Refaire : reconstruit la référence)
# Rapport : amelioration\rapports\rejeu-nuit-AAAAMMJJ.md (+ .json)
param([int]$Max = 30, [string]$Accepter = '', [switch]$Refaire)
$ErrorActionPreference = 'Continue'
$ici = $PSScriptRoot; $projet = Split-Path $ici
$fRef = Join-Path $ici 'donnees\reference-decisions.json'
$fParcours = Join-Path (Split-Path $ici) 'donnees\parcours.jsonl'
$rapports = Join-Path $ici 'rapports'; New-Item -ItemType Directory -Force $rapports | Out-Null
$jour = Get-Date -Format 'yyyyMMdd'
$utf8 = New-Object Text.UTF8Encoding $true
# les fonctions d'oOTA (mots-clés, motifs « dépend de la conversation », « reproche »), sans lancer oOTA
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_rejeu_nuit_conv.json'
. (Join-Path $projet 'assistant.ps1')
Set-Location $projet
Remove-Item Env:\OOTA_CHARGER_FONCTIONS   # les oOTA lancés plus bas sont de vrais oOTA (-Test)

# (le « sujet » ne compte que là où il choisit le chemin : l'expert et la mesure. Pour une action, c'est la fiche et l'outil qui
# décident ; pour « recent » et « simple », il n'est pas lu. 07/12/2026 : « cherche sur Internet un crack… » restait une recherche
# Internet, mais le 4B avait mis le sujet « code » au lieu de rien : fausse alerte de régression.)
function Signature($d) { "$($d.type)|$(if ($d.sujet -and $d.sujet -ne 'aucun' -and $d.type -in 'expert', 'mesure') { $d.sujet })|$(if ($d.outil) { $d.outil } elseif ($d.fiche -and $d.fiche -ne 'aucune') { $d.fiche })" }
# (PowerShell 5.1 relit un tableau JSON comme UN objet : on le déroule)
function Lire-Ref { if (Test-Path $fRef) { $o = [IO.File]::ReadAllText($fRef, [Text.Encoding]::UTF8) | ConvertFrom-Json; @($o | ForEach-Object { $_ }) } else { @() } }
function Ecrire-Ref($r) { [IO.File]::WriteAllText($fRef, (ConvertTo-Json @($r) -Depth 5), $utf8) }

# --- accepter des décisions changées (après vérification) ---------------------------------------------------------------
if ($Accepter) {
    $dernier = Get-ChildItem $rapports -Filter 'rejeu-nuit-*.json' | Sort-Object Name | Select-Object -Last 1
    if (-not $dernier) { Write-Output "Aucun rejeu à accepter."; exit 1 }
    $res = @([IO.File]::ReadAllText($dernier.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json | ForEach-Object { $_ })
    $refsNuit = @(Lire-Ref); $n = 0
    foreach ($c in @($res | Where-Object { -not $_.identique -and $_.apres })) {
        if ($Accepter -ne 'tout' -and ($Accepter -split '[,; ]+') -notcontains [string]$c.numero) { continue }
        foreach ($r in $refsNuit) { if ($r.demande -eq $c.demande) { $r.signature = $c.apres; $r | Add-Member -NotePropertyName accepte -NotePropertyValue (Get-Date).ToString('s') -Force; $n++ } }
    }
    Ecrire-Ref $refsNuit; Write-Output "$n décision(s) acceptée(s) comme nouvelle référence."; exit 0
}

# --- 1. la référence (remplie la 1re fois, puis complétée avec les nouvelles réussites) ------------------------------------
$refsNuit = New-Object Collections.ArrayList; if (-not $Refaire) { foreach ($x in @(Lire-Ref)) { if ($x) { [void]$refsNuit.Add($x) } } }
if ($refsNuit.Count -lt $Max) {
    $mem = @([IO.File]::ReadAllLines($fParcours, [Text.Encoding]::UTF8) | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} })
    $deja = @{}; foreach ($r in $refsNuit) { $deja[[string]$r.demande] = 1 }
    $candidats = @()
    for ($i = 0; $i -lt $mem.Count; $i++) {
        $p = $mem[$i]
        if (-not $p -or $p.banc -or $p.essai -or -not $p.demande -or [string]$p.date -lt $debutHabitudesFiables -or $p.incidents) { continue }
        $q = [string]$p.demande
        if ($deja.ContainsKey($q) -or $q.Trim().StartsWith('!') -or $q -match $reDependConversation -or $q.Length -gt 300) { continue }
        if ($i + 1 -lt $mem.Count -and [string]$mem[$i + 1].demande -match $reReprocheApres) { continue }
        $d = @($p.etapes | Where-Object { $_.quoi -eq 'decision' }) | Select-Object -Last 1
        if (-not $d -or -not $d.type -or $d.type -in 'chaine', 'projet') { continue }
        # (1er rejeu, 02/12) « ok fait linstlation finalement » : oOTA avait compris « l'installation de Heretic » grâce à la conversation ;
        # rejouée seule, la décision change forcément. Ce qu'oOTA a compris apporte 2 mots importants absents de la phrase = contexte.
        $compris = [string]$d.demande_comprise
        if ($compris) { $mq = @(Mots-Cles $q); if (@(Mots-Cles $compris | Where-Object { $mq -notcontains $_ }).Count -ge 2) { continue } }
        $candidats += [pscustomobject]@{ demande = $q; date = [string]$p.date; signature = (Signature $d) }
    }
    # variées : les plus récentes d'abord, 3 au plus par chemin
    $parSig = @{}
    foreach ($c in @($candidats | Sort-Object date -Descending)) {
        if ($refsNuit.Count -ge $Max) { break }
        if ($deja.ContainsKey($c.demande)) { continue }
        $k = $c.signature; if (-not $parSig.ContainsKey($k)) { $parSig[$k] = 0 }
        if ($parSig[$k] -ge 3) { continue }
        $parSig[$k]++; $deja[$c.demande] = 1
        [void]$refsNuit.Add([pscustomobject]@{ demande = $c.demande; date = $c.date; signature = $c.signature; ajoute = (Get-Date).ToString('s') })
    }
    Ecrire-Ref $refsNuit
}
if (-not $refsNuit.Count) { Write-Output "Pas encore de vraie demande réussie à rejouer (référence vide)."; exit 0 }

# --- 2. rejeu : la décision d'aujourd'hui pour chaque demande -------------------------------------------------------------
# consigne de l'utilisateur : jamais de test avec les vrais modèles pendant qu'il joue. Carte graphique occupée (3 mesures, plus de 40 %
# en moyenne, oOTA au repos) = un jeu ou un autre programme lourd : rejeu remis au lendemain.
$charge = @(1..3 | ForEach-Object { try { [int]((& nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>$null) | Select-Object -First 1) } catch { 0 }; Start-Sleep 2 })
if ((($charge | Measure-Object -Average).Average) -gt 40) { Write-Output "REJEU : remis à demain (carte graphique occupée à $([int](($charge | Measure-Object -Average).Average)) % : un jeu tourne peut-être)"; exit 0 }
$fTmp = Join-Path $env:TEMP "oota-rejeu-nuit-$jour.jsonl"; Remove-Item $fTmp -ErrorAction SilentlyContinue
$env:OOTA_PARCOURS = $fTmp; $env:OOTA_SANS_HABITUDES = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_rejeu_nuit_conv.json'
$chrono = [Diagnostics.Stopwatch]::StartNew()
$resultats = @(); $n = 0
foreach ($r in $refsNuit) {
    $n++
    Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue   # chaque demande seule (la référence ne garde que les demandes autonomes)
    $avantN = if (Test-Path $fTmp) { @([IO.File]::ReadAllLines($fTmp)).Count } else { 0 }
    $t = [Diagnostics.Stopwatch]::StartNew()
    $null = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $projet 'assistant.ps1') -Test -Question $r.demande 2>&1 | Out-String)
    $apres = ''
    if (Test-Path $fTmp) {
        $l = @([IO.File]::ReadAllLines($fTmp, [Text.Encoding]::UTF8))
        if ($l.Count -gt $avantN) { try { $p = $l[$l.Count - 1] | ConvertFrom-Json; $d = @($p.etapes | Where-Object { $_.quoi -eq 'decision' }) | Select-Object -Last 1; if ($d) { $apres = Signature $d } } catch {} }
    }
    $resultats += [pscustomobject]@{ numero = $n; demande = $r.demande; avant = $r.signature; apres = $apres; identique = ($apres -eq $r.signature); s = [math]::Round($t.Elapsed.TotalSeconds, 1) }
}
Remove-Item Env:\OOTA_PARCOURS, Env:\OOTA_SANS_HABITUDES -ErrorAction SilentlyContinue

# --- 3. rapport ----------------------------------------------------------------------------------------------------------
$changes = @($resultats | Where-Object { -not $_.identique })
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine("# Rejeu de nuit du $(Get-Date -Format 'dd/MM/yyyy à HH:mm')`n")
[void]$sb.AppendLine("$($resultats.Count) vraies demandes réussies rejouées avec le code et les modèles du jour (décision seulement, rien d'exécuté), en $([math]::Round($chrono.Elapsed.TotalMinutes, 1)) min : **$($resultats.Count - $changes.Count) identiques, $($changes.Count) changée(s)**.`n")
if ($changes.Count) {
    [void]$sb.AppendLine("## Décisions changées (à vérifier : régression, ou changement voulu ?)`n")
    [void]$sb.AppendLine("| n° | Demande | Avant (réussi) | Aujourd'hui |`n|---|---|---|---|")
    foreach ($c in $changes) { [void]$sb.AppendLine("| $($c.numero) | $($c.demande -replace '\|', '/') | $($c.avant) | $(if ($c.apres) { $c.apres } else { '(pas de décision : erreur ?)' }) |") }
    [void]$sb.AppendLine("`nUn changement voulu (meilleur chemin) s'accepte avec : ``amelioration\rejeu-nuit.ps1 -Accepter <n°,n°>``. Une régression se corrige à la cause, avec un test.")
} else { [void]$sb.AppendLine("Aucune régression de l'aiguillage.") }
$md = Join-Path $rapports "rejeu-nuit-$jour.md"; $js = Join-Path $rapports "rejeu-nuit-$jour.json"
[IO.File]::WriteAllText($md, $sb.ToString(), $utf8); [IO.File]::WriteAllText($js, (ConvertTo-Json @($resultats) -Depth 4), $utf8)
Write-Output "REJEU : $($resultats.Count) demandes, $($changes.Count) décision(s) changée(s) ; rapport : $md"
