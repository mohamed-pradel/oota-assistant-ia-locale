# Lance un programme qui doit RESTER allumé (serveur de base de données, serveur web php -S, node, python…) et dit s'il tourne.
# Pourquoi (15/11/2026, installation d'oOTA-v2) : Goose a raté 7 fois « Start-Process powershell -ArgumentList '…C:\Program Files\…' »
# (guillemets imbriqués : « paramètre positionnel C:\Program »), puis a cru le serveur lancé sans le vérifier. Ici le programme et
# ses arguments sont donnés à part, le programme est détaché de Goose (il survit à la fin de la session), et le script VÉRIFIE :
# toujours en marche ? quel port écoute ? sinon, les dernières lignes de sa sortie.
# Usage : lancer-en-fond.ps1 -Programme "C:\…\mariadbd.exe" -Arguments "--console --port=3307" [-Dossier "C:\…"] [-Attendre 8]
param([Parameter(Mandatory)][string]$Programme, [string]$Arguments = '', [string]$Dossier = '', [int]$Attendre = 8)

$ErrorActionPreference = 'Continue'
$Programme = $Programme.Trim().Trim('"')
# un nom seul (php, node, python) : on prend celui du PATH
if (-not (Test-Path $Programme -PathType Leaf)) {
    $c = Get-Command $Programme -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { $Programme = $c.Source } else { Write-Output "ERREUR : programme introuvable : $Programme (donne son chemin complet, ou trouve-le avec pc__localiser)"; exit 1 }
}
if ($Programme -match '\\Assistant oOTA\\' -or $Programme -match '(?i)\\ollama') { Write-Output "REFUSÉ : ce programme fait partie d'oOTA elle-même (ou d'Ollama) : il ne se relance pas comme ça."; exit 1 }
# 08/12/2026 : cet outil ne passe pas par corbeille.ps1 : ni interpréteur de commandes, ni code en ligne, ni enchaînement
$exe = [IO.Path]::GetFileNameWithoutExtension($Programme)
if ($exe -match '^(cmd|powershell|pwsh|wscript|cscript|mshta|rundll32|regsvr32|reg|wmic|bash|wsl)$' -or ($exe -match '^(python\w*|node|php|ruby|perl)$' -and $Arguments -cmatch '(^|\s)(-c|-e|-r|-p|--eval|--print)(\s|=|$)') -or $Arguments -match '[&|<>^\r\n]') {
    Write-Output "REFUSÉ : lancer_en_fond sert à démarrer un serveur (php -S, node app.js, mariadbd…), pas une commande ni du code en ligne. Utilise l'outil shell."; exit 1
}
if (-not $Dossier) { $Dossier = Split-Path $Programme }
if (-not (Test-Path $Dossier -PathType Container)) { Write-Output "ERREUR : dossier de travail introuvable : $Dossier"; exit 1 }

