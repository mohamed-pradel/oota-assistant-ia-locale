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
$modelesBase = 'qwen3.5:4b', 'qwen3:8b', 'qwen3:4b-instruct-2507-q4_K_M', 'gemma4:e2b-it-qat', 'nomic-embed-text', 'paraphrase-multilingual', 'hf.co/unsloth/Qwen3-8B-GGUF:Q3_K_M'
# Modèles fabriqués sur ce PC à partir des précédents (nom -> Modelfile de reconstruction\, ou « copie:<modèle> »)
# qwen3.5:4b-32k = le modèle PRINCIPAL d'oOTA (assistant.ps1, $modeleRapide) : sans lui, oOTA ne répond pas
$modelesFabriques = [ordered]@{ 'qwen3.5:4b-32k' = 'Modelfile-qwen3.5-4b-32k'; 'qwen3:8b-q3' = 'copie:hf.co/unsloth/Qwen3-8B-GGUF:Q3_K_M' }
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
    if (@('.md', '.ps1', '.py', '.json', '.yaml', '.yml', '.txt', '.cs', '.js', '.html') -notcontains $ext -and (Split-Path $source -Leaf) -ne '.goosehints') {
        Copy-Item $source $cible -Force; return
    }
    $o = [IO.File]::ReadAllBytes($source)
    $bom = ($o.Length -ge 3 -and $o[0] -eq 0xEF -and $o[1] -eq 0xBB -and $o[2] -eq 0xBF)
    $debut = 0; if ($bom) { $debut = 3 }
    $t = Adapter-Chemins ([Text.Encoding]::UTF8.GetString($o, $debut, $o.Length - $debut))
    $sortie = $utf8.GetBytes($t)
    if ($bom) { $sortie = [byte[]](0xEF, 0xBB, 0xBF) + $sortie }
    [IO.File]::WriteAllBytes($cible, $sortie)
}

function Telecharger([string]$url, [string]$fichier) {
    Info "téléchargement : $url"
    & curl.exe -L --fail --retry 3 -C - -o $fichier $url
    if ($LASTEXITCODE -ne 0) { throw "téléchargement impossible : $url" }
}

if ($Essai) {
    Write-Host "MODE ESSAI : rien n'est installé ni modifié. La configuration adaptée est écrite dans $env:TEMP\oota-installation-essai pour vérification." -ForegroundColor Yellow
}
Write-Host "Projet : $projet"

# --- 0. Vérifications ---------------------------------------------------------
Titre '0. Vérifications'
$libre = [math]::Round((Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free / 1GB)
$besoin = 25; if ($AvecEquipe) { $besoin = 70 }
if ($libre -lt $besoin) { Attention "seulement $libre Go libres sur $env:SystemDrive (il en faut ~$besoin)" } else { Ok "$libre Go libres sur le disque" }
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
    $gpu = (& nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>$null | Select-Object -First 1)
    Ok "carte graphique : $gpu"
    if ($gpu -match ',\s*(\d+)\.\d+\s*$' -and [int]$Matches[1] -lt 570) { Attention "pilote NVIDIA trop ancien : il faut la version 570 ou plus récente" }
} else { Attention "aucune carte NVIDIA détectée : tout marchera, mais sur le processeur (beaucoup plus lent)" }

# Données locales (absentes du dépôt) : dossiers vides
foreach ($d in 'amelioration\donnees\conversations', 'amelioration\rapports', 'equipe\journaux', 'equipe\memoire', 'connaissances', 'conseil_logs') {
    if (-not (Test-Path (Join-Path $projet $d))) { Faire "création du dossier $d" { New-Item -ItemType Directory -Force (Join-Path $projet $d) | Out-Null } }
}
Faire 'débloquer les scripts téléchargés (Unblock-File)' { Get-ChildItem $projet -Recurse -File | Unblock-File }

