# ==========================================================================================
#  oOTA — tableau de bord (12/11/2026, demande de l'utilisateur)
#  Petit serveur local (http://localhost:8766, jamais visible depuis le réseau) qui mesure
#  ce qu'oOTA utilise : sessions, RAM, cœurs, carte graphique, place sur le disque.
#  La page (page.html) s'ouvre dans sa propre fenêtre Edge (mode application).
#  Lancé à la demande (fiche tableau-de-bord-oota), ou au démarrage d'oOTA si OOTA_TABLEAU=1 (19/11/2026).
#  S'arrête tout seul 60 s après la fermeture de la fenêtre.
#  Lecture seule, sauf la page « Discussion » (/discussion, 17/11/2026) : elle donne tes messages à oOTA,
#  qui agit avec ses garde-fous habituels, comme dans sa fenêtre texte.
#  Ouvrir directement la discussion : serveur.ps1 -Ouvrir -Page discussion
# ==========================================================================================
param([int]$Port = 8766, [switch]$Ouvrir, [ValidateSet('tableau', 'discussion')][string]$Page = 'tableau')
$ErrorActionPreference = 'Continue'
$ici     = $PSScriptRoot
$racine  = Split-Path -Parent $ici                       # dossier « Assistant oOTA »
$adresse = "http://localhost:$Port/"
$api     = 'http://127.0.0.1:11434'

function Ouvrir-Fenetre {
    $edge = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe' -ErrorAction SilentlyContinue).'(default)'
    $url = if ($Page -eq 'discussion') { "${adresse}discussion" } else { $adresse }
    if ($edge -and (Test-Path $edge)) { Start-Process $edge -ArgumentList "--app=$url", '--window-size=1240,900' }
    else { Start-Process $url }
}

# --- Une seule copie du serveur : s'il tourne déjà, on ouvre juste la fenêtre ---------------
$ecoute = New-Object Net.HttpListener
$ecoute.Prefixes.Add($adresse)
try { $ecoute.Start() } catch { if ($Ouvrir) { Ouvrir-Fenetre }; exit }
if ($Ouvrir) { Ouvrir-Fenetre }

Add-Type -AssemblyName Microsoft.VisualBasic
$infoPC    = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
$coeurs    = [Environment]::ProcessorCount
$ramTotale = [double]$infoPC.TotalPhysicalMemory
$nvsmi     = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source