# 15/11 (soir) : « --defaults-file=C:\Program Files\MariaDB 13.0\data\my.ini » sans guillemets : le programme reçoit « C:\Program »
# et ne trouve pas son fichier. Un chemin avec espaces (après = ou seul) est mis entre guillemets ici, et on le dit.
$note = ''
$corrige = [regex]::Replace($Arguments, '(?<=^|=|\s)(?<!")([A-Za-z]:\\[^"]*?\s[^"]*?)(?=\s+-{1,2}[A-Za-z]|$)', { param($m) $script:note = "(chemin avec espaces mis entre guillemets par l'outil : $($m.Value))"; '"' + $m.Value + '"' })
if ($corrige -ne $Arguments) { $Arguments = $corrige }
# 16/11 : 4 serveurs « php -S 127.0.0.1:8000 » tournaient en même temps (anciens réglages) : les tests de la page tombaient sur un vieux.
# Un port déjà écouté = on ne lance rien et on dit qui l'occupe.
$portDemande = if ($Arguments -match '(?:^|\s)(?:[\w.\-]+|\[[^\]]+\]):(\d{2,5})(?=\s|$)') { [int]$Matches[1] } elseif ($Arguments -match '(?i)--port[= ](\d{2,5})\b') { [int]$Matches[1] } else { 0 }
if ($portDemande) {
    $occupant = @(Get-NetTCPConnection -State Listen -LocalPort $portDemande -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique)
    if ($occupant) {
        Write-Output "PAS LANCÉ : le port $portDemande est déjà utilisé :"
        foreach ($o in $occupant) { $pr = Get-CimInstance Win32_Process -Filter "ProcessId = $o" -ErrorAction SilentlyContinue; Write-Output "  PID $o : $(([string]$pr.CommandLine -replace '\s+', ' ').Trim())" }
        Write-Output "Si c'est un ancien lancement (anciens réglages), arrête-le d'abord (Stop-Process -Id <PID>), puis relance. Sinon, choisis un autre port."
        exit 1
    }
}
$journaux = Join-Path $env:LOCALAPPDATA 'oOTA\en-fond'
New-Item -ItemType Directory -Force $journaux | Out-Null
$nom = [IO.Path]::GetFileNameWithoutExtension($Programme)
$log = Join-Path $journaux ("$nom-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')

# cmd.exe redirige la sortie dans le journal ; WMI (Win32_Process.Create) détache le programme de Goose
$ligne = "cmd.exe /s /c `"`"$Programme`" $Arguments > `"$log`" 2>&1`""
# 16/11 (matin) : la fenêtre noire du serveur était VISIBLE ; fermée (ou un Ctrl+C dedans), le site s'arrêtait (« ^C » dans son journal).
# Fenêtre cachée (ShowWindow = 0) : rien à fermer par erreur ; on l'arrête avec Stop-Process -Id <PID>.
$demarrage = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 }
$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $ligne; CurrentDirectory = $Dossier; ProcessStartupInformation = $demarrage }
if ($r.ReturnValue -ne 0) { Write-Output "ERREUR : Windows n'a pas pu lancer le programme (code $($r.ReturnValue))."; exit 1 }
$pidCmd = $r.ProcessId

Start-Sleep -Seconds ([math]::Max(2, [math]::Min($Attendre, 60)))
$enfant = Get-CimInstance Win32_Process -Filter "ParentProcessId = $pidCmd" -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'conhost.exe' } | Select-Object -First 1
$sortie = if (Test-Path $log) { @(Get-Content $log -Tail 15 -ErrorAction SilentlyContinue) } else { @() }

Write-Output "PROGRAMME : $Programme $Arguments"
if ($script:note) { Write-Output $script:note }
Write-Output "DOSSIER DE TRAVAIL : $Dossier"
Write-Output "JOURNAL (sa sortie) : $log"
if ($enfant) {
    $ports = @(Get-NetTCPConnection -State Listen -OwningProcess $enfant.ProcessId -ErrorAction SilentlyContinue | Select-Object -ExpandProperty LocalPort -Unique)
    Write-Output "ÉTAT : EN MARCHE (PID $($enfant.ProcessId)) après $Attendre s"
    Write-Output "PORTS ÉCOUTÉS : $(if ($ports) { $ports -join ', ' } else { "aucun pour l'instant (un serveur peut mettre quelques secondes : revérifie avec Get-NetTCPConnection -State Listen -LocalPort <port>)" })"
    Write-Output "POUR L'ARRÊTER : Stop-Process -Id $($enfant.ProcessId)"
} else {
    Write-Output "ÉTAT : ARRÊTÉ (le programme s'est fermé dans les $Attendre s : il n'est PAS lancé)"
    Write-Output "Lis la raison dans sa sortie ci-dessous. Si elle est vide, le programme écrit peut-être son journal ailleurs (souvent un fichier .err ou .log dans son dossier de données) ou a une option pour écrire dans la console (cherche-la dans son aide : <programme> --help)."
}
if ($sortie) { Write-Output "DERNIÈRES LIGNES DE SA SORTIE :"; $sortie | ForEach-Object { "  $_" } }
