# ============================================================================
#  CONSEIL D'IA LOCALES : plusieurs agents travaillent ensemble sur ta question
# ============================================================================
#  Tour 1  : deux agents répondent EN MÊME TEMPS, chacun de son côté
#            - Agent Qwen  (qwen3.5:4b, carte graphique, rapide)
#            - Agent Gemma (gemma4:e2b, processeur, autre "façon de penser")
#  Tour 2  : chacun lit la réponse de l'autre, relève ses erreurs et corrige la sienne
#  Final   : un juge fusionne le meilleur des deux en UNE réponse
#
#  Usage :
#    conseil.ps1                         -> mode conversation (pose tes questions en boucle)
#    conseil.ps1 -Question "..."         -> une seule question
#    -Web        : les agents s'appuient d'abord sur une recherche Internet
#    -Expert     : le juge final est qwen3:8b (plus intelligent, plus lent)
#    -Rapide     : saute le tour 2 (débat)
#    -Details    : affiche aussi les réponses intermédiaires de chaque agent
# ============================================================================
param(
    [string]$Question,
    [string]$Contexte,   # fin de la conversation en cours (envoyée par oOTA), pour comprendre les questions de suite
    [switch]$Web, [switch]$Expert, [switch]$Rapide, [switch]$Details,
    [switch]$PourOota,   # 21/11/2026 : appelé par oOTA : seule la réponse sort (oOTA la nettoie et l'affiche), pas le cadre
    [string]$AgentGPU = 'qwen3.5-4b-libre',   # 27/11/2026 : le 4B passé par Heretic (moins de refus)
    [string]$AgentCPU = 'gemma4:e2b-it-qat',
    [int]$MaxMots = 250
)

$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:11434'   # pas « localhost » : 2 s perdues par connexion (IPv6 essayé avant)
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
$logDir = Join-Path $PSScriptRoot 'conseil_logs'
New-Item -ItemType Directory -Force $logDir | Out-Null

# Repli si Gemma n'est pas installé : le modèle de l'agent Qwen, lancé sur le processeur
# (20/11/2026 : l'ancien remplaçant qwen3:4b-instruct a été retiré du PC)
$installes = (& $ollama list | Out-String)
if ($installes -notmatch [regex]::Escape(($AgentCPU -split ':')[0])) {
    Write-Host "  ($AgentCPU n'est pas installé : le 2e agent utilise $AgentGPU sur le processeur. Pour le vrai 2e avis : ollama pull $AgentCPU)" -ForegroundColor Yellow
    $AgentCPU = $AgentGPU
}
$Juge = if ($Expert) { 'qwen3:8b' } else { $AgentGPU }

# --- Appel d'un modèle (exécuté dans un job pour le parallélisme) -------------
$appel = {
    param($api, $model, $system, $user, $surGPU, $maxTokens)
    $opts = @{ num_predict = $maxTokens; temperature = 0.6 }
    if ($surGPU) { $opts.num_ctx = 16384 } else { $opts.num_ctx = 8192; $opts.num_gpu = 0 }
    $msgs = @(@{ role = 'system'; content = $system }, @{ role = 'user'; content = $user })
    $corps = @{ model = $model; messages = $msgs; stream = $false; think = $false; options = $opts }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $r = Invoke-RestMethod "$api/api/chat" -Method Post -Body ([Text.Encoding]::UTF8.GetBytes(($corps | ConvertTo-Json -Depth 6))) -ContentType 'application/json; charset=utf-8' -TimeoutSec 900
    } catch {
        # Modèle sans mode "réflexion" : on réessaie sans le paramètre think
        $corps.Remove('think')
        $r = Invoke-RestMethod "$api/api/chat" -Method Post -Body ([Text.Encoding]::UTF8.GetBytes(($corps | ConvertTo-Json -Depth 6))) -ContentType 'application/json; charset=utf-8' -TimeoutSec 900
    }
    [pscustomobject]@{ Texte = $r.message.content.Trim(); Secondes = [math]::Round($sw.Elapsed.TotalSeconds) }
}

