# installer.ps1 : installe oOTA (assistant IA 100 % local) sur un PC Windows 10 / 11.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\installer.ps1            installation standard (~20 Go de modèles)
#   ... -File .\installer.ps1 -AvecEquipe                                            + les experts 14B (~40 Go de plus, long)
#   ... -File .\installer.ps1 -Essai                                                 n'installe RIEN : montre ce qui serait fait
#
# Options : -SansModeles (ne télécharge pas les modèles)  -SansAndroid (pas d'adb)  -AvecIndex (indexe tout de suite les documents)
#           -MiseAJour (lancé par outils\mettre-a-jour.ps1 après la copie d'une nouvelle version : pas de message de fin)
# Pas besoin d'administrateur. Tout s'installe dans le profil de l'utilisateur.
# Le script peut être relancé sans risque : ce qui est déjà installé est gardé, Ollama n'est relancé que si un réglage change.
# Le plus simple pour une autre personne : Installer-oOTA.cmd (télécharge le projet depuis GitHub puis lance ce script).
param([switch]$Essai, [switch]$AvecEquipe, [switch]$SansModeles, [switch]$SansAndroid, [switch]$AvecIndex, [switch]$MiseAJour)
# 15/11/2026 (nuit) : lancé par Goose pendant l'installation d'un AUTRE projet, ce script a arrêté Ollama : oOTA n'a plus répondu
# pendant 40 min. Il refuse de tourner sous Goose (variable posée par assistant.ps1 pendant chaque travail de Goose).
if ($env:OOTA_DANS_GOOSE -eq '1') { Write-Output "REFUSÉ : installer.ps1 est l'installeur d'oOTA elle-même ; il arrête Ollama. Il ne se lance pas depuis Goose. Pour installer un projet, travaille dans le dossier de ce projet."; exit 1 }

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12   # PowerShell 5.1 : sinon les téléchargements échouent
$projet = $PSScriptRoot
$versionGoose = '1.58.0'
$versionOllama = '0.40.16'
# 20/11/2026 : + paraphrase-multilingual (carnet des commandes de Goose) et le 8B compressé (expert code, mode modification) :
# oOTA s'en servait mais une installation neuve ne les avait pas
$modelesBase = 'qwen3.5:4b', 'qwen3:8b', 'gemma4:e2b-it-qat', 'nomic-embed-text', 'paraphrase-multilingual', 'hf.co/unsloth/Qwen3-8B-GGUF:Q3_K_M'
# Modèles fabriqués sur ce PC à partir des précédents (nom -> Modelfile de reconstruction\, ou « copie:<modèle> »)
# qwen3.5:4b-32k = le modèle PRINCIPAL d'oOTA (assistant.ps1, $modeleRapide) : sans lui, oOTA ne répond pas
# qwen3:8b-q3 = le 8B compressé : depuis le 23/11/2026, le modèle des réponses courantes d'assistant.ps1 ($modele8b), et l'expert code en mode modification
# 27/11/2026 : cette ligne avait été collée à la fin du commentaire au-dessus : la liste n'existait plus et rien n'était fabriqué.
# qwen3.5-4b-libre(-32k) = le 4B passé par Heretic (« heretic:<Modelfile> » = Modelfile dans ..\heretic\modeles, à côté du GGUF) ;
# absent sur un PC sans ces fichiers : oOTA reprend alors qwen3.5:4b-32k tout seul.
$modelesFabriques = [ordered]@{ 'qwen3.5:4b-32k' = 'Modelfile-qwen3.5-4b-32k'; 'qwen3:8b-q3' = 'copie:hf.co/unsloth/Qwen3-8B-GGUF:Q3_K_M'
    'qwen3.5-4b-libre' = 'heretic:Modelfile-qwen3.5-4b-libre'; 'qwen3.5-4b-libre-32k' = 'heretic:Modelfile-qwen3.5-4b-libre-32k'
    # 02/12/2026 : le 8B libre (Qwen3-8B passé par Heretic, saidutta69/Qwen3-8B-heretic, recompressé en Q3_K_M comme qwen3:8b-q3)
    'qwen3-8b-libre' = 'heretic:Modelfile-qwen3-8b-libre' }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$bilan = New-Object System.Collections.ArrayList

function Titre($t) { Write-Host "`n=== $t ===" -ForegroundColor Cyan }
function Info($t) { Write-Host "  $t" }
function Ok($t) { Write-Host "  OK  $t" -ForegroundColor Green; [void]$bilan.Add("OK      $t") }
function Attention($t) { Write-Host "  !!  $t" -ForegroundColor Yellow; [void]$bilan.Add("A FAIRE $t") }
function Faire([string]$quoi, [scriptblock]$code) {
    if ($Essai) { Write-Host "  [essai] $quoi" -ForegroundColor DarkGray } else { Info $quoi; & $code }
}
function Ajouter-Path([string]$dossier) {
    if (($env:Path -split ';') -notcontains $dossier) { $env:Path += ";$dossier" }
    $p = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ((("$p") -split ';') -notcontains $dossier) {
        Faire "ajout au PATH : $dossier" { [Environment]::SetEnvironmentVariable('Path', ("$p;$dossier").TrimStart(';'), 'User') }
    }
}

