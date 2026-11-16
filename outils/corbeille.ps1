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
if ($cmdSeule) {
    $refus = ''
    if ($cmdSeule -match '(?i)Assistant oOTA\\(installer|assistant|lancer|conseil|publier-github|espace-libre)\.ps1') { $refus = "ce script fait partie d'oOTA elle-même (son installation, son lancement) : le lancer depuis Goose arrête Ollama et casse oOTA. Pour un projet à installer, travaille dans le dossier de CE projet (donné par pc__inspecter_projet, ligne PROJET)." }
    elseif ($cmdSeule -match '(?i)(Stop-Process|\bkill\b|\bspps\b|taskkill)[^;|]*\bollama|\bollama[^;]*\|\s*(Stop-Process|spps|kill)\b') { $refus = "arrêter Ollama coupe oOTA elle-même (c'est son moteur d'IA). S'il faut le redémarrer, c'est oOTA qui le fait." }
    elseif ($cmdSeule -match '(?i)Assistant oOTA' -and $cmdSeule -match '(?i)\b(composer|npm|npx|yarn|pip|php\s+bin[\\/]console|symfony)\b') { $refus = "le dossier d'oOTA n'est pas un projet à installer. Travaille dans le dossier du projet (ligne PROJET de pc__inspecter_projet, par exemple C:\Users\<utilisateur>\Projets\NOM)." }
    # 15/11 (soir, installation d'oOTA-v2) : erreur de certificat de git -> « git config --global http.sslverify false » : la vérification
    # des sites (protection contre les faux serveurs) était coupée pour TOUT le PC. La vraie cause était le fichier de certificats de git.
    elseif ($cmdSeule -match '(?i)sslverify\s*(=\s*)?(false|0|no)\b|GIT_SSL_NO_VERIFY|-SkipCertificateCheck|ServerCertificateValidationCallback|\bcurl(\.exe)?\b[^;|]*\s(-k|--insecure)\b|strict-ssl\s*(=\s*)?false|NODE_TLS_REJECT_UNAUTHORIZED|--trusted-host|disable_tls|verify\s*=\s*False') {
        $refus = "couper la vérification des certificats rend le PC vulnérable (un faux site pourrait se faire passer pour le vrai). Sur ce PC, git vérifie avec les certificats de Windows (réglage http.sslBackend=schannel, déjà en place) ; si une erreur de certificat revient, lis-la et cherche sa cause sur Internet, sans couper la vérification."
    }
    # 15/11 (soir, installation d'oOTA-v2) : « New-Item composer.json -ItemType File -Force » a VIDÉ le composer.json du projet (0 octet) :
    # sur un fichier qui existe, -Force le remplace par un fichier vide. Sur un dossier, -Force ne supprime rien : permis.
    elseif ($cmdSeule -match '(?i)(^|[;|{(]\s*)(New-Item|ni)\s[^;|]*-Force') {
        $partie = [regex]::Match($cmdSeule, '(?i)(?:^|[;|{(]\s*)(?:New-Item|ni)\s[^;|]*').Value
        $chemin = if ($partie -match '(?i)-(?:Path|LiteralPath)\s+(?:"([^"]+)"|''([^'']+)''|(\S+))') { "$($Matches[1])$($Matches[2])$($Matches[3])" } elseif ($partie -match '(?i)(?:New-Item|ni)\s+(?:"([^"]+)"|''([^'']+)''|([^\s-]\S*))') { "$($Matches[1])$($Matches[2])$($Matches[3])" } else { '' }
        if ($partie -match '(?i)-Name\s+(?:"([^"]+)"|''([^'']+)''|(\S+))') { $chemin = Join-Path $chemin "$($Matches[1])$($Matches[2])$($Matches[3])" }
        $dossierCmd = if ($cmdSeule -match '(?i)^\s*(?:Set-Location|cd)\s+(?:"([^"]+)"|''([^'']+)''|(\S+))\s*;') { "$($Matches[1])$($Matches[2])$($Matches[3])" } else { (Get-Location).Path }
        if ($chemin -and -not [IO.Path]::IsPathRooted($chemin)) { $chemin = Join-Path $dossierCmd $chemin }
        if ($chemin -and (Test-Path -LiteralPath $chemin -PathType Leaf)) {
            $taille = (Get-Item -LiteralPath $chemin).Length
            $refus = "« $chemin » existe déjà ($taille octets) : New-Item -Force le remplacerait par un fichier VIDE. Pour le lire : Get-Content. Pour changer son contenu : Set-Content (ou l'outil edit). Pour le créer seulement s'il manque : if (-not (Test-Path `"$chemin`")) { New-Item `"$chemin`" -ItemType File }."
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
# 16/11/2026 : chaque commande de Goose héritait de l'environnement de Goose À SON DÉMARRAGE : une variable enregistrée pour
# l'utilisateur (ex. PHPRC) ou le PATH d'un logiciel qu'il venait d'installer restaient invisibles jusqu'à la session suivante.
# On relit ici les variables de l'utilisateur et le PATH (machine + utilisateur), comme le ferait une nouvelle fenêtre.
try {
    $envU = [Environment]::GetEnvironmentVariables('User')
    foreach ($k in $envU.Keys) { if ($k -notin 'Path', 'TEMP', 'TMP') { [Environment]::SetEnvironmentVariable($k, [string]$envU[$k], 'Process') } }
    $pathM = [Environment]::GetEnvironmentVariable('Path', 'Machine'); $pathU = [Environment]::GetEnvironmentVariable('Path', 'User')
    $neuf = @(($pathM, $pathU) -join ';' -split ';' | Where-Object { $_ } | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_) })
    $actuel = @($env:Path -split ';' | Where-Object { $_ })
    $env:Path = (@($actuel) + @($neuf | Where-Object { $_ -notin $actuel })) -join ';'   # on AJOUTE ce qui manque, sans rien retirer
} catch {}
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