function Lancer($model, $system, $user, $surGPU, $maxTokens = 600) {
    Start-Job -ScriptBlock $appel -ArgumentList $api, $model, $system, $user, $surGPU, $maxTokens
}
function Attendre($jobs, $libelle) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (($jobs | Where-Object State -eq 'Running').Count -gt 0) {
        # 20/11/2026 : Échap / « stop » dans oOTA (veilleur d'assistant.ps1) arrête aussi le débat en cours
        if ($global:ootaArret -and $global:ootaArret.demande) { $jobs | Stop-Job -ErrorAction SilentlyContinue; $jobs | Remove-Job -Force -ErrorAction SilentlyContinue; Write-Host ""; throw (New-Object OperationCanceledException 'arrêt demandé') }
        Write-Host ("`r  $libelle ... {0:N0} s " -f $sw.Elapsed.TotalSeconds) -NoNewline -ForegroundColor DarkGray
        Start-Sleep -Milliseconds 700
    }
    Write-Host ("`r  $libelle : terminé en {0:N0} s          " -f $sw.Elapsed.TotalSeconds) -ForegroundColor DarkGray
    $res = foreach ($j in $jobs) { if ($j.State -eq 'Failed') { [pscustomobject]@{ Texte = "(erreur : $($j.ChildJobs[0].JobStateInfo.Reason.Message))"; Secondes = 0 } } else { Receive-Job $j } }
    $jobs | Remove-Job -Force
    return $res
}

Add-Type -Namespace W -Name Veille -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);' -ErrorAction SilentlyContinue

function Conseil([string]$q) {
    [void][W.Veille]::SetThreadExecutionState([uint32]2147483649)   # pas de mise en veille pendant le travail des agents
    try { ConseilInterne $q } finally { [void][W.Veille]::SetThreadExecutionState([uint32]2147483648) }
}

