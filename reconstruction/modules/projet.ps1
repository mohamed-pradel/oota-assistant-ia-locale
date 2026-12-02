# Module « mode projet » d'oOTA (refonte de l'aiguillage, étape G, 28/11/2026). Chargé par assistant.ps1.
# Pourquoi : un travail long (installer un dépôt, monter un projet) partait dans UNE session de Goose qui devait tout faire seule ;
# elle se perdait, annonçait « c'est prêt » sans preuve, et les relances recommençaient tout (demandes de 30 à 43 min, mesurées du
# 23 au 27/11). En mode projet :
#   1) le 14B (ou le 8B s'il manque) écrit un plan court où CHAQUE étape dit la preuve attendue (un fichier qui doit exister, une
#      page qui doit répondre, un texte qui doit apparaître dans ce que les commandes affichent) ;
#   2) Goose fait UNE étape à la fois, avec ce qui est déjà fait et vérifié ;
#   3) le code vérifie la preuve (Verifier-Preuve) : pas d'étape suivante sans preuve ; une étape ratée est refaite une fois, puis
#      oOTA s'arrête et le dit ;
#   4) l'utilisateur voit l'avancement (« Étape 2/5 vérifiée par le code : … »), et « où en es-tu ? » / « continue » reprennent le plan.

# « $env:USERPROFILE\Desktop\x », « %USERPROFILE%\x », « ~\x » -> chemin réel
function Developper-Chemin([string]$c) {
    if (-not $c) { return '' }
    $c = $c.Trim().Trim('"', "'")
    $c = [regex]::Replace($c, '(?i)\$env:(\w+)', { param($m) [Environment]::GetEnvironmentVariable($m.Groups[1].Value) })
    $c = [Environment]::ExpandEnvironmentVariables($c)
    if ($c -match '^~[\\/]') { $c = Join-Path $env:USERPROFILE $c.Substring(2) }
    $c
}
# La preuve d'une étape, vérifiée par le code (jamais par une IA). $actions = les commandes de l'étape (« outil|commande|sortie »).
function Verifier-Preuve($e, $actions) {
    $ok = { param($d) [pscustomobject]@{ ok = $true; detail = $d } }; $ko = { param($d) [pscustomobject]@{ ok = $false; detail = $d } }
    $type = ([string]$e.preuve_type).Trim().ToLower(); $cible = Developper-Chemin ([string]$e.preuve_cible); $attendu = ([string]$e.preuve_attendue).Trim()
    $utiles = @(@($actions) | Where-Object { $_ -and ([string]$_ -split '\|', 2)[0] -notmatch 'load_skill|todo' })
    switch ($type) {
        'fichier' {
            if (-not $cible) { return (& $ko "le plan ne dit pas quel fichier vérifier") }
            if (Test-Path -LiteralPath $cible) { return (& $ok "« $cible » existe") }
            return (& $ko "« $cible » n'existe pas")
        }
        'page' {
            if ($cible -notmatch '^https?://') { return (& $ko "« $cible » n'est pas une adresse de page") }
            try { $r = Invoke-WebRequest -Uri $cible -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop; return (& $ok "la page $cible répond ($([int]$r.StatusCode))") }
            catch { $code = try { [int]$_.Exception.Response.StatusCode } catch { 0 }; return (& $ko "la page $cible ne répond pas$(if ($code) { " (erreur $code)" } else { " ($(([string]$_.Exception.Message -split "`n")[0]))" })") }
        }
        'sortie' {
            if (-not $attendu) { return (& $ko "le plan ne dit pas quel texte attendre") }
            $sorties = ($utiles | ForEach-Object { $p = ([string]$_) -split '\|', 3; if ($p.Count -ge 3) { $p[2] } }) -join "`n"
            if ($sorties -match "(?i)$([regex]::Escape($attendu))") { return (& $ok "« $attendu » apparaît dans ce que les commandes ont affiché") }
            return (& $ko "« $attendu » n'apparaît dans aucune sortie des commandes de l'étape")
        }
        default {
            if ($utiles.Count) { return (& $ok "étape de repérage : $($utiles.Count) commande(s) lancée(s)") }
            return (& $ko "aucune commande lancée pendant l'étape")
        }
    }
}
function Budget-Projet([int]$n) {
    $lire = { param($v, $defaut) $x = 0; if ([int]::TryParse([string]$v, [ref]$x) -and $x -gt 0) { $x } else { $defaut } }
    [ordered]@{ temps_s = (& $lire $env:OOTA_BUDGET_PROJET_S 2400); sessions = 2 * $n + 1; commandes = 40 * $n }
}
# Le plan : 2 à 6 étapes, chacune avec sa preuve. $null si le modèle n'a pas pu (oOTA travaille alors comme avant).
# Plan fiabilité, étape 5 (28/11/2026, soir) : hors des tâches fiables (TACHES_FIABLES.md), une demande trop grosse pour un petit
# modèle sur ce PC (un jeu complet du commerce, un logiciel entier…) partait quand même en exécution et tournait jusqu'au budget.
# Le chef qui écrit le plan dit aussi, dans le MÊME appel, si c'est faisable ; sinon oOTA le dit franchement et propose une première
# version plus petite ($script:projetTropGros), sans lancer Goose. En cas de doute, faisable (on préfère essayer et s'arrêter au budget).
$script:projetTropGros = $null
function Plan-Projet([string]$q, [string]$fiche = 'aucune') {
    $script:projetTropGros = $null
    $installes = @(Modeles-Installes)
    $chef = @('qwen3:14b', 'qwen3:8b') | Where-Object { -not $installes.Count -or $_ -in $installes -or "$($_):latest" -in $installes } | Select-Object -First 1
    if (-not $chef) { return $null }
    $texteFiche = ''
    if ($fiche -and $fiche -ne 'aucune') { $f = Join-Path $dossierFiches "$fiche\SKILL.md"; if (Test-Path $f) { $texteFiche = Couper ([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)) 2500 } }
    Write-Host "  (mode projet : $chef écrit le plan, chaque étape avec sa preuve : compter 1 à 2 min)" -ForegroundColor DarkCyan
    $sys = "$(Maintenant) Tu prépares le plan d'un travail long sur un PC Windows 11 (PowerShell 5.1, jamais de commandes Linux). Un petit modèle fera UNE étape à la fois, puis un programme vérifiera la preuve de l'étape avant de passer à la suivante. Écris 2 à 6 étapes, dans l'ordre ; la première regarde ce qui existe déjà (dossiers, versions) au lieu de le deviner. Chaque étape : titre (quelques mots), consigne (ce qu'il faut faire, en 1 à 3 phrases, avec les commandes utiles), et sa preuve, que le programme vérifiera seul :`n- preuve_type = fichier : preuve_cible = le chemin complet d'un fichier ou dossier qui doit exister après l'étape ;`n- preuve_type = page : preuve_cible = l'adresse http qui doit répondre (ex. http://127.0.0.1:8000) ;`n- preuve_type = sortie : preuve_attendue = un texte court qui doit apparaître dans ce que les commandes de l'étape affichent (ex. « Successfully installed », « True », un numéro de version) ;`n- preuve_type = aucune : seulement pour une étape de repérage.`nChemins : Bureau = `$env:USERPROFILE\Desktop, Documents = `$env:USERPROFILE\Documents, projets = `$env:USERPROFILE\Projets. Ne supprime rien et ne désinstalle rien.`nfaisable = false seulement si le travail dépasse nettement ce qu'un petit modèle sur ce PC peut finir en une heure environ, même étape par étape (par exemple un jeu complet comme ceux du commerce, un logiciel entier comme un traitement de texte, des centaines de documents à réécrire un par un) ; en cas de doute, faisable = true. Si faisable = false : raison = pourquoi, en une phrase simple ; version_reduite = une première version plus petite qu'il peut vraiment faire (par exemple « un petit jeu en 2D d'un seul niveau, dans une page web ») ; etapes peut rester vide. Réponds en JSON, en français."
    $u = "Demande de l'utilisateur : $q$(if ($texteFiche) { "`n`nFiche de procédure à suivre :`n$texteFiche" })"
    try {
        $r = Envoyer @{ model = $chef; stream = $false; think = $false; keep_alive = 0; options = @{ num_ctx = 6144; temperature = 0; num_predict = 900 }
            format = [ordered]@{ type = 'object'; required = @('faisable', 'raison', 'version_reduite', 'etapes'); properties = [ordered]@{ faisable = @{ type = 'boolean' }; raison = @{ type = 'string' }; version_reduite = @{ type = 'string' }; etapes = @{ type = 'array'; items = @{ type = 'object'; required = @('titre', 'consigne', 'preuve_type', 'preuve_cible', 'preuve_attendue')
                properties = [ordered]@{ titre = @{ type = 'string' }; consigne = @{ type = 'string' }; preuve_type = @{ type = 'string'; enum = @('fichier', 'page', 'sortie', 'aucune') }; preuve_cible = @{ type = 'string' }; preuve_attendue = @{ type = 'string' } } } } } }
            messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $u }) } 600
        $j = [string]$r.message.content | ConvertFrom-Json
        if ($j.faisable -eq $false -and ([string]$j.raison).Trim()) {
            $script:projetTropGros = [pscustomobject]@{ raison = ([string]$j.raison).Trim(); reduite = ([string]$j.version_reduite).Trim(); chef = $chef }
            return $null
        }
        $etapes = @($j.etapes | Where-Object { "$($_.titre)$($_.consigne)".Trim() } | Select-Object -First 6)
        if ($etapes.Count -lt 2) { return $null }
        $n = 0
        @($etapes | ForEach-Object { $n++; [ordered]@{ n = $n; titre = ([string]$_.titre).Trim(); consigne = ([string]$_.consigne).Trim(); preuve_type = [string]$_.preuve_type; preuve_cible = ([string]$_.preuve_cible).Trim(); preuve_attendue = ([string]$_.preuve_attendue).Trim(); etat = 'à faire'; detail = '' } })
    } catch { Write-Host "  (le plan n'a pas pu être écrit : je travaille sans plan)" -ForegroundColor DarkGray; return $null }
}
function Texte-Preuve($e) {
    switch ([string]$e.preuve_type) { 'fichier' { "le fichier « $($e.preuve_cible) » existe" } 'page' { "la page $($e.preuve_cible) répond" } 'sortie' { "« $($e.preuve_attendue) » apparaît dans ce que tes commandes affichent" } default { 'au moins une commande de repérage lancée' } }
}
# 01/12/2026 (essai en vrai : « continue » après une tâche de Goose -> « Étape /1 : » vide puis « propriété detail introuvable ») :
# en PowerShell 5.1, @($null).Count vaut 1. Une tâche SANS plan passait pour un projet avec une étape à faire. Les étapes du plan
# se lisent ici, une seule fois, sans les éléments vides.
function Etapes-Projet { if (-not $script:tache) { return , @() }; return , @(@($script:tache.plan) | Where-Object { $null -ne $_ -and $_.titre }) }
function Avancement-Projet-Texte {
    $plan = Etapes-Projet; if (-not $plan.Count) { return '' }
    $faites = @($plan | Where-Object { $_.etat -eq 'vérifié' }).Count
    $l = @("Avancement du projet : $faites étape(s) vérifiée(s) sur $($plan.Count).")
    foreach ($e in $plan) { $l += "$(switch ($e.etat) { 'vérifié' { '✓' } 'échec' { '✗' } default { '·' } }) $($e.n). $($e.titre)$(if ($e.detail) { " — $($e.detail)" })" }
    $l -join "`n"
}
# Consigne d'UNE étape : pas « fais tout » (Message-Tache), mais cette étape, sa preuve, et ce qui est déjà vérifié
function Message-Etape-Projet($e, [int]$total, [string]$noteRefaire = '') {
    $t = $script:tache
    $m = "TÂCHE EN COURS (mode projet), demandée par l'utilisateur : $($t.objectif)"   # « TÂCHE EN COURS » : Lancer-Goose n'y ajoute ni fil de conversation ni vieille recette
    if ($t.dossier) { $m += "`nDossier du projet : $($t.dossier). Travaille dans ce dossier (Set-Location dans chaque commande)." }
    $faites = @(@($t.plan) | Where-Object { $_.etat -eq 'vérifié' })
    if ($faites.Count) { $m += "`nÉtapes déjà faites ET vérifiées par oOTA (ne les refais pas) :`n" + (($faites | ForEach-Object { "- $($_.n). $($_.titre) : $($_.detail)" }) -join "`n") }
    if (@($t.faits).Count) { $m += "`nCommandes déjà lancées et leur vrai résultat :`n- " + ((@($t.faits) | Select-Object -Last 8) -join "`n- ") }
    $m += "`n`nÉTAPE $($e.n) SUR $total, à faire maintenant : $($e.titre).`n$($e.consigne)"
    $m += "`nPreuve que oOTA vérifiera elle-même juste après : $(Texte-Preuve $e)."
    if ($noteRefaire) { $m += "`nNote d'oOTA : $noteRefaire" }
    $m += "`nFais seulement cette étape (pas les suivantes : oOTA te les donnera après avoir vérifié celle-ci), sans demander la permission. Termine par un compte rendu court : ce que tu as fait, et le résultat exact des commandes."
    $m
}
# Le même constat sans modèle (29/11/2026, essai en vrai de l'étape 5) : « crée moi un jeu comme GTA 6 avec un monde ouvert » était
# classé « expert code » (pas « projet ») : phi4 a passé 667 s à écrire un petit jeu Pygame présenté comme un « mini GTA ». Les signes
# nets d'un travail démesuré pour un petit modèle (copier un grand jeu ou un grand logiciel, monde ouvert, MMO, système d'exploitation…)
# se repèrent par le code, sur une demande de création, et reçoivent la même réponse franche, avec une version réduite proposée.
$reGrosOuvrage = "(?i)\b(comme|style|genre|fa[cç]on|[àa] la|du niveau d[eu']|aussi (bien|beau) que|clone d[eu'])\s*(un |une |le |la |les |l')?(gta|grand theft auto|minecraft|fortnite|call of duty|cod|zelda|elden ring|skyrim|the witcher|cyberpunk|red dead|fifa|ea fc|league of legends|lol|world of warcraft|wow|pubg|valorant|roblox|word|excel|photoshop|windows|android|chatgpt|google|facebook|instagram|tiktok|youtube|netflix|whatsapp|amazon|uber|spotify)\b|\bmonde ouvert\b|\bopen[- ]world\b|\bmmo\w*\b|\bsyst[eè]me d.exploitation\b|\bmoteur (de jeu )?3d complet\b|\b(r[eé]seau social|moteur de recherche|navigateur web) complet\b"
function Est-Trop-Gros([string]$q) { $d = Sans-Annexes $q; ($d -match $reProjet) -and ($d -match $reGrosOuvrage) }
function Trop-Gros-Par-Le-Code([string]$q) {
    $d = Sans-Annexes $q
    $estJeu = $d -match '(?i)\bjeux?\b'
    $modele = [regex]::Match($d, $reGrosOuvrage).Value.Trim()
    [pscustomobject]@{ chef = 'le code'
        raison = "$(if ($estJeu) { 'Un jeu' } else { 'Un logiciel' }) $(if ($modele) { "« $modele »" } else { 'de cette taille' }) demande des années de travail à de grandes équipes ; moi, je fais bien les petits programmes et les pages qui tiennent en un fichier"
        reduite = if ($estJeu) { "un petit jeu en 2D d'un seul niveau, dans une page web, avec l'idée principale de ta demande" } else { "une petite page web qui fait la fonction principale de ta demande" } }
}
# La réponse franche : écrite par le code (rien à inventer), sans action sur le PC. La version réduite se demande en une phrase.
function Repondre-Trop-Gros([string]$pourHisto, $tg) {
    if ($script:parcours) { $script:parcours.categorie = 'projet' }
    Etape-Parcours 'plan' @{ etapes = @(); verdict = 'trop gros'; raison = $tg.raison; qui = "$($tg.chef)" }
    $rep = "Mon capitaine, je préfère être franche : c'est trop gros pour moi, je risquerais de tourner longtemps sans arriver au bout. $($tg.raison.TrimEnd('.'))."
    if ($tg.reduite) { $rep += "`nCe que je peux faire à la place, et vérifier : $($tg.reduite.TrimEnd('.')). Si ça te va, demande-le-moi avec ce que tu veux dedans, et je m'y mets." }
    $rep += "`n(Je n'ai rien lancé sur ton PC.)"
    Write-Host ""; Afficher-Texte $rep
    [void]$historique.Add(@{ role = 'user'; content = $pourHisto }); [void]$historique.Add(@{ role = 'assistant'; content = $rep })
    Noter $pourHisto 'projet-trop-gros' $rep
}
function Mode-Projet([string]$q, [string]$fiche = 'aucune', [string]$PourHistorique = '') {
    $etapes = Plan-Projet $q $fiche
    $pourHisto = if ($PourHistorique) { $PourHistorique } else { Sans-Annexes $q }
    if (-not $etapes -and $script:projetTropGros) { Repondre-Trop-Gros $pourHisto $script:projetTropGros; return $true }
    if (-not $etapes) { return $false }
    if ($script:parcours) { $script:parcours.categorie = 'projet'; $script:parcours.budget = Budget-Projet $etapes.Count }
    Demarrer-Tache $pourHisto $fiche; $script:tache.plan = @($etapes); $script:tache.complexe = $false
    Etape-Parcours 'plan' @{ etapes = @($etapes | ForEach-Object { "$($_.n). $($_.titre) [preuve : $(Texte-Preuve $_)]" }); verdict = "$($etapes.Count) étapes" }
    Write-Host "  → Plan du projet ($($etapes.Count) étapes, chacune vérifiée par le code avant la suivante) :" -ForegroundColor DarkCyan
    foreach ($e in $etapes) { Write-Host "    $($e.n). $($e.titre)  [preuve : $(Texte-Preuve $e)]" -ForegroundColor DarkGray }
    Executer-Projet $pourHisto
    return $true
}
function Executer-Projet([string]$pourHisto) {
    $plan = Etapes-Projet; $n = $plan.Count
    $script:modeProjet = $true
    try {
        foreach ($e in $plan) {
            if ($e.etat -eq 'vérifié') { continue }
            Write-Host "`n  ▶ Étape $($e.n)/$n : $($e.titre)" -ForegroundColor Cyan
            $v = $null; $note = ''
            for ($essai = 1; $essai -le 2; $essai++) {
                $horsB = Budget-Depasse
                if ($horsB) { Arreter-Budget $pourHisto $horsB 'aucune' $pourHisto; return }
                $nAvant = if ($script:parcours) { $script:parcours.etapes.Count } else { 0 }
                $script:actionsEtapeProjet = New-Object System.Collections.ArrayList
                Lancer-Goose (Message-Etape-Projet $e $n $note) -Fiche 'aucune' -PourHistorique "$pourHisto (étape $($e.n)/$n : $($e.titre))"
                if ($script:parcours -and @($script:parcours.etapes | Select-Object -Skip $nAvant | Where-Object { $_.quoi -eq 'budget' }).Count) { return }   # arrêté par le budget : bilan déjà dit
                $v = Verifier-Preuve $e @($script:actionsEtapeProjet)
                Etape-Parcours 'preuve' @{ etape = $e.n; ok = $v.ok; verdict = $(if ($v.ok) { 'vérifiée' } else { 'manquante' }); raison = $v.detail; sans_ia = $true }
                if ($v.ok) { break }
                Write-Host "  ✗ Étape $($e.n)/$n : preuve manquante ($($v.detail))$(if ($essai -eq 1) { ' : je la fais refaire une fois' })" -ForegroundColor Yellow
                $note = "la preuve attendue n'est pas là ($($v.detail)). Regarde pourquoi, corrige, et refais seulement ce qui manque."
            }
            $e.detail = $v.detail
            if (-not $v.ok) {
                $e.etat = 'échec'; $script:tache.maj = (Get-Date).ToString('o')
                $rep = "Mon capitaine, je m'arrête à l'étape $($e.n) sur $n (« $($e.titre) ») : la preuve attendue n'est pas là ($($v.detail)), même après un deuxième essai. Je préfère te le dire plutôt que de continuer sur une base fausse.`n$(Avancement-Projet-Texte)`nDis « continue » pour que je reprenne cette étape, ou dis-moi comment tu veux que je m'y prenne."
                Write-Host ""; Afficher-Texte $rep
                [void]$historique.Add(@{ role = 'user'; content = $pourHisto }); [void]$historique.Add(@{ role = 'assistant'; content = $rep; source = 'pc' })
                Noter $pourHisto 'projet-arret' $rep
                return
            }
            $e.etat = 'vérifié'; $script:tache.maj = (Get-Date).ToString('o')
            Write-Host "  ✓ Étape $($e.n)/$n vérifiée par le code : $($v.detail)" -ForegroundColor Green
        }
        $script:tache.fini = $true
        $rep = "Mon capitaine, le projet est fini : les $n étapes sont faites et chacune a été vérifiée par le code.`n$(Avancement-Projet-Texte)"
        Write-Host ""; Afficher-Texte $rep
        [void]$historique.Add(@{ role = 'user'; content = $pourHisto }); [void]$historique.Add(@{ role = 'assistant'; content = $rep; source = 'pc' })
        Noter $pourHisto 'projet-fini' $rep
    } finally { $script:modeProjet = $false }
}
