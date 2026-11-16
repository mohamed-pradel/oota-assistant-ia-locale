# Banc des SUITES de tâche (nuit du 15 au 16/11/2026) : la conversation « installe oOTA-v2 » rejouée phrase par phrase.
# Chaque cas part d'une conversation préparée (une tâche en cours, la dernière réponse d'oOTA) et vérifie seulement le TRI
# (assistant.ps1 -Test : rien n'est lancé). Les phrases sont celles de l'utilisateur, avec leurs fautes.
# Usage : banc-suites.ps1
$ici = $PSScriptRoot
$assistant = Join-Path (Split-Path $ici) 'assistant.ps1'
$env:OOTA_SANS_TABLEAU = '1'
$fichier = Join-Path $env:TEMP 'oota_banc_suites.json'
$env:OOTA_CONVERSATION = $fichier

$tache = [ordered]@{ objectif = "tu peux débuter le téléchargement et l'installation du projet oota-v2 qui se trouve sur un de mes projets github"
                     fiche = 'installer-un-projet'; debut = (Get-Date).AddMinutes(-40).ToString('o'); maj = (Get-Date).AddMinutes(-2).ToString('o')
                     feuVert = $true; derniere = "MariaDB est installé. Je continue en installant les certificats ?"; dossier = 'C:\Users\<utilisateur>\Projets\oOTA-v2'
                     etapes = 4; fini = $false; indexHisto = 0 }
$histoTache = @(
    @{ role = 'user'; content = "tu peut tebuter le telechargment et l'instalation du projet oota-v2 qui ce trouve sur un de mes projet github" },
    @{ role = 'assistant'; content = "Mon capitaine, MariaDB est installé, mais la base ne répond pas encore. Je continue en installant les certificats ?"; source = 'pc' }
)
$histoErreur = $histoTache + @(@{ role = 'assistant'; content = "(Erreur technique : ta demande « ok continu ton travaille » n'a pas abouti : Impossible de se connecter au serveur distant)" })
$histoAutre = @(
    @{ role = 'user'; content = 'Quelle est la capitale du Canada ?' },
    @{ role = 'assistant'; content = "Mon capitaine, c'est Ottawa." }
)

# attendu : 'suite' (suite de la tâche), 'etat' (état réel puis suite), ou une expression sur la ligne « → … »
$cas = @(
    @{ q = 'ok go'; histo = $histoTache; attendu = 'suite' },
    @{ q = 'oui fai ça'; histo = $histoTache; attendu = 'suite'; note = 'point 30 : réécrit en « lance la vérification avec winget »' },
    @{ q = 'ok fait ça'; histo = $histoTache; attendu = 'suite' },
    @{ q = 'ok fait comme ça'; histo = $histoTache; attendu = 'suite' },
    @{ q = 'Vasy, as-tu le feu vert pour tout ?'; histo = $histoTache; attendu = 'suite'; note = 'point 22' },
    @{ q = 'oui fait ce que tu a a faire pour lancer projet, tu a mon feu vert'; histo = $histoTache; attendu = 'suite' },
    @{ q = 'ok continu ton travaille'; histo = $histoTache; attendu = 'suite' },
    @{ q = "ok, juste une qestion tu est bien entrian de faire l'instalation du projet oota-v2 ?"; histo = $histoTache; attendu = 'etat'; note = 'point 23 : « oui, je suis en train » (faux)' },
    @{ q = 'alore ça a donner quoi ?'; histo = $histoTache; attendu = 'etat'; note = 'point 26 : fiche tableau de bord' },
    @{ q = 'ressaye faut trouver une solution'; histo = $histoErreur; attendu = 'suite' },
    @{ q = 'retest'; histo = $histoErreur; attendu = 'suite'; note = 'point 39 : « je n''ai pas compris retest »' },
    @{ q = "continue l'instlation du projet oota-v2"; histo = $histoErreur; attendu = 'suite'; note = 'point 40 : « je n''ai pas accès aux outils »' },
    @{ q = "Qu'est-ce qui te bloque dans le projet oota-v2 ?"; histo = $histoErreur; attendu = 'etat'; note = 'point 40' },
    @{ q = 'comment je peut te debloquer'; histo = $histoErreur; attendu = 'etat'; note = 'point 40' },
    # ce qui ne doit PAS être pris pour une suite
    @{ q = 'Quelle est la capitale du Canada ?'; histo = $histoTache; attendu = '^(?!.*Suite)(?!.*État).*Réponse directe'; note = 'nouvelle question pendant une tâche' },
    @{ q = 'ok'; histo = $histoAutre; sansTache = $true; attendu = '^(?!.*Suite de la tâche)'; note = 'sans tâche en cours' },
    @{ q = 'ok'; histo = ($histoTache + @(@{ role = 'user'; content = 'tu me donnes une idée de dessert ?' }, @{ role = 'assistant'; content = "Mon capitaine, une tarte aux pommes ! Tu veux la recette ?" })); attendu = '^(?!.*Suite de la tâche)'; note = 'un « ok » à une autre question ne relance pas la tâche' },
    @{ q = "tu peut tebuter le telechargment et l'instalation du projet oota-v2 qui ce trouve sur un de mes projet github"; histo = @(); sansTache = $true; attendu = 'installer-un-projet'; note = 'point 24 : partait dans github-mes-depots' },
    @{ q = "continue l'instlation du projet oota-v2"; histo = @(); sansTache = $true; attendu = '^(?!.*Réponse directe)'; note = 'point 40 sans tâche : « oota-v2 » pris pour oOTA elle-même' }
)

$ok = 0
foreach ($c in $cas) {
    $o = [ordered]@{ date = (Get-Date).ToString('o'); sessionGoose = ''; gooseDemarre = $false; interrompue = $null; erreur = $null
                     tache = $(if ($c.sansTache) { $null } else { $tache }); messages = @($c.histo) }
    [IO.File]::WriteAllText($fichier, ($o | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $true))
    $sortie = (& powershell -NoProfile -ExecutionPolicy Bypass -File $assistant -Test -Question $c.q 2>&1 | Out-String)
    $ligne = (($sortie -split "`r?`n") | Where-Object { $_ -match '^\s*→' } | Select-Object -First 1)
    $ligne = if ($ligne) { $ligne.Trim() } else { '(aucun tri affiché)' }
    $re = switch ($c.attendu) { 'suite' { 'Suite de la tâche' } 'etat' { 'État réel de la tâche' } default { $c.attendu } }
    $reussi = $ligne -match $re
    if ($reussi) { $ok++ }
    Write-Host ("[{0}] {1,-60} {2}" -f $(if ($reussi) { 'OK  ' } else { 'RATÉ' }), ($c.q.Substring(0, [math]::Min(60, $c.q.Length))), $ligne.Substring(0, [math]::Min(110, $ligne.Length))) -ForegroundColor $(if ($reussi) { 'Green' } else { 'Red' })
}
Remove-Item $fichier -ErrorAction SilentlyContinue
Write-Host "`nSuites de tâche : $ok/$($cas.Count)" -ForegroundColor Cyan