# --- Place sur le disque : calculée à part (toutes les 5 min), car c'est lent --------------
$partage = [hashtable]::Synchronized(@{ tailles = $null })
$calcul = [powershell]::Create()
[void]$calcul.AddScript({
    param($partage, $racine, $api)
    function Taille([string]$d) {
        if (-not (Test-Path -LiteralPath $d)) { return 0 }
        $s = 0
        try { foreach ($f in [IO.Directory]::EnumerateFiles($d, '*', [IO.SearchOption]::AllDirectories)) { try { $s += ([IO.FileInfo]$f).Length } catch {} } } catch {}
        return $s
    }
    while ($true) {
        $parties = @(
            @{ nom = 'Modèles d''IA (Ollama)';   chemin = "$env:USERPROFILE\.ollama\models" }
            @{ nom = 'Projet oOTA (scripts, mémoire…)'; chemin = $racine }
            @{ nom = 'Sauvegardes';               chemin = "$env:USERPROFILE\GooseBackups" }
            @{ nom = 'Goose (réglages, historique)'; chemin = "$env:APPDATA\Block\goose" }
            @{ nom = 'Fiches de procédure';       chemin = "$env:USERPROFILE\.agents\skills" }
            @{ nom = 'Outils d''oOTA (AppData)';  chemin = "$env:LOCALAPPDATA\oOTA" }
        )
        $liste = foreach ($p in $parties) { [pscustomobject]@{ nom = $p.nom; octets = [double](Taille $p.chemin) } }
        # détail du dossier du projet (sous-dossiers)
        $detail = foreach ($d in (Get-ChildItem -LiteralPath $racine -Directory -Force -ErrorAction SilentlyContinue)) { [pscustomobject]@{ nom = $d.Name; octets = [double](Taille $d.FullName) } }
        $fichiersRacine = (Get-ChildItem -LiteralPath $racine -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $detail = @($detail) + [pscustomobject]@{ nom = '(fichiers à la racine)'; octets = [double]$fichiersRacine }
        # modèles installés (taille de chacun)
        $modeles = @()
        try { $modeles = @((Invoke-RestMethod "$api/api/tags" -TimeoutSec 5).models | ForEach-Object { [pscustomobject]@{ nom = $_.name; octets = [double]$_.size } }) } catch {}
        $c = Get-PSDrive C -ErrorAction SilentlyContinue
        # rangé en texte JSON : un objet créé dans une autre tâche ne se mélange pas bien avec ceux du serveur
        $partage.tailles = [pscustomobject]@{
            parties = @($liste | Sort-Object octets -Descending)
            projet  = @($detail | Sort-Object octets -Descending)
            modeles = @($modeles | Sort-Object octets -Descending)
            disque  = [pscustomobject]@{ utilise = [double]$c.Used; libre = [double]$c.Free }
            calcule = (Get-Date).ToString('HH:mm')
        } | ConvertTo-Json -Depth 4 -Compress
        Start-Sleep -Seconds 300
    }
}).AddArgument($partage).AddArgument($racine).AddArgument($api)
[void]$calcul.BeginInvoke()

# --- Mesures en direct (toutes les 2 s) ---------------------------------------------------
$avant = @{}            # PID -> secondes de processeur à la mesure précédente
$commandes = @{}        # PID -> ligne de commande (pour reconnaître les scripts d'oOTA)
$historique = New-Object System.Collections.Generic.List[object]
$dernier = $null
$horlogeAvant = [Diagnostics.Stopwatch]::StartNew()

function Groupe($p, [string]$cmd) {
    $n = $p.ProcessName
    if ($p.Id -eq $PID) { return 'tableau' }
    if ($n -eq 'goose') { return 'goose' }
    if ($n -like 'ollama*') { return 'ollama' }
    if ($cmd -match 'assistant\.ps1') { return 'oota' }
    if ($cmd -match 'Assistant oOTA') { return 'scripts' }
    return $null
}

function Mesurer {
    $dt = $script:horlogeAvant.Elapsed.TotalSeconds; $script:horlogeAvant.Restart()
    $procs = Get-Process
    # lignes de commande : seulement pour les nouveaux programmes qui peuvent être des scripts d'oOTA
    $aVoir = @($procs | Where-Object { $_.ProcessName -in 'powershell', 'pwsh', 'python', 'node' -and -not $script:commandes.ContainsKey($_.Id) })
    if ($aVoir.Count) {
        foreach ($w in (Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe' OR Name='python.exe' OR Name='node.exe'" -ErrorAction SilentlyContinue)) {
            $script:commandes[[int]$w.ProcessId] = [string]$w.CommandLine
        }
        foreach ($p in $aVoir) { if (-not $script:commandes.ContainsKey($p.Id)) { $script:commandes[$p.Id] = '' } }
    }
    $groupes = @{}
    foreach ($g in 'oota', 'scripts', 'goose', 'ollama', 'tableau') { $groupes[$g] = @{ ram = 0.0; cpu = 0.0; n = 0 } }
    $cpuTotal = 0.0; $nouveau = @{}; $sessions = @(); $gooses = @(); $interface = $false
    # [math]::Max(0.0, …) et pas Max(0, …) : avec 0, PowerShell arrondit à un entier (tout devenait 0 cœur)
    foreach ($p in $procs) {
        $t = $null; try { $t = $p.TotalProcessorTime.TotalSeconds } catch {}
        $d = 0.0
        if ($null -ne $t) { $nouveau[$p.Id] = $t; if ($script:avant.ContainsKey($p.Id) -and $dt -gt 0) { $d = [math]::Max(0.0, ($t - $script:avant[$p.Id]) / $dt) } }
        $cpuTotal += $d
        $cmd = if ($script:commandes.ContainsKey($p.Id)) { $script:commandes[$p.Id] } else { '' }
        $g = Groupe $p $cmd
        if (-not $g) { continue }
        $groupes[$g].ram += $p.WorkingSet64; $groupes[$g].cpu += $d; $groupes[$g].n++
        $debut = ''; try { $debut = $p.StartTime.ToString('HH:mm') } catch {}
        if ($g -eq 'oota') { $sessions += [pscustomobject]@{ pid = $p.Id; debut = $debut; ram = [double]$p.WorkingSet64; question = [bool]($cmd -match '-Question') } }
        if ($g -eq 'goose') { $gooses += [pscustomobject]@{ pid = $p.Id; debut = $debut; ram = [double]$p.WorkingSet64 } }
        if ($g -eq 'scripts' -and $cmd -match 'interface\.py') { $interface = $true }
    }
    $script:avant = $nouveau
    $vivants = @{}; foreach ($p in $procs) { $vivants[$p.Id] = $true }
    foreach ($k in @($script:commandes.Keys)) { if (-not $vivants.ContainsKey($k)) { $script:commandes.Remove($k) } }

    # modèles chargés dans Ollama (et place prise sur la carte graphique)
    $charges = @()
    try { $charges = @((Invoke-RestMethod "$api/api/ps" -TimeoutSec 2).models | ForEach-Object { [pscustomobject]@{ nom = $_.name; octets = [double]$_.size; vram = [double]$_.size_vram; jusqua = ([datetime]$_.expires_at).ToString('HH:mm') } }) } catch {}
    # carte graphique
    $gpu = $null
    if ($nvsmi) {
        try {
            $l = (& $nvsmi --query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits 2>$null | Select-Object -First 1) -split ',\s*'
            $gpu = [pscustomobject]@{ nom = $l[0]; utilisation = [double]$l[1]; vramUtilisee = [double]$l[2] * 1MB; vramTotale = [double]$l[3] * 1MB; temperature = [double]$l[4] }
        } catch {}
    }
    $ramLibre = [double]$infoPC.AvailablePhysicalMemory
    $ramOota = 0.0; $cpuOota = 0.0
    foreach ($g in 'oota', 'scripts', 'goose', 'ollama') { $ramOota += $groupes[$g].ram; $cpuOota += $groupes[$g].cpu }
    $point = [pscustomobject]@{
        t = (Get-Date).ToString('HH:mm:ss')
        ramOota = $ramOota; ramPC = $ramTotale - $ramLibre
        cpuOota = [math]::Round($cpuOota, 3); cpuPC = [math]::Round([math]::Min($cpuTotal, $coeurs), 3)
        vram = if ($gpu) { $gpu.vramUtilisee } else { 0 }; gpu = if ($gpu) { $gpu.utilisation } else { 0 }
    }
    $script:historique.Add($point); while ($script:historique.Count -gt 180) { $script:historique.RemoveAt(0) }   # 6 minutes
    $script:dernier = [pscustomobject]@{
        coeurs = $coeurs; ramTotale = $ramTotale
        groupes = [pscustomobject]@{
            oota    = [pscustomobject]@{ nom = 'Fenêtres oOTA';            ram = $groupes.oota.ram;    cpu = $groupes.oota.cpu;    n = $groupes.oota.n }
            ollama  = [pscustomobject]@{ nom = 'Ollama (les modèles d''IA)'; ram = $groupes.ollama.ram;  cpu = $groupes.ollama.cpu;  n = $groupes.ollama.n }
            goose   = [pscustomobject]@{ nom = 'Goose (agit sur le PC)';     ram = $groupes.goose.ram;   cpu = $groupes.goose.cpu;   n = $groupes.goose.n }
            scripts = [pscustomobject]@{ nom = 'Équipe, mémoire, tests';     ram = $groupes.scripts.ram; cpu = $groupes.scripts.cpu; n = $groupes.scripts.n }
        }
        tableau = [pscustomobject]@{ ram = $groupes.tableau.ram; cpu = $groupes.tableau.cpu }
        sessions = @($sessions); gooses = @($gooses); interface = $interface; modeles = @($charges); gpu = $gpu
        point = $point
    }
}

# --- Bouton « Tout arrêter » (12/11/2026, demande de l'utilisateur : « stop tout ce que fait oOTA ») -------------
# Arrête : Goose (et ses commandes), les fenêtres oOTA (assistant.ps1), tous les scripts d'oOTA (équipe, mémoire,
# tests, banc, gardiens, interface de l'équipe), avec TOUS leurs sous-programmes ; puis décharge les modèles d'Ollama.
# Ne touche pas : ce tableau de bord, le service Ollama lui-même (il reste prêt), les autres programmes du PC.
function Tout-Arreter([switch]$Essai) {   # -Essai : liste seulement, n'arrête rien (pour tester)
    $tous = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
    $parPid = @{}; foreach ($p in $tous) { $parPid[[int]$p.ProcessId] = $p }
    $cibles = @{}   # PID -> catégorie (pas [ordered] : avec un nombre, [ordered] lit une POSITION au lieu d'une clé)
    foreach ($p in $tous) {
        $id = [int]$p.ProcessId; $cmd = [string]$p.CommandLine; $n = [string]$p.Name
        if ($id -eq $PID -or $cmd -match 'tableau-de-bord\\serveur\.ps1') { continue }
        $cat = if ($n -eq 'goose.exe') { 'goose' }
               elseif ($cmd -match 'assistant\.ps1') { 'fenetre' }
               elseif ($cmd -match 'Assistant oOTA' -or $cmd -match '\\oOTA\\shell\\' -or $cmd -match 'oota_goose_coupe') { 'script' }
               else { $null }
        if ($cat) { $cibles[$id] = $cat }
    }
    # tous les sous-programmes (les commandes lancées par Goose, les tests lancés par oOTA…)
    $enfants = @{}; foreach ($p in $tous) { $pp = [int]$p.ParentProcessId; if (-not $enfants.ContainsKey($pp)) { $enfants[$pp] = @() }; $enfants[$pp] += [int]$p.ProcessId }
    $file = New-Object System.Collections.Queue; foreach ($k in @($cibles.Keys)) { $file.Enqueue($k) }
    while ($file.Count) {
        $k = $file.Dequeue()
        foreach ($e in @($enfants[$k])) {
            if ($null -eq $e -or $e -eq $PID -or $cibles.ContainsKey($e)) { continue }
            $nomE = [string]$parPid[$e].Name
            if ($nomE -in 'msedge.exe', 'conhost.exe', 'OpenConsole.exe', 'WindowsTerminal.exe') { continue }   # fenêtre du tableau, consoles : rien à couper
            $cibles[$e] = 'sous-programme'; $file.Enqueue($e)
        }
    }
    $detail = @()
    foreach ($id in @($cibles.Keys)) {
        $p = $parPid[$id]; $ok = $true
        if (-not $Essai) { try { Stop-Process -Id $id -Force -ErrorAction Stop } catch { $ok = -not (Get-Process -Id $id -ErrorAction SilentlyContinue) } }
        $cmd = [string]$p.CommandLine
        $quoi = if ($cmd -match '([\w\-]+\.(ps1|py|js))') { $Matches[1] } else { [string]$p.Name }
        $detail += [pscustomobject]@{ pid = $id; cat = $cibles[$id]; nom = [string]$p.Name; quoi = $quoi; arrete = $ok }
    }
    # modèles d'IA : déchargés (libère la carte graphique) ; le service Ollama reste lancé
    $modeles = @(); $vram = 0.0
    try {
        foreach ($m in @((Invoke-RestMethod "$api/api/ps" -TimeoutSec 5).models)) {
            try { if (-not $Essai) { Invoke-RestMethod "$api/api/generate" -Method Post -ContentType 'application/json' -TimeoutSec 30 -Body (@{ model = $m.name; keep_alive = 0 } | ConvertTo-Json) | Out-Null }; $modeles += [string]$m.name; $vram += [double]$m.size_vram } catch {}
        }
    } catch {}
    # le tableau de bord recalcule tout de suite
    $script:commandes = @{}
    [pscustomobject]@{
        heure = (Get-Date).ToString('HH:mm:ss')
        goose = @($detail | Where-Object cat -eq 'goose').Count
        fenetres = @($detail | Where-Object cat -eq 'fenetre').Count
        scripts = @($detail | Where-Object cat -eq 'script').Count
        sousProgrammes = @($detail | Where-Object cat -eq 'sous-programme').Count
        echecs = @($detail | Where-Object { -not $_.arrete }).Count
        modeles = @($modeles); vram = $vram
        detail = @($detail)
    }
}

# --- Discussion avec oOTA (idée n°25, 17/11/2026) ------------------------------------------------------------------------------
# Pourquoi pas Open WebUI : il parle directement aux modèles et contourne tout ce qui fait oOTA (aiguillage, outils sûrs, Goose,
# juge, garde-fous, mémoire). Ici, chaque message est donné à oOTA elle-même (assistant.ps1 -Question), une demande à la fois,
# et la page suit son travail en direct. La conversation de la page est à part (conversation-web.json) : la fenêtre texte
# d'oOTA, ouverte en même temps, ne l'écrase pas. Les garde-fous restent les mêmes (fenêtre de permission avant une suppression…).
$fichierDiscussion = Join-Path $env:LOCALAPPDATA 'oOTA\conversation-web.json'
$script:travail = $null
function Sans-Couleurs([string]$t) { ($t -replace '\x1b\[[0-9;?]*[A-Za-z]', '' -replace '\x1b\][^\x07]*\x07', '') }
function Lancer-Demande([string]$texte) {
    $texte = $texte.Trim()
    if (-not $texte) { return @{ erreur = 'message vide' } }
    if ($texte.Length -gt 4000) { return @{ erreur = 'message trop long (4 000 caractères au plus)' } }
    if ($script:travail -and -not $script:travail.proc.HasExited) { return @{ erreur = "oOTA travaille encore sur « $($script:travail.texte) »" } }
    $id = Get-Date -Format 'yyyyMMdd_HHmmss'
    $dossierT = Join-Path $env:TEMP 'oota_web'; New-Item -ItemType Directory -Force $dossierT | Out-Null
    $fq = Join-Path $dossierT "$id.question.txt"; $fs = Join-Path $dossierT "$id.sortie.txt"
    [IO.File]::WriteAllText($fq, $texte, (New-Object Text.UTF8Encoding $false))
    New-Item -ItemType Directory -Force (Split-Path $fichierDiscussion) | Out-Null
    # la question passe par un fichier (jamais collée dans la ligne de commande : guillemets, accents, « ; » sans danger)
    $cmd = "[Console]::OutputEncoding = [Text.Encoding]::UTF8; `$env:OOTA_CONVERSATION = '$($fichierDiscussion -replace "'", "''")'; `$env:OOTA_SANS_WT = '1'; `$env:OOTA_SANS_TABLEAU = '1'; & '$((Join-Path $racine 'assistant.ps1') -replace "'", "''")' -Question ([IO.File]::ReadAllText('$($fq -replace "'", "''")', [Text.Encoding]::UTF8))"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $enc" -WindowStyle Hidden -PassThru -RedirectStandardOutput $fs -RedirectStandardError "$fs.err"
    $script:travail = @{ id = $id; texte = $texte; proc = $p; sortie = $fs; debut = Get-Date }
    return @{ id = $id }
}
function Suivi-Demande {
    $fil = @()
    if (Test-Path $fichierDiscussion) { try { $fil = @(([IO.File]::ReadAllText($fichierDiscussion, [Text.Encoding]::UTF8) | ConvertFrom-Json).messages | Select-Object -Last 30 | ForEach-Object { @{ role = $_.role; texte = [string]$_.content } }) } catch {} }
    $t = $script:travail
    if (-not $t) { return @{ travail = $null; fil = $fil } }
    $sortie = ''; try { $sortie = Sans-Couleurs ([IO.File]::ReadAllText($t.sortie, [Text.Encoding]::UTF8)) } catch {}
    if ($sortie.Length -gt 20000) { $sortie = $sortie.Substring($sortie.Length - 20000) }
    return @{ fil = $fil; travail = @{ id = $t.id; texte = $t.texte; fini = $t.proc.HasExited; secondes = [int]((Get-Date) - $t.debut).TotalSeconds; sortie = $sortie } }
}

