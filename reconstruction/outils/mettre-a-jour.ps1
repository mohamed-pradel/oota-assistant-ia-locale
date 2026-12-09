# mettre-a-jour.ps1 : oOTA se met à jour depuis son dépôt GitHub (20/11/2026, demande de l'utilisateur :
# « une fois oOTA installée, il faut juste dire à oOTA de se mettre à jour et elle cherche les dernières mises à jour »).
#
#   mettre-a-jour.ps1 -Action Verifier     dit s'il y a une nouvelle version (et ce qu'elle apporte), sans rien changer
#   mettre-a-jour.ps1 -Action Installer    télécharge et installe la dernière version, avec toutes les sécurités :
#       1. sauvegarde de chaque fichier remplacé (sauvegardes\avant-mise-a-jour-<date>), des fiches et de la config Goose
#       2. copie des nouveaux fichiers (rien n'est supprimé : les données de l'utilisateur ne sont pas dans le dépôt)
#       3. installer.ps1 -MiseAJour : chemins adaptés au PC, config Goose, fiches, nouveaux modèles ou logiciels
#       4. tests de non-régression : si la mise à jour casse un test qui passait avant, tout est remis comme avant
#   mettre-a-jour.ps1 -Action Noter -Sha <sha>   note la version installée (utilisé par Installer-oOTA.cmd)
#
# Le dépôt est désigné par son NUMÉRO GitHub (pas par le nom du compte : la copie publiée est anonymisée).
# Dépôt public : aucun compte nécessaire. Dépôt privé : il faut être invité et connecté (gh auth login).
# Codes de sortie : 0 = mis à jour (ou nouvelle version trouvée avec Verifier), 3 = déjà à jour, 2 = refusé, 1 = erreur (rien n'a changé).
#   Essais : -SansTests (pas de tests après), -SansInstalleur (copie seulement, sans installer.ps1), -FichierVersion <chemin>
param([ValidateSet('Verifier', 'Installer', 'Noter')][string]$Action = 'Verifier', [string]$Projet = '', [string]$Sha = '',
      [switch]$SansTests, [switch]$SansInstalleur, [string]$FichierVersion = '')

$depotId = '1455250706'
$api = "https://api.github.com/repositories/$depotId"
if (-not $Projet) { $Projet = Split-Path $PSScriptRoot }
$fichierVersion = if ($FichierVersion) { $FichierVersion } else { Join-Path $env:LOCALAPPDATA 'oOTA\version-github.json' }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$utf8 = New-Object System.Text.UTF8Encoding($false)