# Remplace les chemins de l'auteur (« <utilisateur> » dans la copie GitHub) par ceux de ce PC
function Adapter-Chemins([string]$t) {
    $p = $projet; $u = $env:USERPROFILE
    $t = $t.Replace('C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA', $p)
    $t = $t.Replace('C:\\Users\\<utilisateur>\\Desktop\\All projects\\Assistant oOTA', $p.Replace('\', '\\'))
    if ($script:python) { $t = $t.Replace('C:\Python314\python.exe', $script:python) }
    $t = $t.Replace('C:\Users\<utilisateur>', $u).Replace('C:\\Users\\<utilisateur>', $u.Replace('\', '\\'))
    return $t.Replace('<utilisateur>', $env:USERNAME)
}

# Copie un fichier en adaptant les chemins, et en gardant le BOM s'il y en a un (PowerShell 5.1 en a besoin pour les accents)
function Copier-Adapte([string]$source, [string]$cible) {
    New-Item -ItemType Directory -Force (Split-Path $cible) | Out-Null
    $ext = [IO.Path]::GetExtension($source).ToLower()
    $final = $cible; $cible = "$final.copie-tmp"   # écriture atomique : on écrit à côté puis on renomme (une coupure ne laisse pas un réglage tronqué)
    try {
    if (@('.md', '.ps1', '.py', '.json', '.yaml', '.yml', '.txt', '.cs', '.js', '.html') -notcontains $ext -and (Split-Path $source -Leaf) -ne '.goosehints') {
        Copy-Item $source $cible -Force; Move-Item $cible $final -Force; return
    }
    $o = [IO.File]::ReadAllBytes($source)
    $bom = ($o.Length -ge 3 -and $o[0] -eq 0xEF -and $o[1] -eq 0xBB -and $o[2] -eq 0xBF)
    $debut = 0; if ($bom) { $debut = 3 }
    $t = Adapter-Chemins ([Text.Encoding]::UTF8.GetString($o, $debut, $o.Length - $debut))
    $sortie = $utf8.GetBytes($t)
    if ($bom) { $sortie = [byte[]](0xEF, 0xBB, 0xBF) + $sortie }
    [IO.File]::WriteAllBytes($cible, $sortie)
    Move-Item $cible $final -Force
    } finally { if (Test-Path -LiteralPath $cible) { Remove-Item -LiteralPath $cible -Force -ErrorAction SilentlyContinue } }   # reste d'une copie ratée, créé ici
}

function Telecharger([string]$url, [string]$fichier) {
    Info "téléchargement : $url"
    & curl.exe -L --fail --retry 3 -C - -o $fichier $url
    if ($LASTEXITCODE -ne 0) { throw "téléchargement impossible : $url" }
}

# 20/11/2026 : journal de l'installation (à envoyer si quelque chose rate chez quelqu'un d'autre)
if (-not $Essai) {
    $journalInstallation = Join-Path $env:LOCALAPPDATA 'oOTA\installation.log'
    New-Item -ItemType Directory -Force (Split-Path $journalInstallation) | Out-Null
    try { Start-Transcript -Path $journalInstallation -Append | Out-Null } catch {}
}
if ($Essai) {
    Write-Host "MODE ESSAI : rien n'est installé ni modifié. La configuration adaptée est écrite dans $env:TEMP\oota-installation-essai pour vérification." -ForegroundColor Yellow
}
Write-Host "Projet : $projet"

# --- 0. Vérifications ---------------------------------------------------------
# 20/11/2026 : contrôle du PC AVANT d'installer (demande de l'utilisateur : « oOTA peut-elle être installée sur n'importe quelle machine ? »).
# Ce qui rend oOTA impossible arrête tout de suite, avec la raison ; ce qui la rend lente ou incomplète est signalé et noté au bilan.
Titre '0. Vérifications du PC'
function Bloquer([string]$t) {
    Write-Host "  XX  $t" -ForegroundColor Red
    if ($Essai) { [void]$bilan.Add("BLOQUANT $t (en vrai, l'installation s'arrêterait ici)"); return }
    Write-Host "`nARRÊT : oOTA ne peut pas être installée sur ce PC. Rien n'a été installé." -ForegroundColor Red
    exit 1
}
$os = Get-CimInstance Win32_OperatingSystem
$build = [int]$os.BuildNumber
if (-not [Environment]::Is64BitOperatingSystem) { Bloquer "Windows 32 bits : oOTA a besoin de Windows 10 ou 11 en 64 bits" }
if ($build -lt 17763) { Bloquer "Windows trop ancien ($($os.Caption), version $build) : il faut Windows 10 version 1809 ou plus récente (Windows Update)" }
else { Ok "$($os.Caption) (version $build)" }
$archi = "$env:PROCESSOR_ARCHITECTURE $env:PROCESSOR_ARCHITEW6432"
if ($archi -match 'ARM') {
    if ($build -lt 22000) { Bloquer "processeur ARM sous Windows 10 : Goose et Ollama ne sont faits que pour Intel / AMD (Windows 11 sait les faire tourner, pas Windows 10)" }
    else { Attention "processeur ARM : Goose tournera en mode compatibilité, plus lent ; installation jamais testée sur ce type de PC" }
}
$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
if ($ram -lt 8) { Bloquer "seulement $ram Go de mémoire vive : il en faut au moins 8 (16 conseillés) pour faire tourner un modèle d'IA" }
elseif ($ram -lt 15) { Attention "$ram Go de mémoire vive : oOTA marchera avec son petit modèle, mais les réponses d'expert (modèle 8B) seront très lentes ou impossibles (16 Go conseillés)" }
else { Ok "$ram Go de mémoire vive" }
$libre = [math]::Round((Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free / 1GB)
$besoin = 25; if ($AvecEquipe) { $besoin = 70 }
if (-not $MiseAJour) {
    if ($libre -lt 10) { Bloquer "seulement $libre Go libres sur $env:SystemDrive : il en faut ~$besoin (libère de la place, puis relance)" }
    elseif ($libre -lt $besoin) { Attention "seulement $libre Go libres sur $env:SystemDrive (il en faut ~$besoin) : des modèles risquent de ne pas pouvoir être téléchargés" }
    else { Ok "$libre Go libres sur le disque" }
}
if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) { Bloquer "curl.exe absent (fourni avec Windows 10 1803 et plus récent) : mets Windows à jour" }
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
    $gpu = (& nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>$null | Select-Object -First 1)
    Ok "carte graphique : $gpu"
    if ($gpu -match ',\s*(\d+)\.\d+\s*$' -and [int]$Matches[1] -lt 570) { Attention "pilote NVIDIA trop ancien : il faut la version 570 ou plus récente (sinon tout tourne sur le processeur)" }
    if ($gpu -match ',\s*(\d+)\s*MiB' -and [int]$Matches[1] -lt 5000) { Attention "carte graphique de moins de 6 Go : une partie des modèles tournera sur le processeur (plus lent)" }
} else {
    $cartes = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    if ($cartes -match '(?i)\b(AMD|Radeon)\b') { Attention "carte AMD ($($cartes -join ', ')) : Ollama ne l'utilise que pour certaines Radeon récentes ; sinon tout tourne sur le processeur (beaucoup plus lent)" }
    else { Attention "aucune carte NVIDIA détectée ($($cartes -join ', ')) : tout marchera, mais sur le processeur (beaucoup plus lent : de 10 s à plus d'une minute par réponse)" }
}
$politique = Get-ExecutionPolicy -Scope MachinePolicy
if ($politique -in 'AllSigned', 'Restricted') { Bloquer "les scripts PowerShell sont interdits par l'administrateur de ce PC (stratégie « $politique ») : PC d'entreprise ou d'école ? Demande à l'administrateur" }
if ($env:USERPROFILE -match '[^\x20-\x7E]') { Attention "le dossier du compte Windows contient des accents ($env:USERPROFILE) : installation jamais testée dans ce cas" }

# Données locales (absentes du dépôt) : dossiers vides
foreach ($d in 'donnees', 'amelioration\donnees\conversations','amelioration\rapports', 'equipe\journaux', 'equipe\memoire', 'connaissances', 'conseil_logs') {
    if (-not (Test-Path (Join-Path $projet $d))) { Faire "création du dossier $d" { New-Item -ItemType Directory -Force (Join-Path $projet $d) | Out-Null } }
}
Faire 'débloquer les scripts téléchargés (Unblock-File)' { Get-ChildItem $projet -Recurse -File | Unblock-File }

# --- 1. Python -----------------------------------------------------------------
Titre '1. Python'
function Trouver-Python {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $p = (Get-Command python -ErrorAction SilentlyContinue | Where-Object { $_.Source -notmatch 'WindowsApps' } | Select-Object -First 1).Source
    if (-not $p) { $p = @(Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python3*\python.exe", 'C:\Python3*\python.exe' -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName)[0] }
    return $p
}
$versionPython = '3.14.4'
$script:python = Trouver-Python
if (-not $script:python) {
    Faire "installation de Python $versionPython" {
        # 20/11/2026 : winget manque sur certains Windows 10 (et dans le Bac à sable Windows) : l'installeur officiel de python.org prend le relais
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            & winget install -e --id Python.Python.3.14 --scope user --accept-package-agreements --accept-source-agreements
            $script:python = Trouver-Python
        }
        if (-not $script:python) {
            $f = Join-Path $env:TEMP "python-$versionPython-amd64.exe"
            Telecharger "https://www.python.org/ftp/python/$versionPython/python-$versionPython-amd64.exe" $f
            $sig = Get-AuthenticodeSignature $f
            if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Python Software Foundation') { throw "signature de Python non valide ($($sig.Status)) : installation annulée" }
            Ok 'signature Python Software Foundation valide'
            Start-Process $f -ArgumentList '/quiet', 'InstallAllUsers=0', 'PrependPath=1', 'Include_test=0', 'Include_launcher=0' -Wait
            $script:python = Trouver-Python
        }
    }
}
# Bibliothèques Python qu'oOTA utilise (20/11/2026 : avant, seulement pypdf ; la voix, les photos et les PDF scannés ne marchaient pas ailleurs)
$paquetsPython = [ordered]@{ 'pypdf' = 'lecture des PDF'; 'pymupdf' = 'PDF scannés'; 'pillow' = 'photos'; 'libzim' = 'Wikipédia hors ligne'
                             'numpy' = 'voix'; 'sounddevice' = 'micro et haut-parleur'; 'faster-whisper' = 'oreille (voix -> texte)'; 'piper-tts' = 'bouche (texte -> voix)' }
if ($script:python) {
    Ok "Python : $script:python"
    Faire "bibliothèques Python : $($paquetsPython.Keys -join ', ') (~300 Mo)" {
        & $script:python -m pip install --user --quiet --disable-pip-version-check @($paquetsPython.Keys)
        if ($LASTEXITCODE -eq 0) { Ok 'bibliothèques Python installées' }
        else {   # une par une, pour dire laquelle manque et à quoi elle sert
            foreach ($k in $paquetsPython.Keys) {
                & $script:python -m pip install --user --quiet --disable-pip-version-check $k
                if ($LASTEXITCODE -ne 0) { Attention "bibliothèque Python $k non installée : $($paquetsPython[$k]) ne marchera pas" }
            }
        }
    }
} elseif (-not $Essai) { Attention "Python introuvable : installe-le depuis https://www.python.org (coche « Add to PATH »), puis relance ce script. Sans lui : pas de voix, de mémoire, de recherche dans les documents" }

# Voix (F2, F3, F4) : les voix françaises de Piper (empreintes = fichiers officiels rhasspy/piper-voices) et l'oreille whisper « small ».
# 20/11/2026 : tom = voix d'homme, celle qu'oOTA utilise (demande de l'utilisateur) ; siwis (femme) reste en secours.
$dirVoix = Join-Path $env:LOCALAPPDATA 'oOTA\voix'
$fichiersVoix = [ordered]@{ 'fr_FR-tom-medium.onnx' = 'BF65074CCDEEEEAA832E75EDB1C0A513C01C9A972BDF085FF8A6E71EA234FD41'
                            'fr_FR-tom-medium.onnx.json' = '2F7F885AD5A0AAD802E3CC24E4F57239FEBDCB142B4876DE5D238094674361CC'
                            'fr_FR-siwis-medium.onnx' = 'B1D946FD68D0347155FA59BCE0A018924ABBEF3C1561181DB45CA463D83963EF'
                            'fr_FR-siwis-medium.onnx.json' = '3B3EFDBCDCAE930C40D8255527170EC5C87BF05E510B67F53D75FD028DF40F43' }
foreach ($n in $fichiersVoix.Keys) {
    $cible = Join-Path $dirVoix "piper\$n"
    if ((Test-Path $cible) -and (Get-FileHash $cible -Algorithm SHA256).Hash -eq $fichiersVoix[$n]) { Ok "voix : $n déjà présente"; continue }
    Faire "voix : téléchargement de $n (empreinte vérifiée)" {
        New-Item -ItemType Directory -Force (Split-Path $cible) | Out-Null
        try {
            $locuteur = ($n -split '-')[1]   # tom, siwis
            Telecharger "https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/$locuteur/medium/$n" "$cible.tmp"
            if ((Get-FileHash "$cible.tmp" -Algorithm SHA256).Hash -ne $fichiersVoix[$n]) { Remove-Item "$cible.tmp" -Force; Attention "voix : $n refusé (empreinte différente du fichier officiel)" }
            else { Move-Item "$cible.tmp" $cible -Force; Ok "voix : $n" }
        } catch { Attention "voix : $n non téléchargé ($($_.Exception.Message)) : oOTA ne pourra pas parler" }
    }
}
if ($script:python -and -not (Test-Path (Join-Path $dirVoix 'whisper\models--Systran--faster-whisper-small'))) {
    Faire 'oreille : modèle whisper « small » (~0,5 Go, une seule fois)' {
        # le dossier passe en argument (sys.argv), jamais collé dans le code Python : une apostrophe dans le nom du compte ne peut pas y injecter de code
        $code = "import sys; from faster_whisper import WhisperModel; WhisperModel('small', device='cpu', compute_type='int8', download_root=sys.argv[1])"
        # la barre de progression du téléchargement va sur la sortie d'erreur : avec « Stop », PowerShell 5.1 la prendrait pour une erreur
        $ErrorActionPreference = 'Continue'
        & $script:python -E -c $code (Join-Path $dirVoix 'whisper') 2>$null
        if ($LASTEXITCODE -eq 0) { Ok 'oreille (whisper small) prête' } else { Attention "modèle whisper non téléchargé : il le sera à la première utilisation du micro (F2)" }
    }
}

if (Get-Command node -ErrorAction SilentlyContinue) { Ok "Node.js : $(& node --version)" }
else { Attention "Node.js absent (facultatif : sert à tester les pages web créées par oOTA). winget install -e --id OpenJS.NodeJS.LTS" }

# --- 2. Goose ------------------------------------------------------------------
Titre "2. Goose $versionGoose"
$binGoose = Join-Path $env:USERPROFILE '.local\bin'
$goose = Join-Path $binGoose 'goose.exe'
if (Test-Path $goose) { Ok "Goose déjà installé : $(& $goose --version 2>$null)" }
else {
    Faire "téléchargement de Goose $versionGoose (empreinte SHA256 vérifiée)" {
        $d = Join-Path $env:TEMP 'oota_goose'; New-Item -ItemType Directory -Force $d | Out-Null
        $nom = 'goose-x86_64-pc-windows-msvc.zip'
        Telecharger "https://github.com/aaif-goose/goose/releases/download/v$versionGoose/$nom" "$d\goose.zip"
        $attendu = $null
        try {
            $rel = Invoke-RestMethod "https://api.github.com/repos/aaif-goose/goose/releases/tags/v$versionGoose" -TimeoutSec 30
            $attendu = ($rel.assets | Where-Object { $_.name -eq $nom }).digest -replace '^sha256:', ''
        } catch { }
        $reel = (Get-FileHash "$d\goose.zip" -Algorithm SHA256).Hash
        if ($attendu) {
            if ($reel -ne $attendu.ToUpper()) { throw "empreinte de Goose différente de celle publiée sur GitHub : fichier refusé" }
            Ok 'empreinte de Goose conforme'
        } else { Attention "empreinte de Goose non vérifiable automatiquement ($reel) : compare-la avec la page de la version sur GitHub" }
        Expand-Archive "$d\goose.zip" "$d\x" -Force
        New-Item -ItemType Directory -Force $binGoose | Out-Null
        Copy-Item (Get-ChildItem "$d\x" -Recurse -Filter goose.exe | Select-Object -First 1).FullName $goose -Force
        Ok "Goose installé dans $binGoose"
    }
}
Ajouter-Path $binGoose

# --- 3. Ollama -----------------------------------------------------------------
Titre "3. Ollama $versionOllama"
$dirOllama = Join-Path $env:LOCALAPPDATA 'Programs\Ollama'
$ollama = Join-Path $dirOllama 'ollama.exe'
if (Test-Path $ollama) { Ok "Ollama déjà installé : $(& $ollama --version 2>$null)" }
else {
    Faire "téléchargement d'Ollama $versionOllama (signature vérifiée)" {
        $f = Join-Path $env:TEMP 'OllamaSetup.exe'
        Telecharger "https://github.com/ollama/ollama/releases/download/v$versionOllama/OllamaSetup.exe" $f
        $sig = Get-AuthenticodeSignature $f
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Ollama') { throw "signature d'Ollama non valide ($($sig.Status)) : installation annulée" }
        Ok 'signature Ollama Inc. valide'
        # pas de -Wait : l'installeur lance Ollama à la fin et l'attente ne finirait jamais
        Start-Process $f -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART'
        for ($i = 0; $i -lt 120 -and -not (Test-Path $ollama); $i++) { Start-Sleep 2 }
        if (-not (Test-Path $ollama)) { throw "Ollama ne s'est pas installé (attendu : $ollama)" }
        Ok 'Ollama installé'
    }
}
Ajouter-Path $dirOllama

# --- 4. adb (téléphone Android) ---------------------------------------------------
if (-not $SansAndroid) {
    Titre '4. adb / fastboot (téléphone Android)'
    $pt = Join-Path $env:LOCALAPPDATA 'Android\platform-tools'
    if (Test-Path (Join-Path $pt 'adb.exe')) { Ok 'adb déjà installé' }
    else {
        Faire 'téléchargement des Platform Tools (Google)' {
            $z = Join-Path $env:TEMP 'platform-tools.zip'
            Telecharger 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' $z
            Expand-Archive $z (Join-Path $env:LOCALAPPDATA 'Android') -Force
            Ok 'adb installé'
        }
    }
    Ajouter-Path $pt
}

# --- 5. Lanceur PowerShell UTF-8 et variables d'environnement ----------------------
Titre "5. Lanceur UTF-8 et réglages d'Ollama"
$shell = Join-Path $env:LOCALAPPDATA 'oOTA\shell\powershell.exe'
# 20/11/2026 (mises à jour) : recompilé seulement si shell-utf8.cs a changé (empreinte notée à côté du lanceur)
$empreinteCs = (Get-FileHash (Join-Path $projet 'shell-utf8.cs') -Algorithm SHA256).Hash
$empreinteNotee = ''; try { $empreinteNotee = [IO.File]::ReadAllText("$shell.source-sha256").Trim() } catch {}
if ((Test-Path $shell) -and $empreinteNotee -eq $empreinteCs) { Ok "lanceur UTF-8 déjà à jour : $shell" }
else { Faire 'compilation du lanceur UTF-8 de Goose (shell-utf8.cs : sinon les accents deviennent « � »)' {
    New-Item -ItemType Directory -Force (Split-Path $shell) | Out-Null
    $ancienShell = $null
    if (Test-Path $shell) { $nomAncien = "powershell.exe.ancien-" + (Get-Date -Format 'HHmmss'); Rename-Item $shell $nomAncien -Force; $ancienShell = Join-Path (Split-Path $shell) $nomAncien }   # s'il est utilisé, on le renomme
    try { Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $projet 'shell-utf8.cs'))) -OutputAssembly $shell -OutputType ConsoleApplication }
    catch { if ($ancienShell -and -not (Test-Path $shell)) { Rename-Item $ancienShell 'powershell.exe' -Force }; throw }   # compilation ratée : l'ancien lanceur revient (sinon Goose n'avait plus de lanceur)
    # 15/11/2026 : corbeille.ps1 à côté du lanceur (Remove-Item -> corbeille) ; copie saine gardée pour qu'oOTA la remette
    # si Windows Defender met le lanceur en quarantaine (Verifier-Lanceur dans assistant.ps1)
    Copy-Item (Join-Path $projet 'outils\corbeille.ps1') (Join-Path (Split-Path $shell) 'corbeille.ps1') -Force
    Copy-Item $shell "$shell.sain" -Force
    [IO.File]::WriteAllText("$shell.source-sha256", $empreinteCs)
    Ok "lanceur : $shell (+ corbeille.ps1)"
} }
# corbeille.ps1 peut changer sans que le lanceur change : toujours recopiée
if (-not $Essai -and (Test-Path (Split-Path $shell))) { Copy-Item (Join-Path $projet 'outils\corbeille.ps1') (Join-Path (Split-Path $shell) 'corbeille.ps1') -Force }
$variables = [ordered]@{
    OLLAMA_CONTEXT_LENGTH = '16384'; OLLAMA_FLASH_ATTENTION = '1'; OLLAMA_KV_CACHE_TYPE = 'q8_0'; OLLAMA_KEEP_ALIVE = '15m'
    OLLAMA_MAX_LOADED_MODELS = '2'; LLAMA_ATTN_ROT_DISABLE = '1'; GOOSE_SHELL = $shell
}
$reglageChange = $false
foreach ($k in $variables.Keys) {
    if ([Environment]::GetEnvironmentVariable($k, 'User') -eq $variables[$k]) { Set-Item "Env:$k" $variables[$k]; continue }
    $reglageChange = $true
    Faire "variable $k = $($variables[$k])" { [Environment]::SetEnvironmentVariable($k, $variables[$k], 'User'); Set-Item "Env:$k" $variables[$k] }
}
$ollamaRepond = $false; try { Invoke-RestMethod 'http://localhost:11434/api/version' -TimeoutSec 2 | Out-Null; $ollamaRepond = $true } catch {}
if (-not $Essai -and -not $reglageChange -and $ollamaRepond) { Ok 'réglages d''Ollama déjà en place (Ollama non relancé)' }
elseif (-not $Essai) {
    # Ollama doit être relancé pour lire les nouvelles variables
    Get-Process 'ollama app', 'ollama' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 2
    $app = Join-Path $dirOllama 'ollama app.exe'
    if (Test-Path $app) { Start-Process $app } else { Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden }
    $pret = $false
    for ($i = 0; $i -lt 30 -and -not $pret; $i++) {
        try { Invoke-RestMethod 'http://localhost:11434/api/version' -TimeoutSec 2 | Out-Null; $pret = $true } catch { Start-Sleep 2 }
    }
    if ($pret) { Ok 'Ollama relancé avec les bons réglages' } else { Attention "Ollama ne répond pas : lance « Ollama » depuis le menu Démarrer" }
}

# --- 6. Configuration de Goose et fiches de procédure ------------------------------
Titre '6. Configuration de Goose et fiches'
$cfg = Join-Path $env:APPDATA 'Block\goose\config'
$fiches = Join-Path $env:USERPROFILE '.agents\skills'
if ($Essai) { $cfg = Join-Path $env:TEMP 'oota-installation-essai\goose-config'; $fiches = Join-Path $env:TEMP 'oota-installation-essai\skills' }
elseif (Test-Path (Join-Path $cfg 'config.yaml')) {
    $sauve = Join-Path $env:USERPROFILE ("GooseBackups\avant-installation-oota-" + (Get-Date -Format 'yyyyMMdd_HHmm'))
    New-Item -ItemType Directory -Force $sauve | Out-Null
    Copy-Item (Join-Path $cfg '*') $sauve -Recurse -Force
    Ok "ancienne configuration de Goose sauvegardée dans $sauve"
}
$src = Join-Path $projet 'reconstruction'
# 21/11/2026 : rappel.md manquait (oOTA en fait une copie pour chaque Goose : sans lui, Goose n'avait aucun rappel sur un autre PC)
foreach ($f in 'config.yaml', 'permission.yaml', '.goosehints', 'rappel.md') { Copier-Adapte (Join-Path $src "goose-config\$f") (Join-Path $cfg $f) }
# Idée n°75 (21/11/2026) : « mon capitaine » est le surnom de l'auteur seulement. Sans surnom dans le profil de CE PC
# (profil_utilisateur.md, ligne « - Surnom : … « X » »), Goose tutoie sans surnom.
$profilIci = Join-Path $projet 'profil_utilisateur.md'
$surnomIci = ''; if ((Test-Path $profilIci) -and ((Get-Content $profilIci -Raw -Encoding UTF8) -match '(?im)^\s*-?\s*surnom\s*:[^\r\n]*?«\s*([^»\r\n]{1,40}?)\s*»')) { $surnomIci = $Matches[1].Trim() }
if ($surnomIci -ne 'mon capitaine') {
    foreach ($f in '.goosehints', 'rappel.md') {
        $c = Join-Path $cfg $f; if (-not (Test-Path $c)) { continue }
        $t = [IO.File]::ReadAllText($c, $utf8)
        if ($surnomIci) { $t = $t -replace '« ?mon capitaine ?»', ("« $surnomIci »" -replace '\$', '$$$$') }   # « $ » du surnom = texte, pas un groupe de remplacement
        else { $t = $t -replace ' et tu l.appelles « mon capitaine »', '' -replace '«\s*mon capitaine\s*»,\s*', '' }
        [IO.File]::WriteAllText($c, $t, $utf8)
    }
    Ok $(if ($surnomIci) { "surnom de l'utilisateur pour Goose : « $surnomIci »" } else { 'pas de surnom dans le profil : Goose tutoie sans surnom' })
}
foreach ($f in Get-ChildItem (Join-Path $src 'fiches') -Recurse -File) {
    Copier-Adapte $f.FullName (Join-Path $fiches $f.FullName.Substring((Join-Path $src 'fiches').Length + 1))
}
Ok "configuration Goose ($cfg) et $(@(Get-ChildItem $fiches -Directory).Count) fiches ($fiches)"
$reste = Select-String -Path (Join-Path $cfg '*'), (Join-Path $fiches '*\*') -Pattern '<utilisateur>' -SimpleMatch -ErrorAction SilentlyContinue
if ($reste) { Attention "il reste « <utilisateur> » dans : $(($reste | ForEach-Object { $_.Path } | Select-Object -Unique) -join ', ')" } else { Ok 'chemins adaptés à ce PC' }
# 20/11/2026 (problème n°123) : si Claude (Claude Code / Claude Desktop) a des fiches en anglais dans ~\.claude\skills, Goose les lit
# aussi (~2 800 tokens à chaque demande). Des fiches « écran » du même nom les cachent à Goose seulement (voir le script).
Faire 'fiches de Claude cachées à Goose (outils\masquer-fiches-claude.ps1)' {
    $m = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $projet 'outils\masquer-fiches-claude.ps1') 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0) { Ok $m.Trim() } else { Attention "masquage des fiches de Claude raté : $($m.Trim())" }
}

