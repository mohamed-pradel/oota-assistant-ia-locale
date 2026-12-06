# Journal des échecs de Goose
# Analyse les sessions Goose nouvelles ou modifiées, repère les échecs et écrit un rapport.
# Usage : journal-echecs.ps1            (seulement les nouvelles sessions)
#         journal-echecs.ps1 -Tout      (ré-analyse toutes les sessions)
#         journal-echecs.ps1 -Ouvrir    (ouvre le rapport à la fin)
param([switch]$Tout, [switch]$Ouvrir)
. "$PSScriptRoot\commun.ps1"

$donnees = Join-Path $PSScriptRoot 'donnees'
$dirConv = Join-Path $donnees 'conversations'
New-Item -ItemType Directory -Force $dirConv, (Join-Path $PSScriptRoot 'rapports') | Out-Null
$etatF = Join-Path $donnees 'journal-etat.json'
$etat = @{}
if ((Test-Path $etatF) -and -not $Tout) {
    (Get-Content $etatF -Raw -Encoding UTF8 | ConvertFrom-Json).psobject.Properties | ForEach-Object { $etat[$_.Name] = $_.Value }
}

# 1. Sessions à analyser (on ignore celles du banc d'essai)
$aFaire = @(Get-GooseSessions | Where-Object { $_.session_type -eq 'user' -and $_.name -notmatch '^banc_' -and $etat[$_.id] -ne $_.updated_at })
Write-Host "Sessions à analyser : $($aFaire.Count)" -ForegroundColor Cyan

foreach ($s in $aFaire) {
    $lu = Read-GooseSession $s.id
    if (-not $lu) { continue }
    $demandes = Get-Demandes $lu
    # Une fiche par session (réécrite si la session a changé) : sert aussi de jeu de données pour un futur entraînement
    $fiche = [pscustomobject]@{
        session  = $s.id
        nom      = $s.name
        date     = $s.created_at
        modele   = $s.model_config.model_name
        demandes = @($demandes | ForEach-Object { [pscustomobject]@{ demande = $_.demande; outils = @($_.outils); reponse = $_.reponse; incidents = @($_.incidents) } })
    }
    [IO.File]::WriteAllText((Join-Path $dirConv "$($s.id).json"), ($fiche | ConvertTo-Json -Depth 8), $Utf8SansBom)
    $etat[$s.id] = $s.updated_at
    Write-Host "  $($s.id) : $($demandes.Count) demande(s)"
}
[IO.File]::WriteAllText($etatF, ($etat | ConvertTo-Json), $Utf8SansBom)