# --- 1. Python -----------------------------------------------------------------
Titre '1. Python'
$script:python = (Get-Command python -ErrorAction SilentlyContinue | Where-Object { $_.Source -notmatch 'WindowsApps' } | Select-Object -First 1).Source
if (-not $script:python) {
    Faire 'installation de Python 3.14 avec winget' {
        & winget install -e --id Python.Python.3.14 --scope user --accept-package-agreements --accept-source-agreements
        $env:Path = [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $script:python = (Get-Command python -ErrorAction SilentlyContinue | Where-Object { $_.Source -notmatch 'WindowsApps' } | Select-Object -First 1).Source
    }
}
if ($script:python) {
    Ok "Python : $script:python"
    Faire 'bibliothèque pypdf (lecture des PDF)' { & $script:python -m pip install --user --quiet --disable-pip-version-check pypdf }
} elseif (-not $Essai) { Attention "Python introuvable : installe-le depuis https://www.python.org (coche « Add to PATH »), puis relance ce script" }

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
    if (Test-Path $shell) { Rename-Item $shell ("powershell.exe.ancien-" + (Get-Date -Format 'HHmmss')) -Force }   # s'il est utilisé, on le renomme
    Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $projet 'shell-utf8.cs'))) -OutputAssembly $shell -OutputType ConsoleApplication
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
foreach ($f in 'config.yaml', 'permission.yaml', '.goosehints') { Copier-Adapte (Join-Path $src "goose-config\$f") (Join-Path $cfg $f) }
foreach ($f in Get-ChildItem (Join-Path $src 'fiches') -Recurse -File) {
    Copier-Adapte $f.FullName (Join-Path $fiches $f.FullName.Substring((Join-Path $src 'fiches').Length + 1))
}
Ok "configuration Goose ($cfg) et $(@(Get-ChildItem $fiches -Directory).Count) fiches ($fiches)"
$reste = Select-String -Path (Join-Path $cfg '*'), (Join-Path $fiches '*\*') -Pattern '<utilisateur>' -SimpleMatch -ErrorAction SilentlyContinue
if ($reste) { Attention "il reste « <utilisateur> » dans : $(($reste | ForEach-Object { $_.Path } | Select-Object -Unique) -join ', ')" } else { Ok 'chemins adaptés à ce PC' }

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
    $liste = ''
    if (Test-Path $ollama) { try { $liste = (& $ollama list 2>$null | Out-String) } catch { } }   # simple lecture (aussi en essai)
    foreach ($m in $modelesBase) {
        if ($liste -match "(?m)^$([regex]::Escape($m))(:latest)?\s") { Ok "$m déjà présent"; continue }
        Faire "ollama pull $m" { & $ollama pull $m; if ($LASTEXITCODE -ne 0) { Attention "$m : téléchargement raté, relance « ollama pull $m »" } else { Ok $m } }
    }
    foreach ($nom in $modelesFabriques.Keys) {
        if ($liste -match "(?m)^$([regex]::Escape($nom))\s") { Ok "$nom déjà présent"; continue }
        $source = $modelesFabriques[$nom]
        Faire "fabrication du modèle $nom" {
            if ($source -like 'copie:*') { & $ollama cp $source.Substring(6) $nom }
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
$bilan | ForEach-Object { if ($_ -like 'A FAIRE*') { Write-Host "  $_" -ForegroundColor Yellow } else { Write-Host "  $_" } }
if ($MiseAJour) { exit 0 }
Write-Host "`nÀ faire maintenant :" -ForegroundColor Cyan
Write-Host "  1. Ferme ce terminal et ouvre-en un NOUVEAU (pour le PATH et les variables)."
Write-Host "  2. Double-clic sur « oOTA » sur le Bureau, puis pose une question."
Write-Host "     Plus tard, pour avoir la dernière version : dis-lui simplement « mets-toi à jour »."
if (-not $AvecIndex) { Write-Host "  3. Pour qu'oOTA cherche dans tes documents : python -I `"$projet\amelioration\connaissances.py`" index" }
if ($Essai) { Write-Host "`n(Essai : regarde la configuration adaptée dans $env:TEMP\oota-installation-essai)" -ForegroundColor Yellow }