function Repondre($ctx, [int]$code, [string]$type, [byte[]]$corps) {
    $r = $ctx.Response
    $r.StatusCode = $code; $r.ContentType = $type
    $r.Headers['Cache-Control'] = 'no-store'
    $r.ContentLength64 = $corps.Length
    try { $r.OutputStream.Write($corps, 0, $corps.Length) } catch {}
    try { $r.Close() } catch {}
}

$utf8 = New-Object Text.UTF8Encoding($false)
$derniereDemande = Get-Date; $demarrage = Get-Date
Mesurer
$prochaineMesure = (Get-Date).AddSeconds(2)
$attente = $ecoute.GetContextAsync()
while ($ecoute.IsListening) {
    if ($attente.Wait(200)) {
        $ctx = $attente.Result
        $attente = $ecoute.GetContextAsync()
        $chemin = $ctx.Request.Url.AbsolutePath
        # seulement depuis ce PC (protection contre les pages web malveillantes qui viseraient localhost)
        if ($ctx.Request.Headers['Host'] -notin "localhost:$Port", "127.0.0.1:$Port") { Repondre $ctx 403 'text/plain' $utf8.GetBytes('interdit'); continue }
        try { switch ($chemin) {
            '/' { Repondre $ctx 200 'text/html; charset=utf-8' ([IO.File]::ReadAllBytes("$ici\page.html")) }
            '/logo.svg' { Repondre $ctx 200 'image/svg+xml' ([IO.File]::ReadAllBytes("$racine\image\logo-oota.svg")) }
            # icônes dans le style du logo (20/11/2026) : seulement des noms simples (pas de « .. » possible)
            { $_ -match '^/icones/([a-z-]+)\.svg$' } {
                $fIcone = "$racine\image\icones\$([regex]::Match($chemin, '^/icones/([a-z-]+)\.svg$').Groups[1].Value).svg"
                if (Test-Path -LiteralPath $fIcone) { Repondre $ctx 200 'image/svg+xml' ([IO.File]::ReadAllBytes($fIcone)) } else { Repondre $ctx 404 'text/plain' $utf8.GetBytes('introuvable') }
            }
            '/etat' {
                $derniereDemande = Get-Date
                $tailles = if ($partage.tailles) { [string]$partage.tailles } else { 'null' }
                $json = '{"actuel":' + ($dernier | ConvertTo-Json -Depth 5 -Compress) +
                        ',"historique":' + (ConvertTo-Json -InputObject @($historique.ToArray()) -Depth 3 -Compress) +
                        ',"tailles":' + $tailles + '}'
                Repondre $ctx 200 'application/json; charset=utf-8' $utf8.GetBytes($json)
            }
            '/arreter' {
                # POST + en-tête spécial : une page web malveillante ne peut pas déclencher l'arrêt (elle ne peut pas envoyer cet en-tête)
                if ($ctx.Request.HttpMethod -ne 'POST' -or $ctx.Request.Headers['X-oOTA'] -ne 'tout-arreter') { Repondre $ctx 403 'text/plain' $utf8.GetBytes('interdit'); break }
                $essai = $ctx.Request.QueryString['essai'] -eq '1'
                $bilan = Tout-Arreter -Essai:$essai; if ($essai) { Repondre $ctx 200 'application/json; charset=utf-8' $utf8.GetBytes(($bilan | ConvertTo-Json -Depth 4 -Compress)); break }
                try { "$(Get-Date -Format 'dd/MM/yyyy HH:mm:ss') : bouton « Tout arrêter » -> $($bilan.goose) Goose, $($bilan.fenetres) fenêtre(s), $($bilan.scripts) script(s), $($bilan.sousProgrammes) sous-programme(s), modèles : $($bilan.modeles -join ', ')" | Add-Content -Path "$ici\arrets.log" -Encoding UTF8 } catch {}
                Mesurer
                Repondre $ctx 200 'application/json; charset=utf-8' $utf8.GetBytes(($bilan | ConvertTo-Json -Depth 4 -Compress))
            }
            '/ping' { Repondre $ctx 200 'application/json' $utf8.GetBytes((@{ silence = [int]((Get-Date) - $derniereDemande).TotalSeconds } | ConvertTo-Json -Compress)) }
            # --- Discussion avec oOTA dans le navigateur (idée n°25, 17/11/2026) ---
            '/discussion' {
                $derniereDemande = Get-Date
                # idée n°75 (21/11/2026) : l'accueil « Bonjour, mon capitaine. » suit le surnom du profil (aucun = « Bonjour. »)
                $pageD = [IO.File]::ReadAllText("$ici\discussion.html", [Text.Encoding]::UTF8)
                $surn = ''; try { if ([IO.File]::ReadAllText((Join-Path (Split-Path $ici) 'profil_utilisateur.md'), [Text.Encoding]::UTF8) -match '(?im)^\s*-?\s*surnom\s*:[^\r\n]*?«\s*([^»\r\n]{1,40}?)\s*»') { $surn = $Matches[1].Trim() } } catch {}
$surn = $surn -replace "'", [string][char]0x2019 -replace '[<>&"\\`$]', ''   # le surnom finit dans une chaîne JavaScript de discussion.html
                if ($surn -ne 'mon capitaine') { $pageD = $pageD.Replace('Bonjour, mon capitaine.', $(if ($surn) { "Bonjour, $surn." } else { 'Bonjour.' })) }
                Repondre $ctx 200 'text/html; charset=utf-8' ([Text.Encoding]::UTF8.GetBytes($pageD))
            }
            '/demande' {
                # même protection que « Tout arrêter » : POST + en-tête spécial (une page web malveillante ne peut pas l'envoyer)
                if ($ctx.Request.HttpMethod -ne 'POST' -or $ctx.Request.Headers['X-oOTA'] -ne 'discussion') { Repondre $ctx 403 'text/plain' $utf8.GetBytes('interdit'); break }
                $derniereDemande = Get-Date
                # corps limité (Lancer-Demande refuse déjà > 4 000 caractères, mais après avoir tout lu en mémoire)
                if ($ctx.Request.ContentLength64 -gt 64KB) { Repondre $ctx 413 'application/json; charset=utf-8' $utf8.GetBytes('{"erreur":"message trop long"}'); break }
                $corps = (New-Object IO.StreamReader($ctx.Request.InputStream, [Text.Encoding]::UTF8)).ReadToEnd()
                $texte = ''; try { $texte = [string]($corps | ConvertFrom-Json).texte } catch {}
                $r = Lancer-Demande $texte
                Repondre $ctx $(if ($r.erreur) { 409 } else { 200 }) 'application/json; charset=utf-8' $utf8.GetBytes(($r | ConvertTo-Json -Compress))
            }
            '/suivi' { $derniereDemande = Get-Date; Repondre $ctx 200 'application/json; charset=utf-8' $utf8.GetBytes((Suivi-Demande | ConvertTo-Json -Depth 4 -Compress)) }
            '/oublier' {
                if ($ctx.Request.HttpMethod -ne 'POST' -or $ctx.Request.Headers['X-oOTA'] -ne 'discussion') { Repondre $ctx 403 'text/plain' $utf8.GetBytes('interdit'); break }
                if ($script:travail -and -not $script:travail.proc.HasExited) { Repondre $ctx 409 'application/json' $utf8.GetBytes('{"erreur":"oOTA travaille encore"}'); break }
                Remove-Item $fichierDiscussion -ErrorAction SilentlyContinue
                Repondre $ctx 200 'application/json' $utf8.GetBytes('{"ok":true}')
            }
            default { Repondre $ctx 404 'text/plain' $utf8.GetBytes('introuvable') }
        } } catch {
            # une erreur ne doit jamais laisser la page en attente : on répond quand même (et on la note)
            try { ($_ | Out-String) + ($_.ScriptStackTrace) | Set-Content -Path "$env:TEMP\oota_tableau_erreur.txt" -Encoding UTF8 } catch {}
            Repondre $ctx 500 'text/plain; charset=utf-8' $utf8.GetBytes("erreur du tableau de bord : $($_.Exception.Message) (ligne $($_.InvocationInfo.ScriptLineNumber))")
        }
    }
    if ((Get-Date) -ge $prochaineMesure) { Mesurer; $prochaineMesure = (Get-Date).AddSeconds(2) }
    # fenêtre fermée depuis 60 s (plus aucune demande) -> le serveur s'arrête
    if (((Get-Date) - $derniereDemande).TotalSeconds -gt 60 -and ((Get-Date) - $demarrage).TotalSeconds -gt 90 -and -not ($script:travail -and -not $script:travail.proc.HasExited)) { break }
}
try { $ecoute.Stop() } catch {}
try { $calcul.Stop() } catch {}