function ConseilInterne([string]$q) {
    $debut = Get-Date
    $journal = New-Object System.Text.StringBuilder
    [void]$journal.AppendLine("# Conseil du $($debut.ToString('dd/MM/yyyy HH:mm'))`n`n## Question`n$q")

    # --- Recherche Internet facultative ---------------------------------------
    $contexte = ''
    if ($Web) {
        Write-Host "  Recherche Internet..." -ForegroundColor DarkGray
        $rech = Join-Path $env:USERPROFILE '.agents\skills\recherche-web\recherche.ps1'
        $contexte = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rech -Requete $q -Max 5 | Out-String).Trim()
        if ($contexte) { $contexte = "Résultats d'une recherche Internet (à utiliser si pertinent, cite les liens) :`n$contexte`n`n" }
        [void]$journal.AppendLine("`n## Recherche`n$contexte")
    }

    # Identité d'oOTA : sans elle, les agents se présentent comme « Qwen d'Alibaba » / « Gemma de Google »
    # et ne savent pas que « oOTA » / « mon projet » désigne le projet de l'utilisateur.
    $identite = ''
    try { $identite = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'oota_identite.md')).Trim() } catch {}
    if ($Contexte) {
        $contexte = "Début de la conversation (pour comprendre la question) :`n$Contexte`n`n" + $contexte
        [void]$journal.AppendLine("`n## Conversation précédente`n$Contexte")
    }

    # 21/11/2026 (bilan du soir) : « Tu penses quoi de GTA VI ? » -> « la sortie prévue pour le 19 novembre 2026 n'est qu'une projection
    # issue de rumeurs », alors que les résultats (19/11/2026) disaient « GTA 6 est sorti » et que nous étions le 21/11/2026. Les agents et
    # le juge ne recevaient pas la date du jour : pour eux, on est encore dans l'année de leurs connaissances, et 2026 est le futur.
    $aujourdhui = "Nous sommes le $((Get-Date).ToString('dddd d MMMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('fr-FR'))). Tes connaissances s'arrêtent avant cette date : ce que les résultats de recherche datent d'avant aujourd'hui a déjà eu lieu, ce n'est pas une projection."
    $regle = "$aujourdhui Réponds en français, de façon exacte et concrète, en $MaxMots mots maximum. Si tu n'es pas sûr d'un fait, dis-le au lieu d'inventer. Tu parles au nom d'oOTA : ne te présente jamais comme un modèle d'Alibaba ou de Google, et ne débats jamais de l'identité des modèles."
    $sysQ = "$identite`n`nDans ce conseil, tu es l'Agent Qwen, l'une des deux IA internes d'oOTA. $regle"
    $sysG = "$identite`n`nDans ce conseil, tu es l'Agent Gemma, l'une des deux IA internes d'oOTA. $regle"

    # --- Tour 1 : réponses indépendantes, en parallèle ------------------------
    $t1 = Attendre @( (Lancer $AgentGPU $sysQ "$contexte$q" $true), (Lancer $AgentCPU $sysG "$contexte$q" $false) ) "Tour 1 - les 2 agents réfléchissent en parallèle"
    $repQ = $t1[0].Texte; $repG = $t1[1].Texte
    [void]$journal.AppendLine("`n## Tour 1 - Agent Qwen ($AgentGPU, $($t1[0].Secondes) s)`n$repQ`n`n## Tour 1 - Agent Gemma ($AgentCPU, $($t1[1].Secondes) s)`n$repG")
    if ($Details) { Write-Host "`n--- Agent Qwen ---" -ForegroundColor Cyan; $repQ; Write-Host "`n--- Agent Gemma ---" -ForegroundColor Magenta; $repG; "" }

    # --- Tour 2 : débat croisé, en parallèle ----------------------------------
    if (-not $Rapide) {
        $debat = "Question : $q`n`nTa première réponse :`n{0}`n`nRéponse de ton collègue :`n{1}`n`nRelève en 1 à 3 points les erreurs ou oublis de ton collègue (ou dis qu'il a raison), puis donne ta réponse corrigée et améliorée."
        $t2 = Attendre @( (Lancer $AgentGPU $sysQ ($debat -f $repQ, $repG) $true), (Lancer $AgentCPU $sysG ($debat -f $repG, $repQ) $false) ) "Tour 2 - les agents débattent"
        $repQ = $t2[0].Texte; $repG = $t2[1].Texte
        [void]$journal.AppendLine("`n## Tour 2 - Agent Qwen ($($t2[0].Secondes) s)`n$repQ`n`n## Tour 2 - Agent Gemma ($($t2[1].Secondes) s)`n$repG")
        if ($Details) { Write-Host "`n--- Agent Qwen (après débat) ---" -ForegroundColor Cyan; $repQ; Write-Host "`n--- Agent Gemma (après débat) ---" -ForegroundColor Magenta; $repG; "" }
    }

    # --- Synthèse par le juge -------------------------------------------------
    # 21/11/2026 (conversation de l'utilisateur, « Tu penses quoi de GTA VI ? ») : la synthèse vouvoyait, parlait de « la version A », promettait
    # « je lance une recherche » (le juge ne lance rien) et répétait des rumeurs inventées par un agent (noms d'acteurs). L'utilisateur ne
    # voit ni le débat ni les réponses A et B : la réponse finale doit se lire seule. Les faits viennent des résultats de recherche.
    $sysJ = "$identite`n`n$aujourdhui`n`nTu es le juge du conseil d'oOTA. Tu reçois deux réponses à la même question. Écris UNE réponse finale en français, au nom d'oOTA, en tutoyant l'utilisateur : garde ce qui est juste et utile dans chacune, corrige les erreurs (en t'appuyant sur la description d'oOTA ci-dessus et sur les résultats de recherche s'il y en a), élimine les répétitions. L'utilisateur ne voit pas le débat : ta réponse se lit seule, comme si oOTA répondait directement ; si un point reste incertain, dis-le simplement (« ce n'est pas confirmé »). Un nom, une date ou un chiffre qui n'est pas dans les résultats de recherche et que tu n'es pas sûr de connaître : ne l'écris pas, parce qu'une rumeur répétée par le conseil devient une fausse information. Tu ne peux rien lancer toi-même : ne promets aucune action. Pas : « Je ne suis pas d'accord avec la version A… Je lance une recherche, dites-moi… ». Mais : « Mon capitaine, voici ce qu'on sait… ; ce qui n'est pas encore confirmé, c'est… ». Ne cite jamais Qwen, Gemma, Alibaba ou Google."
    $t3 = Attendre @( (Lancer $Juge $sysJ "${contexte}Question : $q`n`nRéponse A :`n$repQ`n`nRéponse B :`n$repG" $true 900) ) "Synthèse finale par le juge ($Juge)"
    $final = $t3[0].Texte
    [void]$journal.AppendLine("`n## Réponse finale ($Juge)`n$final")

    $duree = (Get-Date) - $debut
    $fichier = Join-Path $logDir ("conseil_{0}.md" -f $debut.ToString('yyyyMMdd_HHmmss'))
    [IO.File]::WriteAllText($fichier, $journal.ToString(), (New-Object Text.UTF8Encoding $true))

    if ($PourOota) {
        Write-Host ("  (conseil terminé en {0:N0} s ; le débat complet : {1})" -f $duree.TotalSeconds, $fichier) -ForegroundColor DarkGray
        $final; return
    }
    Write-Host "`n================ RÉPONSE DU CONSEIL ================" -ForegroundColor Green
    $final
    Write-Host ("====================================================`n  Durée : {0:N0} s | détail du débat : {1}`n" -f $duree.TotalSeconds, $fichier) -ForegroundColor DarkGray
}

Write-Host "Conseil d'IA : $AgentGPU (GPU) + $AgentCPU (CPU) | juge : $Juge$(if($Web){' | Internet activé'})" -ForegroundColor Green
if ($Question) { Conseil $Question }
else {
    Write-Host "Pose ta question (ou tape 'quitter')." -ForegroundColor Green
    while ($true) {
        $q = Read-Host "`nToi"
        if ($q -match '^\s*(quitter|exit|q)\s*$') { break }
        if ($q.Trim()) { Conseil $q }
    }
}
