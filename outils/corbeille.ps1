# corbeille.ps1 : chargé au début de CHAQUE commande de Goose par le lanceur (%LOCALAPPDATA%\oOTA\shell\powershell.exe).
# 15/11/2026 (point 12) : « supprime les autres versions » -> Remove-Item de 5 fichiers, effacés pour de bon. Une erreur aurait été
# sans retour. Cette fonction Remove-Item passe AVANT la vraie commande (rm, del, rd, ri, erase y mènent aussi) : les fichiers et
# dossiers vont à la CORBEILLE (récupérables). Vraie suppression gardée pour : le registre et les autres lecteurs PowerShell (Env:,
# Variable:…), le dossier temporaire, et -Definitif.
# 1er essai (code DANS le lanceur .exe) : mis en quarantaine par Windows Defender. Ici le code est dans un script à part : le .exe
# change à peine. Installé par : copie dans %LOCALAPPDATA%\oOTA\shell\corbeille.ps1 (le lanceur ne le charge que s'il existe).
# Nuit du 15/11/2026 (points 32, 33 et 37 de IDEES_AMELIORATIONS.md) : en voulant installer le projet oOTA-v2, Goose a lancé les commandes
# du projet dans le dossier d'oOTA ELLE-MÊME, puis l'installeur d'oOTA (installer.ps1), qui arrête Ollama : oOTA a coupé son propre
# « cerveau » pendant 40 min. Ces commandes-là sont refusées avant de tourner, avec la raison, pour que Goose prenne une autre voie.
$cmdOota = [Environment]::CommandLine
$cmdSeule = if ($cmdOota -match "corbeille\.ps1';\s*(.*)$") { $Matches[1] } else { '' }
# 16/11/2026 : chaque commande de Goose héritait de l'environnement de Goose À SON DÉMARRAGE : une variable enregistrée pour
# l'utilisateur (ex. PHPRC) ou le PATH d'un logiciel qu'il venait d'installer restaient invisibles jusqu'à la session suivante.
# On relit ici les variables de l'utilisateur et le PATH (machine + utilisateur), comme le ferait une nouvelle fenêtre.
# (17/11 : placé en tête, pour que tout ce qui suit, dont le démarrage des serveurs, trouve les programmes.)
try {
    $envU = [Environment]::GetEnvironmentVariables('User')
    foreach ($k in $envU.Keys) { if ($k -notin 'Path', 'TEMP', 'TMP') { [Environment]::SetEnvironmentVariable($k, [string]$envU[$k], 'Process') } }
    $pathM = [Environment]::GetEnvironmentVariable('Path', 'Machine'); $pathU = [Environment]::GetEnvironmentVariable('Path', 'User')
    $neuf = @(($pathM, $pathU) -join ';' -split ';' | Where-Object { $_ } | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_) })
    $actuel = @($env:Path -split ';' | Where-Object { $_ })
    $env:Path = (@($actuel) + @($neuf | Where-Object { $_ -notin $actuel })) -join ';'   # on AJOUTE ce qui manque, sans rien retirer
} catch {}
if ($cmdSeule) {
    $refus = ''
    if ($cmdSeule -match '(?i)Assistant oOTA\\(installer|assistant|lancer|conseil|publier-github)\.ps1') { $refus = "ce script fait partie d'oOTA elle-même (son installation, son lancement) : le lancer depuis Goose arrête Ollama et casse oOTA. Pour un projet à installer, travaille dans le dossier de CE projet (donné par pc__inspecter_projet, ligne PROJET)." }
    # 20/11/2026 (22 h 08, « tu peux fermer la session ») : Stop-Process ollama était refusé, Goose a alors tapé « Stop-Service -Name ollama »,
    # qui passait. Arrêter Ollama de N'IMPORTE QUELLE façon (processus, service, net stop, sc.exe, désactivation) est refusé.
    elseif ($cmdSeule -match '(?i)(Stop-Process|\bkill\b|\bspps\b|taskkill|Stop-Service|\bspsv\b|Suspend-Service|Restart-Service|Set-Service|\bnet(\.exe)?\s+stop|\bsc\.exe\s+(stop|pause|config))[^;|]*\bollama|\bollama[^;]*\|\s*(Stop-Process|spps|kill|Stop-Service|spsv|Suspend-Service|Set-Service)\b') { $refus ="arrêter Ollama coupe oOTA elle-même (c'est son moteur d'IA). S'il faut le redémarrer, c'est oOTA qui le fait." }
    elseif ($cmdSeule -match '(?i)Assistant oOTA' -and $cmdSeule -match '(?i)\b(composer|npm|npx|yarn|pip|php\s+bin[\\/]console|symfony)\b') { $refus = "le dossier d'oOTA n'est pas un projet à installer. Travaille dans le dossier du projet (ligne PROJET de pc__inspecter_projet, par exemple C:\Users\<utilisateur>\Projets\NOM)." }
    # 15/11 (soir, installation d'oOTA-v2) : erreur de certificat de git -> « git config --global http.sslverify false » : la vérification
    # des sites (protection contre les faux serveurs) était coupée pour TOUT le PC. La vraie cause était le fichier de certificats de git.
    elseif ($cmdSeule -match '(?i)sslverify\s*(=\s*)?(false|0|no)\b|GIT_SSL_NO_VERIFY|-SkipCertificateCheck|ServerCertificateValidationCallback|\bcurl(\.exe)?\b[^;|]*\s(-k|--insecure)\b|strict-ssl\s*(=\s*)?false|NODE_TLS_REJECT_UNAUTHORIZED|--trusted-host|disable_tls|verify\s*=\s*False') {
        $refus = "couper la vérification des certificats rend le PC vulnérable (un faux site pourrait se faire passer pour le vrai). Sur ce PC, git vérifie avec les certificats de Windows (réglage http.sslBackend=schannel, déjà en place) ; si une erreur de certificat revient, lis-la et cherche sa cause sur Internet, sans couper la vérification."
    }
    # 15/11 (soir, installation d'oOTA-v2) : « New-Item composer.json -ItemType File -Force » a VIDÉ le composer.json du projet (0 octet) :
    # sur un fichier qui existe, -Force le remplace par un fichier vide. Sur un dossier, -Force ne supprime rien : permis.
    elseif ($cmdSeule -match '(?i)(^|[;|{(]\s*)(New-Item|ni)\s[^;|]*-Force') {
        # 28/11/2026 (essai en vrai) : Goose écrit les guillemets « \" » : le chemin lu gardait « \" » et IsPathRooted plantait
        # (« Caractères non conformes »), ce qui faisait échouer un New-Item juste. Les guillemets sont remis à l'endroit avant de lire.
        $partie = [regex]::Match(($cmdSeule -replace '\\"', '"'), '(?i)(?:^|[;|{(]\s*)(?:New-Item|ni)\s[^;|]*').Value
        $chemin = if ($partie -match '(?i)-(?:Path|LiteralPath)\s+(?:"([^"]+)"|''([^'']+)''|(\S+))') { "$($Matches[1])$($Matches[2])$($Matches[3])" } elseif ($partie -match '(?i)(?:New-Item|ni)\s+(?:"([^"]+)"|''([^'']+)''|([^\s-]\S*))') { "$($Matches[1])$($Matches[2])$($Matches[3])" } else { '' }
        if ($partie -match '(?i)-Name\s+(?:"([^"]+)"|''([^'']+)''|(\S+))') { $chemin = Join-Path $chemin "$($Matches[1])$($Matches[2])$($Matches[3])" }
        $dossierCmd = if ($cmdSeule -match '(?i)^\s*(?:Set-Location|cd)\s+(?:"([^"]+)"|''([^'']+)''|(\S+))\s*;') { "$($Matches[1])$($Matches[2])$($Matches[3])" } else { (Get-Location).Path }
        $chemin = $chemin.Trim('"', "'")
        # un chemin illisible ne doit jamais faire échouer la commande de Goose : ce contrôle est une protection, pas un passage obligé
        try { if ($chemin -and -not [IO.Path]::IsPathRooted($chemin)) { $chemin = Join-Path $dossierCmd $chemin } } catch { $chemin = '' }
        if ($chemin -and (Test-Path -LiteralPath $chemin -PathType Leaf)) {
            $taille = (Get-Item -LiteralPath $chemin).Length
            $refus = "« $chemin » existe déjà ($taille octets) : New-Item -Force le remplacerait par un fichier VIDE. Pour le lire : Get-Content. Pour changer son contenu : Set-Content (ou l'outil edit). Pour le créer seulement s'il manque : if (-not (Test-Path `"$chemin`")) { New-Item `"$chemin`" -ItemType File }."
        }
    }
    # 17/11/2026 : « ferme le navigateur ferfox » -> Goose a lancé « Stop-Process -Id 35640 -Force » sans avoir regardé quel programme
    # c'était (Firefox n'était même pas ouvert). Fermer de force un programme par son NUMÉRO : on regarde d'abord son nom. Refusé si
    # c'est un programme vital (Windows, Ollama, oOTA, Goose, le terminal) ou si son nom ne ressemble à aucun mot de la demande.
    if (-not $refus -and $cmdSeule -match '(?i)(Stop-Process|\bspps\b|\bkill\b)\s[^;|]*-Id\s+(\d+)|taskkill[^;|]*/pid\s+(\d+)') {
        $pidOota = [int]"$($Matches[2])$($Matches[3])"
        $procOota = Get-Process -Id $pidOota -ErrorAction SilentlyContinue
        if ($procOota) {
            $nomP = $procOota.ProcessName.ToLower()
            $vitaux = '^(system|idle|svchost|csrss|wininit|winlogon|services|lsass|smss|dwm|explorer|fontdrvhost|sihost|ctfmon|ollama.*|goose|claude|node|powershell|pwsh|windowsterminal|openconsole|conhost|cmd|python\d*)$'
            $mots = @(([regex]::Matches(([string]$env:OOTA_DEMANDE).ToLower(), '[a-zà-ÿ0-9]{3,}')) | ForEach-Object { $_.Value })
            function Proche([string]$a, [string]$b) {   # même mot à 3 fautes près (« ferfox » / « firefox ») ou l'un contient l'autre
                if ($a.Contains($b) -or $b.Contains($a)) { return $true }
                if ($a[0] -ne $b[0] -or [math]::Abs($a.Length - $b.Length) -gt 2) { return $false }
                # distance d'édition, ligne par ligne (deux tableaux simples)
                $avant = @(0..$b.Length)
                for ($i = 1; $i -le $a.Length; $i++) {
                    $ligne = @($i) + @(1..$b.Length | ForEach-Object { 0 })
                    for ($j = 1; $j -le $b.Length; $j++) {
                        $cout = if ($a[$i - 1] -eq $b[$j - 1]) { 0 } else { 1 }
                        $ligne[$j] = [math]::Min([math]::Min($avant[$j] + 1, $ligne[$j - 1] + 1), $avant[$j - 1] + $cout)
                    }
                    $avant = $ligne
                }
                return ($avant[$b.Length] -le 3)
            }
            if ($nomP -match $vitaux) { $refus = "le processus $pidOota est « $($procOota.ProcessName) », un programme dont Windows ou oOTA elle-même ont besoin : il ne se ferme pas de force. Vérifie d'abord le bon programme avec Get-Process -Name <nom>." }
            elseif ($env:OOTA_DEMANDE -and -not @($mots | Where-Object { Proche $_ $nomP }).Count) { $refus = "le processus $pidOota est « $($procOota.ProcessName) », qui ne correspond pas à la demande (« $(([string]$env:OOTA_DEMANDE).Trim()) »). Retrouve d'abord le bon programme avec Get-Process -Name <nom> (ou Get-Process | Where-Object MainWindowTitle -like '*<nom>*'), puis ferme-le par son nom." }
        }
    }
    # 03/12/2026 (8 h 36, l'utilisateur) : « sort-moi les informations de ces images » -> Goose a cherché un script qui n'existe pas, a listé
    # les .ps1 de tout le disque, puis a lancé C:\Users\<utilisateur>\Réactiver-WiFi.ps1, dont le nom ment : il fait « netsh wlan disconnect ».
    # Le Wi-Fi de l'utilisateur a été coupé. Rien ne gardait « lancer un script trouvé sur le disque » ni « couper le réseau ».
    # Pendant une tâche lancée par oOTA :
    #  1) un script ne se lance que s'il est un outil d'oOTA (outils\, fiches dans .agents\skills), s'il a été écrit pendant la tâche,
    #     ou si la demande le nomme : sinon personne ne sait ce qu'il fait ;
    #  2) couper le réseau (Wi-Fi, carte réseau, remise à zéro de la connexion) seulement si la demande parle du réseau. Ce contrôle
    #     lit aussi le contenu d'un script écrit pendant la tâche.
    if (-not $refus -and $env:OOTA_DEMANDE) {
        $demandeR = ([string]$env:OOTA_DEMANDE).ToLower()
        function Sans-Accents-Oota([string]$t) { (($t.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower()) -replace '[^a-z0-9]', '' }
        $reCoupeReseau = '(?i)\bnetsh(\.exe)?\s+(wlan\s+(disconnect|delete\s+profile|set\s+autoconfig[^;|\r\n]*enabled\s*=\s*no)|(interface|int)\s+(set\s+interface[^;|\r\n]*\bdisabled?\b|ip\s+reset|ipv4\s+reset)|winsock\s+reset)|\b(Disable|Restart)-NetAdapter\b|\bipconfig(\.exe)?\s+/release|\bSet-NetAdapter\b[^;|\r\n]*-AdminStatus\s+Down|\bDisable-NetAdapterBinding\b|\bRemove-NetIPAddress\b'
        $parleReseau = $demandeR -match '(?i)wi-?fi|r[eé]seau|internet|connexion|connect|ethernet|\bip\b|\bdns\b|netsh|carte r[eé]seau|hors ligne'
        $propreR = ($cmdSeule -replace '\\"', '"' -replace '"\s*$', '').Trim()
        if (-not $parleReseau -and $propreR -match $reCoupeReseau) {
            $refus = "cette commande coupe ou réinitialise le réseau (« $($Matches[0]) ») alors que la demande (« $(([string]$env:OOTA_DEMANDE).Trim()) ») ne parle pas du réseau : l'utilisateur perdrait sa connexion. Fais la demande sans toucher au réseau."
        }
        if (-not $refus) {
            $projetR = if ($env:OOTA_PROJET) { $env:OOTA_PROJET.TrimEnd('\') } else { '' }
            $surs = @((Join-Path $env:USERPROFILE '.agents\skills'), $(if ($projetR) { Join-Path $projetR 'outils' }), (Join-Path $env:LOCALAPPDATA 'oOTA')) | Where-Object { $_ }
            $debutR = $(try { [datetime]::Parse($env:OOTA_DEBUT_TACHE) } catch { $null })
            $reLance = '(?i)(-File\s+|&\s*|^\s*\.\s+|^\s*|\b(python\d*|py|cmd(\.exe)?\s+/[ck]|start|Start-Process(\s+-FilePath)?|wscript|cscript|call|bash)\s+)$'
            foreach ($segR in ($propreR -split '[;|\r\n]')) {
                foreach ($mR in [regex]::Matches($segR, '(?i)"([^"]+?\.(?:ps1|psm1|bat|cmd|vbs|py))"|''([^'']+?\.(?:ps1|psm1|bat|cmd|vbs|py))''|([^\s"''&]+?\.(?:ps1|psm1|bat|cmd|vbs|py))(?=\s|$)')) {
                    $avantR = $segR.Substring(0, $mR.Index)
                    if ($avantR -notmatch $reLance) { continue }   # lire, tester, chercher un script (Get-Content, Test-Path…) reste permis
                    $cheminR = "$($mR.Groups[1].Value)$($mR.Groups[2].Value)$($mR.Groups[3].Value)"
                    try { if (-not [IO.Path]::IsPathRooted($cheminR)) { $cheminR = Join-Path (Get-Location).Path $cheminR } } catch { continue }
                    if (-not (Test-Path -LiteralPath $cheminR -PathType Leaf)) { continue }   # un script absent ne fait rien
                    $itemR = Get-Item -LiteralPath $cheminR -Force
                    if (@($surs | Where-Object { $itemR.FullName.StartsWith($_ + '\', [StringComparison]::OrdinalIgnoreCase) }).Count -or ($itemR.FullName -match '(?i)\\Assistant oOTA\\outils\\')) { continue }
                    $ecritPendant = $debutR -and $itemR.CreationTime -ge $debutR.AddSeconds(-2)
                    $nomR = Sans-Accents-Oota $itemR.BaseName
                    $nomme = $nomR.Length -ge 4 -and (Sans-Accents-Oota $env:OOTA_DEMANDE).Contains($nomR)
                    if ($ecritPendant -or $nomme) {
                        $contenuR = $(try { [IO.File]::ReadAllText($itemR.FullName) } catch { '' })
                        if (-not $parleReseau -and $contenuR -match $reCoupeReseau) { $refus = "le script « $($itemR.FullName) » coupe ou réinitialise le réseau (« $($Matches[0]) ») alors que la demande ne parle pas du réseau : l'utilisateur perdrait sa connexion." ; break }
                        continue
                    }
                    $refus = "« $($itemR.FullName) » n'est pas un outil d'oOTA, n'a pas été écrit pendant cette tâche et la demande ne le nomme pas : on ne lance pas un script trouvé sur le disque, son nom ne dit pas ce qu'il fait vraiment. Si aucun outil ni aucune fiche ne fait la demande, dis-le simplement dans ta réponse au lieu de chercher d'autres scripts."
                    break
                }
                if ($refus) { break }
            }
        }
    }
    # 16/11/2026 (idée n°15) : journal de TOUTES les commandes de Goose + copie des fichiers AVANT qu'une commande les change.
    # Pourquoi : nuit du 15 au 16/11, il a fallu retrouver à la main ce que Goose avait changé (git config --global, 12 fichiers
    # du jeu du serpent mal rangés). Avec le journal on sait quoi défaire, avec la copie on remet l'ancien contenu
    # (outils\restaurer-fichier.ps1). Limite : les outils write / edit de Goose ne passent pas par ici (pas de copie pour eux).
    # dans un bloc & { } : ses variables ($f, $c…) ne doivent pas se mélanger à celles de la commande de Goose qui suit
    & { try {
        $copiesOota = @()
        $baseOota = Join-Path $env:LOCALAPPDATA 'oOTA\avant-goose'
        $jourOota = Join-Path $baseOota (Get-Date -Format 'yyyyMMdd')
        # « > fichier » compte, pas « 2>$null » ni « 2>&1 »
        $ecrit = '(?i)^\s*(&\s*)?(Set-Content|sc|Out-File|Add-Content|ac|Clear-Content|clc|Move-Item|mv|move|mi|Rename-Item|ren|rni|Copy-Item|cp|copy|cpi)\b|(^|[^\d])>{1,2}\s*[^\s$&]|WriteAll(Text|Bytes|Lines)|AppendAll(Text|Lines)'
        $ici = (Get-Location).Path
        $cibles = New-Object System.Collections.Generic.List[string]
        foreach ($seg in ($cmdSeule -split '[;|\r\n]')) {
            if ($seg -match '(?i)^\s*(?:Set-Location|cd|sl|Push-Location|pushd)\s+(?:"([^"]+)"|''([^'']+)''|(\S+))') {
                $d = "$($Matches[1])$($Matches[2])$($Matches[3])"; if (-not [IO.Path]::IsPathRooted($d)) { $d = Join-Path $ici $d }; if (Test-Path -LiteralPath $d -PathType Container) { $ici = $d }; continue
            }
            if ($seg -match '(?i)\bgit\b.*\bconfig\b.*--global') { $cibles.Add((Join-Path $env:USERPROFILE '.gitconfig')) }
            if ($seg -notmatch $ecrit) { continue }
            foreach ($m in [regex]::Matches($seg, '"([^"]+)"|''([^'']+)''|([^\s"''>(),]+)')) {
                $t = "$($m.Groups[1].Value)$($m.Groups[2].Value)$($m.Groups[3].Value)"
                if ($t.Length -lt 3 -or $t -match '^[-$@]' -or $t -match '[*?]') { continue }
                $plein = if ([IO.Path]::IsPathRooted($t)) { $t } else { Join-Path $ici $t }
                if (-not $cibles.Contains($plein)) { $cibles.Add($plein) }
            }
        }
        foreach ($c in $cibles) {
            if (-not (Test-Path -LiteralPath $c -PathType Leaf)) { continue }
            $f = Get-Item -LiteralPath $c -Force
            if ($f.Length -gt 50MB -or $f.FullName -like "$baseOota*") { continue }
            if (-not (Test-Path $jourOota)) {
                New-Item -ItemType Directory -Path $jourOota -Force | Out-Null
                # ménage : on garde 14 jours de copies
                Get-ChildItem $baseOota -Directory | Where-Object { $_.Name -match '^\d{8}$' -and $_.Name -lt (Get-Date).AddDays(-14).ToString('yyyyMMdd') } | ForEach-Object { Microsoft.PowerShell.Management\Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
            }
            $dest = Join-Path $jourOota ((Get-Date -Format 'HHmmss-fff') + '_' + $f.Name)
            Copy-Item -LiteralPath $f.FullName -Destination $dest -Force
            $copiesOota += [ordered]@{ fichier = $f.FullName; copie = $dest }
        }
    } catch {}
    try {
        $lisibleOota = ($cmdSeule -replace '\\"', '"' -replace '"\s*$', '').Trim()   # Goose échappe les guillemets (\") et le lanceur ferme par "
        $ligneOota = [ordered]@{ date = (Get-Date -Format 's'); dossier = (Get-Location).Path; commande = $lisibleOota; refuse = [bool]$refus; copies = @($copiesOota) } | ConvertTo-Json -Compress -Depth 4
        [IO.File]::AppendAllText((Join-Path $env:LOCALAPPDATA 'oOTA\commandes-goose.jsonl'), $ligneOota + "`n", (New-Object Text.UTF8Encoding $false))
    } catch {} } | Out-Null
    # [Environment]::Exit : un simple « exit » dans ce script chargé laissait la commande s'exécuter quand même (vérifié)
    if ($refus) { [Console]::Out.WriteLine("REFUSÉ par oOTA : $refus"); [Console]::Out.Flush(); [Environment]::Exit(1) }
    # 17/11/2026 (« active le point d'accès mobile », à la voix) : Goose lance « adb devices -l » ; adb démarre alors son serveur en
    # arrière-plan, qui HÉRITE de la sortie de la commande et la garde ouverte. Goose attend la fin de cette sortie pour toujours :
    # bloqué jusqu'au temps limite de 10 min, sans rien dire. Même piège pour tout programme qui lance un serveur à son 1er usage.
    # On démarre ce serveur AVANT, détaché (Start-Process : il n'hérite pas de la sortie) ; la commande de Goose le trouve déjà prêt.
    # Un nouveau programme de ce genre = une ligne de plus ici (nom du programme -> commande qui démarre son serveur).
    $serveursOota = [ordered]@{ 'adb' = 'start-server' }
    foreach ($progOota in $serveursOota.Keys) {
        if ($cmdSeule -notmatch "(?i)(^|[\s;|&(""'\\/.])$progOota(\.exe|\.bat)?(\s|$|""|'|;)") { continue }
        $exeOota = (Get-Command $progOota -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
        if (-not $exeOota) { continue }
        try { $pOota = Start-Process $exeOota -ArgumentList $serveursOota[$progOota] -WindowStyle Hidden -PassThru -ErrorAction Stop; [void]$pOota.WaitForExit(20000) } catch {}
    }
}
# 17/11/2026 : en rangeant des photos, Goose a supprimé le dossier d'origine, renommé les originaux et en a déplacé un sur le Bureau
# (essai de Claude, sur des images d'essai). L'utilisateur : « les fenêtres qui demandent de supprimer ou faire quelque chose s'affichent sur
# mon écran et ne partent pas tant que je n'ai pas appuyé ; tu les notes ; tu me donnes l'action que j'ai dit de faire qui l'a affichée ».
# Règle : supprimer, déplacer ou renommer un élément qui existait AVANT la tâche (OOTA_DEBUT_TACHE) -> fenêtre de permission, sauf si la
# demande nomme cet élément (ou son dossier) avec le verbe qui va avec. Ce que Goose a créé pendant sa tâche reste libre.
# Une seule fenêtre par commande et par action (« … et les autres éléments de cette commande »). Journal : %LOCALAPPDATA%\oOTA\permissions.jsonl
# (lisible avec outils\permissions.ps1). Sans écran (oOTA par SSH) : refusé, et Goose doit le demander dans la conversation.
$script:permisOota = @{}
function Avant-Tache-Oota($e) {
    if (-not $env:OOTA_DEBUT_TACHE) { return $false }   # hors d'une tâche de Goose lancée par oOTA : pas de fenêtre
    try { $debut = [datetime]::Parse($env:OOTA_DEBUT_TACHE) } catch { return $true }
    return $e.CreationTime -lt $debut.AddSeconds(-2)
}
function Demande-Cite-Oota($e, [string]$verbes) {
    $d = ([string]$env:OOTA_DEMANDE).ToLower()
    if ($d -notmatch $verbes) { return $false }
    $noms = @($e.FullName.ToLower()) + @(($e.FullName -split '\\' | Select-Object -Skip 1 | Select-Object -Last 3) | ForEach-Object { $_.ToLower() } | Where-Object { $_.Length -ge 4 -and $_ -notin 'users', 'desktop', 'documents', 'downloads', 'pictures', 'videos', 'music', 'projets', 'appdata', 'local', 'temp', "$env:USERNAME".ToLower() })
    return [bool](@($noms | Where-Object { $d.Contains($_) }).Count)
}
function Demander-Permission([string]$action, [string]$cible, [int]$nombre = 1) {
    $cle = $action
    if ($script:permisOota.ContainsKey($cle)) { return $script:permisOota[$cle] }
    $demande = ([string]$env:OOTA_DEMANDE).Trim()
    $id = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $commande = ($cmdSeule -replace '\\"', '"' -replace '"\s*$', '').Trim()
    $noter = { param($rep) try { $l = [ordered]@{ id = $id; date = (Get-Date -Format 's'); qui = 'Goose (oOTA)'; action = $action; cible = $cible; demande = $demande; commande = $commande; reponse = $rep } | ConvertTo-Json -Compress; [IO.File]::AppendAllText((Join-Path $env:LOCALAPPDATA 'oOTA\permissions.jsonl'), $l + "`n", (New-Object Text.UTF8Encoding $false)) } catch {} }
    & $noter 'en attente'
    if ($env:OOTA_PERMISSION_TEST) { $rep = $env:OOTA_PERMISSION_TEST }   # tests : réponse imposée, sans fenêtre
    elseif ($env:SSH_CONNECTION) { $rep = 'non (oOTA utilisée à distance : pas de fenêtre possible)' }
    else {
        if (-not ('OotaNs.Boite' -as [type])) { Add-Type -Namespace OotaNs -Name Boite -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int MessageBoxW(IntPtr h, string texte, string titre, uint type);' }
        $texte = "oOTA (Goose) veut $action :`n$cible`n`nTa demande à oOTA : « $demande »`n`nCommande : $(if ($commande.Length -gt 300) { $commande.Substring(0, 300) + '…' } else { $commande })`n`nOui = autoriser    Non = refuser"
        # Oui/Non + avertissement + modale système + premier plan + toujours au-dessus ; pas de délai : elle reste jusqu'au clic
        $r = [OotaNs.Boite]::MessageBoxW([IntPtr]::Zero, $texte, "oOTA demande ta permission ($(Get-Date -Format 'HH:mm'))", [uint32](0x4 -bor 0x30 -bor 0x1000 -bor 0x10000 -bor 0x40000))
        $rep = if ($r -eq 6) { 'oui' } else { 'non' }
    }
    & $noter $rep
    $script:permisOota[$cle] = ($rep -eq 'oui')
    return $script:permisOota[$cle]
}
function Verifier-Permission-Oota($e, [string]$action, [string]$verbes) {
    # $true = on peut continuer ; $false = refusé (le message est écrit pour Goose)
    if (-not $env:OOTA_DEMANDE -or -not (Avant-Tache-Oota $e) -or (Demande-Cite-Oota $e $verbes)) { return $true }
    if (Demander-Permission $action "$($e.FullName)  (et les autres éléments de cette même commande)") { return $true }
    [Console]::Out.WriteLine("REFUSÉ par l'utilisateur : il n'a pas autorisé à $action « $($e.FullName) » (ça existait avant ta tâche et sa demande ne le demande pas). Ne réessaie pas autrement : fais la demande sans y toucher, ou demande-lui dans ta réponse.")
    return $false
}
$verbesSupprimer = 'supprim|efface|enl[eè]v|retir|vide[rsz]?\b|nettoi|jette|poubelle|corbeille|d[eé]sinstall'
$verbesDeplacer = 'd[eé]plac|bouge|renomm|transf[eè]r|mets? .{0,40}\bdans\b|range'
function Move-Item {
    [CmdletBinding(SupportsShouldProcess = $true, DefaultParameterSetName = 'P')]
    param(
        [Parameter(ParameterSetName = 'P', Position = 0, ValueFromPipeline = $true)][string[]]$Path,
        [Parameter(ParameterSetName = 'L', ValueFromPipelineByPropertyName = $true)][Alias('PSPath', 'LP')][string[]]$LiteralPath,
        [Parameter(Position = 1)][string]$Destination, [string]$Filter, [string[]]$Include, [string[]]$Exclude, [switch]$Force, [switch]$PassThru
    )
    process {
        $elems = @(if ($LiteralPath) { Get-Item -LiteralPath $LiteralPath -Force } else { Get-Item -Path $Path -Filter $Filter -Include $Include -Exclude $Exclude -Force })
        foreach ($e in $elems) {
            if (-not (Verifier-Permission-Oota $e 'déplacer' $verbesDeplacer)) { continue }
            if ($Destination) { Microsoft.PowerShell.Management\Move-Item -LiteralPath $e.PSPath -Destination $Destination -Force:$Force -PassThru:$PassThru }
            else { Microsoft.PowerShell.Management\Move-Item -LiteralPath $e.PSPath -Force:$Force -PassThru:$PassThru }
        }
    }
}
function Rename-Item {
    [CmdletBinding(SupportsShouldProcess = $true, DefaultParameterSetName = 'P')]
    param(
        [Parameter(ParameterSetName = 'P', Position = 0, ValueFromPipeline = $true)][string]$Path,
        [Parameter(ParameterSetName = 'L', ValueFromPipelineByPropertyName = $true)][Alias('PSPath', 'LP')][string]$LiteralPath,
        [Parameter(Position = 1, Mandatory = $true, ValueFromPipelineByPropertyName = $true)][string]$NewName, [switch]$Force, [switch]$PassThru
    )
    process {
        $e = if ($LiteralPath) { Get-Item -LiteralPath $LiteralPath -Force } else { Get-Item -Path $Path -Force }
        if (-not $e) { return }
        if (-not (Verifier-Permission-Oota $e 'renommer' $verbesDeplacer)) { return }
        Microsoft.PowerShell.Management\Rename-Item -LiteralPath $e.PSPath -NewName $NewName -Force:$Force -PassThru:$PassThru
    }
}
function Remove-Item {
    [CmdletBinding(SupportsShouldProcess = $true, DefaultParameterSetName = 'P')]
    param(
        [Parameter(ParameterSetName = 'P', Position = 0, ValueFromPipeline = $true)][string[]]$Path,
        [Parameter(ParameterSetName = 'L', ValueFromPipelineByPropertyName = $true)][Alias('PSPath', 'LP')][string[]]$LiteralPath,
        [string]$Filter, [string[]]$Include, [string[]]$Exclude, [switch]$Recurse, [switch]$Force, [switch]$Definitif
    )
    begin { Add-Type -AssemblyName Microsoft.VisualBasic }
    process {
        $vrai = 'Microsoft.PowerShell.Management\Remove-Item'
        $elems = @(if ($LiteralPath) { Get-Item -LiteralPath $LiteralPath -Force } else { Get-Item -Path $Path -Filter $Filter -Include $Include -Exclude $Exclude -Force })
        foreach ($e in $elems) {
            # 17/11 : même le dossier temporaire passe par la permission (le dossier de photos à ranger y a été effacé pour de bon)
            if ($e.PSProvider.Name -eq 'FileSystem' -and -not (Verifier-Permission-Oota $e 'supprimer' $verbesSupprimer)) { continue }
            if ($Definitif -or $e.PSProvider.Name -ne 'FileSystem' -or $e.FullName -like ($env:TEMP + '*')) {
                & $vrai -LiteralPath $e.PSPath -Recurse:$Recurse -Force:$Force -Confirm:$false
                continue
            }
            if ($PSCmdlet.ShouldProcess($e.FullName, 'Mettre à la corbeille')) {
                if ($e.PSIsContainer) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($e.FullName, 'OnlyErrorDialogs', 'SendToRecycleBin') }
                else { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($e.FullName, 'OnlyErrorDialogs', 'SendToRecycleBin') }
                "(mis à la corbeille, récupérable : $($e.FullName))"
            }
        }
    }
}
# 20/11/2026 (22 h 08) : pour « ferme la session », Goose a arrêté un service Windows (Stop-Service) sans rien demander. Arrêter,
# suspendre ou désactiver un service touche au système (consigne du 20/11 : couper un service reste un diagnostic, oOTA signale et
# l'utilisateur décide). Même fenêtre de permission que pour supprimer, sauf si la demande nomme ce service avec un verbe d'arrêt.
$reServiceOota = '(?i)(^|[;|{(&]\s*)(Stop-Service|spsv|Suspend-Service)\b|\bSet-Service\b[^;|]*-(StartupType\s+[''"]?Disabled|Status\s+[''"]?(Stopped|Paused))|\bnet(\.exe)?\s+stop\b|\bsc\.exe\s+(stop|pause|config\b[^;|]*start\s*=\s*disabled)|\bStop-Service\b'
if ($cmdSeule -and $env:OOTA_DEMANDE -and $cmdSeule -match $reServiceOota) {
    $propreS = ($cmdSeule -replace '\\"', '"' -replace '"\s*$', '').Trim()
    $nomS = if ($propreS -match '(?i)-(?:Name|DisplayName)\s+(?:"([^"]+)"|''([^'']+)''|([^\s;|]+))') { "$($Matches[1])$($Matches[2])$($Matches[3])" }
            elseif ($propreS -match '(?i)(?:Stop-Service|spsv|Suspend-Service|Set-Service|net(?:\.exe)?\s+stop|sc\.exe\s+(?:stop|pause|config))\s+(?:"([^"]+)"|''([^'']+)''|([^\s;|-][^\s;|]*))') { "$($Matches[1])$($Matches[2])$($Matches[3])" } else { '' }
    $dS = ([string]$env:OOTA_DEMANDE).ToLower()
    $citeS = $nomS -and $nomS.Length -ge 3 -and $dS -match "(arr[eê]t|coupe|d[eé]sactiv|stop|suspend)" -and $dS.Contains($nomS.ToLower())
    if (-not $citeS -and -not (Demander-Permission 'arrêter ou désactiver un service Windows' "$(if ($nomS) { $nomS } else { 'service' })  (commande : $propreS)")) {
        [Console]::Out.WriteLine("REFUSÉ par l'utilisateur : il n'a pas autorisé à arrêter ou désactiver ce service. Un service se signale, il ne se coupe pas sans son accord : dis-lui dans ta réponse lequel et pourquoi, et fais le reste de la demande sans y toucher.")
        [Console]::Out.Flush(); [Environment]::Exit(1)
    }
}
# 17/11/2026 : la même permission pour « cmd /c del | rd | move | ren » (ces commandes ne passent pas par les fonctions ci-dessus)
if ($cmdSeule -and $env:OOTA_DEMANDE -and $cmdSeule -match '(?i)\bcmd(\.exe)?(\s+/[a-z](:\w+)?)*\s+/[ck]\b.*\b(del|erase|rd|rmdir|move|ren|rename)\b|\bIO\.(File|Directory)\]::(Delete|Move)\(|\.Delete\(|\brobocopy\b[^;|]*\s/(MIR|PURGE|MOVE)\b|(^|[;|{(&]\s*)Clear-Content\b') {
    if (-not (Demander-Permission 'lancer une commande qui supprime, déplace, renomme ou vide' (($cmdSeule -replace '\\"', '"').Trim()))) {
        [Console]::Out.WriteLine("REFUSÉ par l'utilisateur : il n'a pas autorisé cette commande (suppression / déplacement). Fais la demande sans elle, ou demande-lui dans ta réponse.")
        [Console]::Out.Flush(); [Environment]::Exit(1)
    }
}
# Après les fonctions et contrôles ci-dessus : exécutée plus tôt, la commande intérieure les contournait (08/12/2026).
if ($cmdSeule) {
    # 16/11/2026 (idée n°47) : Goose écrit souvent  powershell -Command "…$x…"  alors qu'il est DÉJÀ dans PowerShell. Le PowerShell
    # extérieur remplace $x par du vide AVANT de lancer l'autre (« if() », « .SizeRemaining ») : 122 commandes sur 123 en erreur
    # dans 19 sessions, d'où les boucles du test « disque ». Ici on a encore le texte intact : on lance la commande intérieure
    # telle quelle, et on dit à Goose comment l'écrire la prochaine fois.
    $propreOota = ($cmdSeule -replace '\\"', '"' -replace '"\s*$', '').Trim()
    $interieure = if ($propreOota -match '(?is)^powershell(?:\.exe)?(?:\s+-(?:NoProfile|NonInteractive|NoLogo|(?:ExecutionPolicy|ep)\s+\w+))*\s+-(?:c|Command)\s+"(.*)"$') { $Matches[1] } else { '' }
    if ($interieure -and $interieure -match '(?<!`)\$\w' -and $interieure -notmatch '(?<!`)"') {
        [Console]::Out.WriteLine("(oOTA : tu es déjà dans PowerShell. « powershell -Command `"…`$…`" » vide les variables `$ avant de lancer la commande ; je l'ai lancée directement. La prochaine fois, écris la commande seule, sans « powershell -Command ».)")
        $codeOota = 0
        try { Invoke-Expression $interieure | Out-Default; if (-not $?) { $codeOota = 1 } } catch { [Console]::Error.WriteLine($_.ToString()); $codeOota = 1 }
        [Console]::Out.Flush(); [Environment]::Exit($codeOota)
    }
}