# 20/11/2026 : les fichiers du projet lui-même (scripts, réglages) contiennent aussi des chemins « C:\Users\<utilisateur>\… »
# (copie GitHub anonymisée) : ils sont adaptés à ce PC, sinon des outils cherchaient le dossier d'un autre compte.
# Pas ce script, ni l'outil de mise à jour (ils contiennent « <utilisateur> » exprès), ni les sauvegardes. Les .md (textes) restent tels quels.
$codeAAdapter = '.ps1', '.py', '.json', '.yaml', '.yml', '.cs', '.js', '.html', '.php', '.cmd', '.txt'
$adaptes = 0
foreach ($f in Get-ChildItem $projet -Recurse -File -Force | Where-Object { $codeAAdapter -contains $_.Extension.ToLower() -and $_.FullName -notmatch '\\(sauvegardes|\.git)\\' -and $_.Name -notin 'installer.ps1', 'mettre-a-jour.ps1', 'publier-github.ps1' }) {
    $brut = [IO.File]::ReadAllText($f.FullName)
    if ($brut -notmatch 'Users(\\\\|\\)<utilisateur>') { continue }
    if ($Essai) { Write-Host "  [essai] chemins adaptés dans $($f.FullName.Substring($projet.Length + 1))" -ForegroundColor DarkGray; continue }
    Copier-Adapte $f.FullName "$($f.FullName).oota-tmp"
    Move-Item "$($f.FullName).oota-tmp" $f.FullName -Force
    $adaptes++
}
if ($adaptes) { Ok "chemins adaptés dans $adaptes fichier(s) du projet" }