# Jeton GitHub de l'utilisateur, seulement s'il est déjà connecté avec gh (dépôt privé). Jamais écrit nulle part.
function Jeton-GitHub {
    $env:Path += ";$env:LOCALAPPDATA\Programs\GitHubCLI\bin"
    $gh = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $gh) { return '' }
    try { $t = (& $gh.Source auth token 2>$null | Out-String).Trim(); if ($LASTEXITCODE -eq 0) { return $t } } catch {}
    return ''
}
# Appel de l'API GitHub : d'abord sans compte (dépôt public), puis avec le jeton de gh si le dépôt est privé
function Appel-GitHub([string]$url) {
    $entetes = @{ 'User-Agent' = 'oOTA-mise-a-jour'; Accept = 'application/vnd.github+json' }
    try { return Invoke-RestMethod $url -Headers $entetes -TimeoutSec 30 } catch {
        $code = 0; try { $code = [int]$_.Exception.Response.StatusCode } catch {}
        if ($code -ne 404 -and $code -ne 401 -and $code -ne 403) { throw "GitHub ne répond pas ($($_.Exception.Message)). Vérifie la connexion Internet." }
    }
    $jeton = Jeton-GitHub
    if (-not $jeton) { throw "PRIVÉ : le dépôt d'oOTA est privé. Il faut un compte GitHub invité sur le dépôt, puis une fois : gh auth login (ou relancer Installer-oOTA.cmd, qui le fait)." }
    $entetes.Authorization = "Bearer $jeton"
    try { return Invoke-RestMethod $url -Headers $entetes -TimeoutSec 30 }
    catch { throw "PRIVÉ : ton compte GitHub n'a pas accès au dépôt d'oOTA (demande une invitation au propriétaire)." }
}
function Version-Installee {
    try { return [IO.File]::ReadAllText($fichierVersion, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch { return $null }
}
function Noter-Version([string]$sha, [string]$date, [string]$message) {
    New-Item -ItemType Directory -Force (Split-Path $fichierVersion) | Out-Null
    $j = [ordered]@{ sha = $sha; date = $date; message = $message; installee_le = (Get-Date -Format 'yyyy-MM-dd HH:mm'); projet = $Projet } | ConvertTo-Json
    [IO.File]::WriteAllText("$fichierVersion.tmp", $j, $utf8)   # écriture atomique : une coupure ne laisse pas un fichier tronqué
    Move-Item -LiteralPath "$fichierVersion.tmp" -Destination $fichierVersion -Force
}
# Titre d'un changement : pour une fusion (« Merge pull request #7 from … »), le vrai titre est la ligne d'après
function Titre-Changement([string]$message) {
    $lignes = @($message -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($lignes.Count -gt 1 -and $lignes[0] -match '^Merge (pull request|branch)') { return $lignes[1] }
    return $(if ($lignes.Count) { $lignes[0] } else { '' })
}
# Les titres des changements depuis la version installée (10 au plus)
function Nouveautes([string]$ancien, [string]$nouveau) {
    if (-not $ancien) { return @() }
    try {
        $c = Appel-GitHub "$api/compare/$ancien...$nouveau"
        return @($c.commits | Where-Object { $_.parents.Count -lt 2 } | ForEach-Object { Titre-Changement $_.commit.message } | Select-Object -Last 10)
    } catch { return @() }
}
# Lignes « RATÉ : … » d'une sortie de tests\lancer-tests.ps1
function Tests-Rates([string]$sortie) {
    return @([regex]::Matches($sortie, '(?m)^\s*RATÉ : (.+?)\s*$') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
}
# La mise à jour casse-t-elle quelque chose ? Seulement si un test raté APRÈS ne ratait pas déjà AVANT
# (sur un autre PC, un test peut rater pour une raison qui n'a rien à voir avec la mise à jour : il ne doit pas la bloquer pour toujours).
function Casse-Nouvelle($ratesApres, $ratesAvant) {
    return @($ratesApres | Where-Object { $ratesAvant -notcontains $_ })
}
function Lancer-Tests {
    $r = Executer (Join-Path $Projet 'tests\lancer-tests.ps1')
    return [pscustomobject]@{ ok = ($r.code -eq 0); rates = @(Tests-Rates $r.sortie); bilan = ([regex]::Match($r.sortie, '(TOUT PASSE|ÉCHEC) : [^\r\n]+').Value) }
}
# Lance un script PowerShell à part et rend { code ; sortie }. 20/11/2026 : avec « Stop », PowerShell 5.1 prenait la moindre ligne
# écrite sur la sortie d'erreur (progression d'ollama pull, avertissement de pip) pour une erreur : la mise à jour aurait été annulée.
function Executer([string]$script, [string[]]$arguments = @()) {
    $ErrorActionPreference = 'Continue'
    $s = & powershell -NoProfile -ExecutionPolicy Bypass -File $script @arguments 2>&1 | ForEach-Object { "$_" } | Out-String
    return [pscustomobject]@{ code = $LASTEXITCODE; sortie = $s }
}
# « zip slip » : une entrée « ..\ » ou absolue écrirait hors du dossier de travail (Expand-Archive 5.1 ne le vérifie pas) -> exception
function Verifier-Archive([string]$zip) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zf = [IO.Compression.ZipFile]::OpenRead($zip)
    try { foreach ($en in $zf.Entries) { if ($en.FullName -match '(^|[\\/])\.\.([\\/]|$)' -or [IO.Path]::IsPathRooted($en.FullName)) { throw "archive refusée : chemin dangereux « $($en.FullName) »" } } } finally { $zf.Dispose() }
}
# Copie l'arbre $de dans $vers ; renvoie la liste des chemins relatifs copiés
function Copier-Arbre([string]$de, [string]$vers) {
    $liste = New-Object System.Collections.ArrayList
    foreach ($f in Get-ChildItem $de -Recurse -File -Force) {
        $rel = $f.FullName.Substring($de.TrimEnd('\').Length + 1)
        $cible = Join-Path $vers $rel
        New-Item -ItemType Directory -Force (Split-Path $cible) | Out-Null
        Copy-Item -LiteralPath $f.FullName -Destination $cible -Force
        [void]$liste.Add($rel)
    }
    return , $liste
}

if ($env:OOTA_CHARGER_FONCTIONS -eq '1') { return }   # tests : seulement les fonctions

# --- Refus ------------------------------------------------------------------------------------------
# Sur le PC où oOTA est développée, le dossier est l'ORIGINAL (non anonymisé) : le remplacer par la copie GitHub l'abîmerait.
if ($Action -ne 'Noter' -and (Test-Path (Join-Path $Projet 'publier-github.ps1'))) {
    Write-Output "REFUSÉ : ce PC est celui où oOTA est développée (publier-github.ps1 présent) : c'est d'ici que partent les mises à jour vers GitHub. Rien n'a été changé."
    exit 2
}
# installer.ps1 refuse de tourner sous Goose (il peut relancer Ollama) : la mise à jour se demande à oOTA elle-même
if ($Action -eq 'Installer' -and $env:OOTA_DANS_GOOSE -eq '1') {
    Write-Output "REFUSÉ : la mise à jour ne se lance pas depuis Goose. Dis simplement « mets-toi à jour » à oOTA."
    exit 2
}

if ($Action -eq 'Noter') {
    if ($Sha -notmatch '^[0-9a-fA-F]{7,40}$') { Write-Output "ERREUR : -Sha manquant ou invalide"; exit 1 }   # le sha finit dans une URL de l'API
    $d = ''; $m = ''
    try { $c = Appel-GitHub "$api/commits/$Sha"; $d = $c.commit.committer.date; $m = Titre-Changement $c.commit.message } catch {}
    Noter-Version $Sha $d $m
    Write-Output "Version notée : $($Sha.Substring(0, [Math]::Min(7, $Sha.Length)))"
    exit 0
}

# --- Dernière version sur GitHub ---------------------------------------------------------------------
try { $dernier = Appel-GitHub "$api/commits/main" } catch { Write-Output "ERREUR : $($_.Exception.Message)"; exit 1 }
$nouveauSha = [string]$dernier.sha
if ($nouveauSha -notmatch '^[0-9a-f]{40}$') { Write-Output "ERREUR : réponse de GitHub inattendue (identifiant de version invalide). Rien n'a été changé."; exit 1 }
$nouvelleDate = try { ([datetime]$dernier.commit.committer.date).ToString('dd/MM/yyyy HH:mm') } catch { '' }
$installee = Version-Installee
if ($installee -and $installee.sha -eq $nouveauSha) {
    Write-Output "À JOUR : oOTA a déjà la dernière version ($($nouveauSha.Substring(0, 7)) du $nouvelleDate)."
    exit 3
}
$nouveautes = @(Nouveautes $(if ($installee) { $installee.sha } else { '' }) $nouveauSha)
if (-not $nouveautes.Count) { $nouveautes = @(Titre-Changement $dernier.commit.message) }

if ($Action -eq 'Verifier') {
    Write-Output "NOUVELLE VERSION : $($nouveauSha.Substring(0, 7)) du $nouvelleDate$(if (-not $installee) { ' (version installée inconnue)' })."
    $nouveautes | ForEach-Object { Write-Output "  - $_" }
    exit 0
}

# --- Installer ------------------------------------------------------------------------------------------
$ErrorActionPreference = 'Stop'
$date = Get-Date -Format 'yyyyMMdd_HHmmss'
$travail = Join-Path $env:TEMP "oota-maj-$date"          # dossier neuf et vide (fichiers téléchargés = données, jamais exécutées sur place)
$sauve = Join-Path $Projet "sauvegardes\avant-mise-a-jour-$date"
$fiches = Join-Path $env:USERPROFILE '.agents\skills'
$cfg = Join-Path $env:APPDATA 'Block\goose\config'
try {
    Write-Output "Téléchargement de la version $($nouveauSha.Substring(0, 7)) du $nouvelleDate…"
    New-Item -ItemType Directory -Force "$travail\x" | Out-Null
    $zip = Join-Path $travail 'oota.zip'
    $entetes = @{ 'User-Agent' = 'oOTA-mise-a-jour' }
    try { Invoke-WebRequest "$api/zipball/$nouveauSha" -Headers $entetes -OutFile $zip -UseBasicParsing -TimeoutSec 300 }
    catch { $entetes.Authorization = "Bearer $(Jeton-GitHub)"; Invoke-WebRequest "$api/zipball/$nouveauSha" -Headers $entetes -OutFile $zip -UseBasicParsing -TimeoutSec 300 }
    Verifier-Archive $zip
    Expand-Archive $zip "$travail\x" -Force
    $racine = @(Get-ChildItem "$travail\x" -Directory)[0].FullName
    if (-not (Test-Path "$racine\assistant.ps1") -or -not (Test-Path "$racine\installer.ps1")) { throw "le fichier téléchargé n'est pas une version d'oOTA (assistant.ps1 absent)" }
} catch { Write-Output "ERREUR : téléchargement impossible : $($_.Exception.Message). Rien n'a été changé."; exit 1 }

# 1. Sauvegarde de tout ce qui va être remplacé
Write-Output "Sauvegarde de la version actuelle dans $sauve…"
New-Item -ItemType Directory -Force "$sauve\projet" | Out-Null
$nouveaux = New-Object System.Collections.ArrayList   # fichiers qui n'existaient pas : à retirer si on revient en arrière
foreach ($f in Get-ChildItem $racine -Recurse -File -Force) {
    $rel = $f.FullName.Substring($racine.Length + 1)
    $ici = Join-Path $Projet $rel
    if (Test-Path -LiteralPath $ici) { $c = Join-Path "$sauve\projet" $rel; New-Item -ItemType Directory -Force (Split-Path $c) | Out-Null; Copy-Item -LiteralPath $ici $c -Force }
    else { [void]$nouveaux.Add($rel) }
}
$fichesAvant = @(); if (Test-Path $fiches) { $fichesAvant = @(Get-ChildItem $fiches -Recurse -File | ForEach-Object { $_.FullName }); [void](Copier-Arbre $fiches "$sauve\fiches") }
if (Test-Path $cfg) { [void](Copier-Arbre $cfg "$sauve\goose-config") }

function Revenir-En-Arriere {
    Write-Output "Retour à la version d'avant…"
    [void](Copier-Arbre "$sauve\projet" $Projet)
    foreach ($rel in $nouveaux) {   # pas supprimés : rangés dans la sauvegarde
        $f = Join-Path $Projet $rel
        if (Test-Path -LiteralPath $f) { $c = Join-Path "$sauve\ajoutes-par-la-mise-a-jour" $rel; New-Item -ItemType Directory -Force (Split-Path $c) | Out-Null; Move-Item -LiteralPath $f $c -Force }
    }
    if (Test-Path "$sauve\fiches") {
        [void](Copier-Arbre "$sauve\fiches" $fiches)
        foreach ($f in Get-ChildItem $fiches -Recurse -File | Where-Object { $fichesAvant -notcontains $_.FullName }) {
            $c = Join-Path "$sauve\ajoutes-par-la-mise-a-jour\fiches" $f.FullName.Substring($fiches.Length + 1)
            New-Item -ItemType Directory -Force (Split-Path $c) | Out-Null; Move-Item -LiteralPath $f.FullName $c -Force
        }
    }
    if (Test-Path "$sauve\goose-config") { [void](Copier-Arbre "$sauve\goose-config" $cfg) }
}
function Appliquer {
    [void](Copier-Arbre $racine $Projet)
    if ($SansInstalleur) { return [pscustomobject]@{ ok = $true; aFaire = @(); sortie = '' } }
    $r = Executer (Join-Path $Projet 'installer.ps1') @('-MiseAJour')
    $aFaire = @([regex]::Matches($r.sortie, '(?m)^\s*!!\s+(.+?)\s*$') | ForEach-Object { $_.Groups[1].Value })
    return [pscustomobject]@{ ok = ($r.code -eq 0); aFaire = $aFaire; sortie = $r.sortie }
}

# 2 et 3. Nouveaux fichiers + installer.ps1 -MiseAJour
Write-Output "Installation des nouveaux fichiers ($($nouveaux.Count) nouveaux), de la configuration et des fiches…"
try { $r = Appliquer } catch { $r = [pscustomobject]@{ ok = $false; aFaire = @(); sortie = $_.Exception.Message } }
if (-not $r.ok) {
    Revenir-En-Arriere
    Write-Output "ERREUR : l'installation de la nouvelle version a échoué ; tout est revenu comme avant. Détail : $((($r.sortie -split "`n") | Select-Object -Last 4) -join ' / ')"
    exit 1
}

# 4. Tests de non-régression
if (-not $SansTests -and (Test-Path (Join-Path $Projet 'tests\lancer-tests.ps1'))) {
    Write-Output "Vérification : tests de non-régression (~2 à 4 min)…"
    $apres = Lancer-Tests
    if (-not $apres.ok) {
        # Ces tests ratent-ils aussi avec l'ancienne version ? On revient en arrière pour le savoir.
        Write-Output "Des tests ratent ($($apres.bilan)) : je regarde s'ils rataient déjà avant la mise à jour…"
        Revenir-En-Arriere
        $avant = Lancer-Tests
        $casse = @(Casse-Nouvelle $apres.rates $avant.rates)
        if ($casse.Count) {
            Write-Output "ANNULÉ : la nouvelle version casse $($casse.Count) test(s) qui passaient : tout est revenu comme avant (sauvegarde : $sauve)."
            $casse | Select-Object -First 5 | ForEach-Object { Write-Output "  - $_" }
            exit 1
        }
        Write-Output "Ces tests rataient déjà avant (rien de cassé par la mise à jour) : je remets la nouvelle version."
        try { $r = Appliquer } catch { $r = [pscustomobject]@{ ok = $false; aFaire = @(); sortie = $_.Exception.Message } }   # une exception ici laissait le projet à moitié remplacé
        if (-not $r.ok) { Revenir-En-Arriere; Write-Output "ERREUR : la nouvelle version ne s'est pas réinstallée ; tout est revenu comme avant."; exit 1 }
    } else { Write-Output "Tests : $($apres.bilan)" }
}

Noter-Version $nouveauSha ([string]$dernier.commit.committer.date) (Titre-Changement $dernier.commit.message)
try { Remove-Item $travail -Recurse -Force } catch {}   # dossier temporaire créé par ce script
$avantSha = if ($installee) { $installee.sha.Substring(0, 7) } else { 'inconnue' }
Write-Output "MIS À JOUR : version $avantSha -> $($nouveauSha.Substring(0, 7)) du $nouvelleDate. Ancienne version sauvegardée dans $sauve."
Write-Output "Nouveautés :"
$nouveautes | ForEach-Object { Write-Output "  - $_" }
foreach ($a in $r.aFaire) { Write-Output "À FAIRE : $a" }
exit 0
