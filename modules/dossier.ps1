# Module « dossier de demande » d'oOTA (refonte de l'aiguillage, étapes A et B, 28/11/2026).
# Chargé par assistant.ps1 et par outils\qui-a-repondu.ps1 : les deux lisent « qui a fait quoi » de la même façon, dans le
# dossier écrit par le code (parcours.jsonl), jamais deviné par une IA (Goose avait inventé le modèle qui avait répondu).
# Les fonctions de lecture (Resume-Qui, Detail-Qui, Lire-Derniers-Dossiers…) n'ont pas d'effet de bord : elles prennent un dossier
# (en mémoire ou relu du JSON) et rendent du texte. Plus bas (étape I) : la tenue du dossier pendant une demande (Debut-Parcours,
# Etape-Parcours, Fin-Parcours), qui n'est appelée que par assistant.ps1.

# « qwen3:8b » -> « 8B », « qwen3.5:4b-32k » -> « 4B », « gemma4:e4b » -> « gemma4 » : le nom que l'utilisateur reconnaît
function Nom-Court-Modele([string]$m) {
    if (-not $m) { return '' }
    $m = $m -replace '^goose:', ''
    if ($m -match '^qwen[\d.]*[:-](\d+(?:\.\d+)?)b\b') { return "$($Matches[1])B" }   # aussi le 4B passé par Heretic (qwen3.5-4b-libre-32k)
    return ($m -split ':')[0]
}
function Champ($o, [string]$nom) {
    if ($null -eq $o) { return $null }
    if ($o -is [System.Collections.IDictionary]) { return $o[$nom] }
    $p = $o.PSObject.Properties[$nom]; if ($p) { $p.Value } else { $null }
}
# Le « qui » d'une étape : celui noté par le code, ou (vieux parcours d'avant la refonte) déduit de son type
function Qui-Etape($e) {
    $q = [string](Champ $e 'qui'); if ($q) { return $q }
    $mod = [string](Champ $e 'modele')
    switch ([string](Champ $e 'quoi')) {
        'outil'   { "outil $(Champ $e 'nom')" }
        'goose'   { "Goose ($mod)" }
        'juge'    { if (Champ $e 'sans_ia') { 'code' } else { "juge ($mod)" } }
        'relance' { 'surveillant' }
        default   { if ($mod) { "$(Champ $e 'quoi') ($mod)" } else { "$(Champ $e 'quoi') (code)" } }
    }
}
# Une ligne courte sous chaque réponse : qui a fait le travail, et qui l'a vérifié.
# Ex. « outil rappels · vérifié par le code · 3 s » ; « Goose 8B, 12 commandes · vérifié par le juge (8B) · 1 relance · 95 s »
function Resume-Qui($d) {
    if (-not $d) { return '' }
    $et = @(Champ $d 'etapes' | Where-Object { $_ })
    if (-not $et.Count) { return '' }
    $goose = @($et | Where-Object { (Champ $_ 'quoi') -eq 'goose' })
    $outils = @($et | Where-Object { (Champ $_ 'quoi') -eq 'outil' })
    $juges = @($et | Where-Object { (Champ $_ 'quoi') -eq 'juge' })
    $nbRelances = @($et | Where-Object { (Champ $_ 'quoi') -eq 'relance' }).Count
    $rep = @($et | Where-Object { (Champ $_ 'quoi') -eq 'reponse' }) | Select-Object -Last 1
    if (-not $goose.Count -and -not $outils.Count -and -not $rep) { return '' }   # rien n'a été répondu (tri seul, mode -Test)
    $parts = @()
    if ($goose.Count) {
        $mods = @($goose | ForEach-Object { Nom-Court-Modele ([string](Champ $_ 'modele')) } | Where-Object { $_ } | Select-Object -Unique)
        $nc = 0; foreach ($g in $goose) { $nc += @(Champ $g 'commandes' | Where-Object { $_ }).Count }
        $t = 'Goose' + $(if ($mods.Count) { ' ' + ($mods -join ' puis ') } else { '' }) + ", $nc commande$(if ($nc -gt 1) { 's' })"
        if ($goose.Count -gt 1) { $t += " en $($goose.Count) sessions" }
        $parts += $t
    } elseif ($outils.Count) {
        $noms = @($outils | ForEach-Object { [string](Champ $_ 'nom') } | Select-Object -Unique)
        $t = 'outil ' + ($noms -join ' + ')
        if (-not (Champ ($outils[$outils.Count - 1]) 'ok')) { $t += ' (en échec)' }
        $parts += $t
    } elseif ($rep -and (Champ $rep 'modele')) {
        $parts += "réponse de $(Nom-Court-Modele ([string](Champ $rep 'modele')))"
    } else { $parts += 'réponse du code, sans IA' }
    if ($juges.Count) {
        $j = $juges[$juges.Count - 1]
        $parts += if (Champ $j 'sans_ia') { if (Champ $j 'ok') { 'vérifié par le code' } else { 'refusé par le code' } }
                  elseif (Champ $j 'ok') { "vérifié par le juge$(if (Champ $j 'modele') { " ($(Nom-Court-Modele ([string](Champ $j 'modele'))))" })" }
                  else { 'refusé par le juge' }
    } elseif (@($outils | Where-Object { "$(Champ $_ 'sortie')$(Champ $_ 'sortie_courte')" -match '(?i)\bv[ée]rifi[ée]' -and (Champ $_ 'ok') }).Count) { $parts += "vérifié par l'outil" }   # l'outil contrôle lui-même son résultat (« Volume : 81 % -> 45 % (vérifié) »)
    elseif ($goose.Count -or $outils.Count) { $parts += 'non vérifié' }
    if ($nbRelances) { $parts += "$nbRelances relance$(if ($nbRelances -gt 1) { 's' })" }
    $refusLibre = @($et | Where-Object { (Champ $_ 'quoi') -eq 'refus-libre' }) | Select-Object -Last 1   # 28/11 : un modèle de base a refusé, le modèle libre a répondu
    if ($refusLibre) { $parts += "après un refus de $(Nom-Court-Modele (([string](Champ $refusLibre 'raison')) -replace ' a refusé.*$', ''))" }
    $duree = Champ $d 'duree_s'
    if ($null -eq $duree) { $duree = Champ ($et[$et.Count - 1]) 's' }
    if ($null -ne $duree) { $parts += "$([int][math]::Round([double]$duree)) s" }
    $parts -join ' · '
}
# Le détail, étape par étape, pour l'outil qui_a_repondu (« qui a répondu ? », « c'est Goose qui l'a fait ? »)
function Detail-Qui($d) {
    if (-not $d) { return '' }
    $num = Champ $d 'numero'
    $tete = "Demande$(if ($num) { " n°$num" }) « $(([string](Champ $d 'demande')) -replace '\s+', ' ') »"
    $cat = [string](Champ $d 'categorie'); if ($cat) { $tete += " (catégorie : $cat)" }
    $l = @("$tete :")
    foreach ($e in @(Champ $d 'etapes' | Where-Object { $_ })) {
        $quoi = [string](Champ $e 'quoi')
        $v = [string](Champ $e 'verdict')
        $s = [string](Champ $e 'sortie_courte'); if (-not $s) { $s = [string](Champ $e 'raison') }
        $s = ($s -replace '\s+', ' '); if ($s.Length -gt 90) { $s = $s.Substring(0, 90) + '…' }
        $ligne = "- $quoi : $(Qui-Etape $e)"
        if ($v) { $ligne += " — $v" }
        if ($s -and $quoi -ne 'reponse') { $ligne += " ($s)" }
        $l += $ligne
    }
    $r = Resume-Qui $d; if ($r) { $l += "En bref : $r." }
    $l -join "`n"
}
# Les derniers dossiers écrits (vraies demandes seulement : pas les bancs ni les tests)
function Lire-Derniers-Dossiers([string]$fichier, [int]$combien = 1) {
    if (-not $fichier -or -not (Test-Path -LiteralPath $fichier)) { return @() }
    $l = @(Get-Content -LiteralPath $fichier -Encoding UTF8 -Tail 60 | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} } | Where-Object { $_ -and -not $_.banc })
    @($l | Select-Object -Last $combien)
}
# --- Dossier de demande (refonte de l'aiguillage, étape A, 28/11/2026) ---------------------------------------------------
# Un seul objet par demande : numéro, demande, catégorie, et la liste des étapes où chaque étape dit QUI a travaillé (outil,
# code, Goose, juge, aiguillage, avec le modèle), ce qu'il a reçu (entrée), ce qu'il a rendu (sortie), sa durée et son verdict.
# parcours.jsonl est écrit à partir de lui ; « qui a fait quoi » (étape B) et le budget (étape C) le liront, au lieu de deviner.
$script:numeroDemande = 0
$script:dossiersRecents = New-Object System.Collections.ArrayList   # les derniers dossiers finis de cette fenêtre (20 au plus)
function Completer-Etape($e, $precedente) {
    $quoi = [string]$e.quoi; $mod = [string]$e.modele
    $avec = { param($qui) if ($mod) { "$qui ($mod)" } else { $qui } }
    switch ($quoi) {
        'decision' { $qui = if ($mod) { "aiguillage ($mod)" } else { 'aiguillage (code)' }; $entree = $e.demande_comprise; $sortie = (@($e.type, $e.outil, $e.fiche) | Where-Object { $_ }) -join ' / '; $verdict = [string]$e.force }
        'outil'    { $qui = "outil $($e.nom)"; $entree = $e.args; $sortie = $e.sortie; $verdict = if ($e.ok) { 'réussi' } else { 'raté' } }
        'juge'     { $qui = if ($e.sans_ia) { 'code' } else { & $avec 'juge' }; $entree = $e.sur; $sortie = $e.raison; $verdict = if ($e.ok) { 'accepté' } else { 'refusé' } }
        'goose'    { $qui = & $avec 'Goose'; $entree = $e.fiche; $sortie = $e.finale; $verdict = "$(@($e.commandes).Count) commande(s)" }
        'relance'  { $qui = 'surveillant'; $entree = ''; $sortie = $e.raison; $verdict = 'relance' }
        'reponse'  { $qui = if ($mod) { "IA ($mod)" } else { 'code' }; $entree = $e.type; $sortie = $e.texte; $verdict = '' }
        default    { $qui = if ($mod) { $mod } else { 'code' }; $entree = ''; $sortie = ''; $verdict = '' }
    }
    if (-not $e.Contains('qui')) { $e.qui = $qui }
    $e.entree = Couper ([string]$entree) 200; $e.sortie_courte = Couper ([string]$sortie) 200
    if (-not $e.Contains('verdict')) { $e.verdict = $verdict }
    if (-not $e.Contains('duree_s')) { $e.duree_s = if ($precedente) { [math]::Round([double]$e.s - [double]$precedente.s, 1) } else { [double]$e.s } }
    $e
}
function Dossier-Courant { $script:parcours }
function Dernier-Dossier { if ($script:dossiersRecents.Count) { $script:dossiersRecents[$script:dossiersRecents.Count - 1] } }
function Debut-Parcours([string]$q) {
    $script:numeroDemande++
    $script:parcours = [ordered]@{ numero = $script:numeroDemande; id = (Get-Date).ToString('yyyyMMdd-HHmmss') + "-$($script:numeroDemande)"; date = (Get-Date).ToString('s'); demande = $q; categorie = ''
                                   budget = (Nouveau-Budget); goose_sessions = 0; goose_commandes = 0
                                   etapes = (New-Object System.Collections.ArrayList); reponses = (New-Object System.Collections.ArrayList) }
    $script:chronoParcours = [Diagnostics.Stopwatch]::StartNew()
    $script:actionsDemande = @{}   # étape D : chaque commande de Goose (avec son résultat) et combien de fois elle a tourné dans la demande
    $script:modelesEtape = New-Object System.Collections.ArrayList; $script:modelesParcours = New-Object System.Collections.ArrayList
}
function Etape-Parcours([string]$quoi, $details) {
    if (-not $script:parcours) { return }
    $e = [ordered]@{ s = [math]::Round($script:chronoParcours.Elapsed.TotalSeconds, 1); quoi = $quoi }
    if ($details) { foreach ($k in $details.Keys) { $e[$k] = $details[$k] } }
    # idée n°68 : modèles appelés pour arriver à cette étape ; « modele » = le dernier (celui qui a écrit la réponse, jugé, relancé)
    if ($script:modelesEtape -and $script:modelesEtape.Count) {
        $e.appels = @($script:modelesEtape)
        if (-not $e.Contains('modele')) { $e.modele = $script:modelesEtape[$script:modelesEtape.Count - 1].modele }
        foreach ($a in $script:modelesEtape) { [void]$script:modelesParcours.Add($a) }
        $script:modelesEtape.Clear()
    }
    # 09/12 : le dernier modèle qui a répondu (« passe au-dessus » monte à partir de LUI, et dit quand il n'y a plus de dessus)
    if ($quoi -eq 'reponse' -and $e.Contains('modele') -and $e.modele) { $script:dernierModele = [string]$e.modele }
    $prec =if ($script:parcours.etapes.Count) { $script:parcours.etapes[$script:parcours.etapes.Count - 1] } else { $null }
    $e = Completer-Etape $e $prec
    if ($quoi -eq 'decision' -and -not $script:parcours.categorie) { $script:parcours.categorie = [string]$e.type }
    [void]$script:parcours.etapes.Add($e)
}
function Fin-Parcours {
    if (-not $script:parcours) { return }
    $p = $script:parcours; $script:parcours = $null; $script:actionsDemande = $null
    try {
        $p.duree_s = [math]::Round($script:chronoParcours.Elapsed.TotalSeconds, 1)
        if ($Simuler -or $Test) { $p.banc = $true }
        if ($env:OOTA_ESSAI) { $p.essai = $true }   # 02/12 : fenêtre d'essai de Claude : gardée pour l'analyse, mais ce ne sont pas les habitudes de l'utilisateur
        # résumé lisible : le chemin pris, et si quelque chose a raté en route (outil en échec, juge qui refuse, relance)
        $p.chemin = (@($p.etapes | ForEach-Object { $_.quoi }) | Select-Object -Unique) -join ' > '
        $p.incidents = @($p.etapes | Where-Object { ($_.quoi -eq 'outil' -and -not $_.ok) -or ($_.quoi -eq 'juge' -and -not $_.ok) -or $_.quoi -eq 'relance' }).Count
        # idée n°68 : tous les modèles de la demande (appels après la dernière étape compris), et celui de la réponse finale
        if ($script:modelesEtape) { foreach ($a in $script:modelesEtape) { [void]$script:modelesParcours.Add($a) }; $script:modelesEtape.Clear() }
        if ($script:modelesParcours -and $script:modelesParcours.Count) {
            $p.modeles = @($script:modelesParcours | ForEach-Object { $_.modele } | Select-Object -Unique)
            $somme = 0.0; foreach ($a in $script:modelesParcours) { $somme += [double]$a.s }; $p.secondes_ia = [math]::Round($somme, 1)
        }
        $rep = @($p.etapes | Where-Object { $_.quoi -eq 'reponse' -and $_.modele } | Select-Object -Last 1)
        $goo = @($p.etapes | Where-Object { $_.quoi -eq 'goose' -and $_.modele } | Select-Object -Last 1)
        if ($rep.Count) { $p.modele_reponse = $rep[0].modele } elseif ($goo.Count) { $p.modele_reponse = "goose:$($goo[0].modele)" }
        # étape A : le dossier fini reste en mémoire (les 20 derniers) pour « qui a fait quoi », relu par le code
        [void]$script:dossiersRecents.Add($p); while ($script:dossiersRecents.Count -gt 20) { $script:dossiersRecents.RemoveAt(0) }
        $ligne = [pscustomobject]$p | ConvertTo-Json -Compress -Depth 6
        [IO.File]::AppendAllText($fichierParcours, $ligne + "`n", (New-Object Text.UTF8Encoding($false)))
        if (Get-Command Ajouter-Memoire-Parcours -ErrorAction SilentlyContinue) { Ajouter-Memoire-Parcours $ligne }   # habitudes : mémoire tenue à jour sans relire le fichier
    } catch {}
}