# --- 7. Modèles d'IA -------------------------------------------------------------------
Titre "7. Modèles d'IA"
if ($SansModeles) { Attention "modèles non téléchargés (-SansModeles) : ollama pull $($modelesBase -join ', ')" }
else {
    # Idée n°74 (21/11/2026) : sur un PC dont la carte graphique garde un 14B entier (11 Go de mémoire vidéo ou plus), qwen3:14b
    # répond vite aux questions courantes : il est installé d'office (assistant.ps1 le choisit alors à la place du 8B).
    $vramGo = 0; try { $vramGo = ((@(& nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>$null) | ForEach-Object { [double]("$_".Trim()) } | Measure-Object -Maximum).Maximum) / 1024 } catch {}
    if ($vramGo -ge 11 -and $modelesBase -notcontains 'qwen3:14b') { $modelesBase += 'qwen3:14b'; Info ("carte graphique de {0:N0} Go : qwen3:14b sera installé pour les réponses courantes (~9 Go)" -f $vramGo) }
    $liste = ''
    if (Test-Path $ollama) { try { $liste = (& $ollama list 2>$null | Out-String) } catch { } }   # simple lecture (aussi en essai)
    foreach ($m in $modelesBase) {
        if ($liste -match "(?m)^$([regex]::Escape($m))(:latest)?\s") { Ok "$m déjà présent"; continue }
        Faire "ollama pull $m" { & $ollama pull $m; if ($LASTEXITCODE -ne 0) { Attention "$m : téléchargement raté, relance « ollama pull $m »" } else { Ok $m } }
    }
    foreach ($nom in $modelesFabriques.Keys) {
        if ($liste -match "(?m)^$([regex]::Escape($nom))\s") { Ok "$nom déjà présent"; continue }
        $source = $modelesFabriques[$nom]
        if ($source -like 'heretic:*') {
            $mf = Join-Path (Split-Path $projet) ('heretic\modeles\' + $source.Substring(8))
            if (-not (Test-Path $mf)) { Info "$nom non fabriqué (pas de $mf) : oOTA utilisera qwen3.5:4b-32k"; continue }
        }
        Faire "fabrication du modèle $nom" {
            if ($source -like 'copie:*') { & $ollama cp $source.Substring(6) $nom }
            elseif ($source -like 'heretic:*') { & $ollama create $nom -f $mf }
            else { & $ollama create $nom -f (Join-Path $projet "reconstruction\$source") }
            if ($LASTEXITCODE -ne 0) { Attention "$nom : non fabriqué (relance installer.ps1)" } else { Ok $nom }
        }
    }
    if ($AvecEquipe) {
        Faire "modèles experts 14B (code, maths, rédaction, explication, relecteur ; ~9 Go chacun, un par un)" { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $projet 'equipe\installer_modeles.ps1') }
    } else { Info "Experts 14B non installés (relancer avec -AvecEquipe, ~40 Go) : oOTA utilisera qwen3:8b à leur place" }
}