# 2. Rapport sur les 7 derniers jours (toutes les fiches de session)
$limite = (Get-Date).ToUniversalTime().AddDays(-7)
$toutes = @(Get-ChildItem $dirConv -Filter *.json | ForEach-Object { [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json })
$recentes = @($toutes | Where-Object { [datetime]$_.date -ge $limite })
$lignes = New-Object System.Collections.ArrayList
$nbDem = 0; $nbOk = 0
foreach ($f in $recentes) {
    foreach ($d in $f.demandes) {
        $nbDem++
        if (@($d.incidents).Count -eq 0) { $nbOk++ }
        foreach ($i in $d.incidents) { [void]$lignes.Add([pscustomobject]@{ type = $i.type; detail = $i.detail; demande = (Couper $d.demande 120); session = $f.session; modele = $f.modele }) }
    }
}
# Réponses directes et recherches Internet d'oOTA (sans Goose), notées par assistant.ps1
$fOota = Join-Path (Split-Path $PSScriptRoot) 'donnees\oota-reponses.jsonl'   # journal écrit par oOTA en marche (racine, depuis le 05/12)
if (Test-Path $fOota) {
    foreach ($l in [IO.File]::ReadAllLines($fOota, [Text.Encoding]::UTF8)) {
        if (-not $l.Trim()) { continue }
        try { $o = $l | ConvertFrom-Json } catch { continue }
        if ([datetime]$o.date -lt $limite) { continue }
        # réponses du banc d'essai (assistant.ps1 -Simuler) : ce ne sont pas de vraies demandes (11/11/2026, nuit)
        # 27/11/2026 : les fenêtres d'essai (champ essai) ne sont pas non plus des demandes de l'utilisateur
        if ($o.banc -or $o.essai -or "$($o.reponse)" -like '(simulation)*') { continue }
        $nbDem++
        $inc = @()
        # signaux notés par oOTA lui-même (juge, relais, tests du code) : ils n'étaient pas comptés comme incidents
        if ($o.type -eq 'juge-refus') { $inc += 'réponse refusée par le juge (modèle au-dessus appelé)' }
        if ($o.type -eq 'juge-verif') { $inc += 'fait douteux vérifié sur Internet' }
        if ($o.type -eq 'expert-code-test-rate') { $inc += "code de l'expert raté au test" }
        if ($o.reponse -match $RegexRefus) { $inc += 'refus / « je ne peux pas »' }
        if ($o.reponse -match $RegexIdentite) { $inc += 'mauvaise identité' }
        if (Test-PasFrancais $o.reponse) { $inc += 'réponse pas en français' }
        if ($o.type -eq 'recent' -and $o.reponse -match "(?i)ne (suffisent|permettent) pas|pas trouvé d'information|aucune information") { $inc += 'recherche Internet sans résultat utile' }
        if (-not $inc.Count) { $nbOk++ }
        foreach ($i in $inc) { [void]$lignes.Add([pscustomobject]@{ type = $i; detail = (Couper $o.reponse); demande = (Couper $o.demande 120); session = "oOTA $($o.date.Substring(0,10))"; modele = "oOTA ($($o.type))" }) }
    }
}

$taux = 0; if ($nbDem) { $taux = [math]::Round(100 * $nbOk / $nbDem) }

$md = New-Object System.Text.StringBuilder
$date = Get-Date -Format 'yyyy-MM-dd'
[void]$md.AppendLine("# Journal des échecs de Goose — $(Get-Date -Format 'dd/MM/yyyy HH:mm')")
[void]$md.AppendLine("")
[void]$md.AppendLine("Période : 7 derniers jours · sessions : $($recentes.Count) · demandes : $nbDem · **demandes sans incident : $nbOk ($taux %)**")
[void]$md.AppendLine("")
[void]$md.AppendLine("## Incidents par type")
[void]$md.AppendLine("| Type | Nombre |`n|---|---|")
$lignes | Group-Object type | Sort-Object Count -Descending | ForEach-Object { [void]$md.AppendLine("| $($_.Name) | $($_.Count) |") }
if ($lignes.Count -eq 0) { [void]$md.AppendLine("| aucun | 0 |") }

# Pistes automatiques
[void]$md.AppendLine("`n## Pistes d'amélioration")
$fiches = @(Get-ChildItem "$env:USERPROFILE\.agents\skills" -Directory -ErrorAction SilentlyContinue | ForEach-Object Name)
$pistes = 0
$lignes | Where-Object type -eq 'outil inexistant' | Group-Object detail | ForEach-Object {
    $pistes++
    if ($fiches -contains $_.Name) { [void]$md.AppendLine("- Le modèle a appelé la fiche « $($_.Name) » comme un outil ($($_.Count) fois) : préciser dans .goosehints qu'une fiche se lit avec Get-Content.") }
    else { [void]$md.AppendLine("- Outil inventé « $($_.Name) » ($($_.Count) fois) : créer cet outil ou une fiche qui explique quoi faire à la place.") }
}
$n = @($lignes | Where-Object type -eq "erreur d'outil").Count
if ($n) { $pistes++; [void]$md.AppendLine("- $n commande(s) en erreur : voir le détail, puis ajouter la bonne commande dans une fiche.") }
$n = @($lignes | Where-Object type -like 'refus*').Count
if ($n) { $pistes++; [void]$md.AppendLine("- $n refus « je ne peux pas » : vérifier s'il manquait un outil ou une consigne.") }
$n = @($lignes | Where-Object type -eq 'utilisateur mécontent').Count
if ($n) { $pistes++; [void]$md.AppendLine("- $n fois l'utilisateur a corrigé Goose : ce sont les cas les plus utiles à transformer en fiche.") }
if (-not $pistes) { [void]$md.AppendLine("- Rien à signaler.") }

[void]$md.AppendLine("`n## Détail des incidents")
foreach ($l in ($lignes | Sort-Object session -Descending | Select-Object -First 60)) {
    [void]$md.AppendLine("- **$($l.type)** · session $($l.session) ($($l.modele))`n  - Demande : $($l.demande)`n  - Détail : $($l.detail)")
}
[void]$md.AppendLine("`n---`nPour corriger : demande à Claude « fais la revue du journal Goose ».")

$rapport = Join-Path $PSScriptRoot "rapports\journal-$date.md"
[IO.File]::WriteAllText($rapport, $md.ToString(), $Utf8SansBom)

# Historique (une ligne par jour) pour suivre la progression
$hist = Join-Path $PSScriptRoot 'rapports\historique-journal.csv'
$anciennes = @(); if (Test-Path $hist) { $anciennes = @(Import-Csv $hist -Delimiter ';' -Encoding UTF8 | Where-Object date -ne $date) }
@($anciennes) + [pscustomobject]@{ date = $date; sessions = $recentes.Count; demandes = $nbDem; sans_incident = $nbOk; taux = $taux; incidents = $lignes.Count } |
    Export-Csv $hist -Delimiter ';' -NoTypeInformation -Encoding UTF8

Write-Host "Rapport : $rapport" -ForegroundColor Green
Write-Host "Demandes sans incident (7 jours) : $nbOk / $nbDem ($taux %)" -ForegroundColor Green
if ($Ouvrir) { Start-Process notepad.exe $rapport }