# --- 8. Raccourcis ----------------------------------------------------------------------
Titre '8. Raccourcis sur le Bureau'
$bureau = [Environment]::GetFolderPath('Desktop')
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$raccourcis = @(@{ nom = 'oOTA'; args = "-NoExit -NoProfile -ExecutionPolicy Bypass -File `"$projet\assistant.ps1`"" })
foreach ($r in $raccourcis) {
    Faire "raccourci « $($r.nom) » sur le Bureau" {
        $ws = New-Object -ComObject WScript.Shell
        $l = $ws.CreateShortcut((Join-Path $bureau "$($r.nom).lnk"))
        $l.TargetPath = $ps; $l.Arguments = $r.args; $l.WorkingDirectory = $env:USERPROFILE
        $l.IconLocation = (Join-Path $projet 'image\logo-oota.ico'); $l.Save()
        Ok "raccourci $($r.nom)"
    }
}

# --- 9. Index des documents (facultatif) --------------------------------------------------
if ($AvecIndex -and $script:python) {
    Titre '9. Index des documents (Bureau, Documents, Téléchargements)'
    Faire 'indexation (de quelques minutes à ~30 min)' { & $script:python -I (Join-Path $projet 'amelioration\connaissances.py') index }
}

# --- Bilan ---------------------------------------------------------------------------------
Titre 'Bilan'
$bilan | ForEach-Object { if ($_ -like 'A FAIRE*' -or $_ -like 'BLOQUANT*') { Write-Host "  $_" -ForegroundColor Yellow } else { Write-Host "  $_" } }
if (-not $Essai) { Write-Host "`n(Journal de l'installation : $env:LOCALAPPDATA\oOTA\installation.log)" -ForegroundColor DarkGray; try { Stop-Transcript | Out-Null } catch {} }
if ($MiseAJour) { exit 0 }
Write-Host "`nÀ faire maintenant :" -ForegroundColor Cyan
Write-Host "  1. Ferme ce terminal et ouvre-en un NOUVEAU (pour le PATH et les variables)."
Write-Host "  2. Double-clic sur « oOTA » sur le Bureau, puis pose une question."
Write-Host "     Plus tard, pour avoir la dernière version : dis-lui simplement « mets-toi à jour »."
if (-not $AvecIndex) { Write-Host "  3. Pour qu'oOTA cherche dans tes documents : python -I `"$projet\amelioration\connaissances.py`" index" }
if ($Essai) { Write-Host "`n(Essai : regarde la configuration adaptée dans $env:TEMP\oota-installation-essai)" -ForegroundColor Yellow }
