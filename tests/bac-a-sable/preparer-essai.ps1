# preparer-essai.ps1 : essai d'installation d'oOTA sur un Windows NEUF, sans risque pour ce PC (20/11/2026).
# Utilise le Bac à sable Windows (Windows Sandbox, inclus dans Windows 10/11 Pro) : un Windows vierge dans une fenêtre,
# sans winget, sans Python, sans carte graphique NVIDIA, effacé à la fermeture. C'est le cas difficile d'un « PC d'une autre personne ».
#
#   preparer-essai.ps1           prépare le dossier d'essai et ouvre le Bac à sable ; l'essai démarre tout seul dedans
#   preparer-essai.ps1 -Bilan    résume les résultats du dernier essai (lisible aussi pendant qu'il tourne)
#
# L'essai installe la version PUBLIÉE sur GitHub (Installer-oOTA.cmd la télécharge) : publier d'abord ce qu'on veut essayer.
# Durée : 30 min à 1 h 30 (~20 Go de modèles, tout sur le processeur). Il faut ~35 Go libres sur le disque de ce PC.
param([switch]$Bilan)
$projet = Split-Path (Split-Path $PSScriptRoot)
$essai = Join-Path $env:LOCALAPPDATA 'oOTA\essai-bac-a-sable'
$resultat = Join-Path $essai 'resultat'

if ($Bilan) {
    if (-not (Test-Path $resultat)) { Write-Output "Pas encore de résultats ($resultat)."; exit 1 }
    Write-Output "Résultats : $resultat"
    Write-Output $(if (Test-Path "$resultat\FINI.txt") { "Essai TERMINÉ le $(Get-Content "$resultat\FINI.txt")" } else { "Essai EN COURS (ou interrompu)" })
    $log = Get-Content "$resultat\essai.log" -Encoding UTF8 -ErrorAction SilentlyContinue
    $log | Select-String -Pattern '^(Windows|winget|Installer-oOTA|dossier|goose|ollama|voix|version|Installation|\(réponse)|ARRÊT|XX |!! |TOUT PASSE|ÉCHEC|RATÉ' | ForEach-Object { "  $($_.Line.Trim())" } | Select-Object -Unique
    foreach ($q in 'question-bonjour', 'question-maj') {
        if (Test-Path "$resultat\$q.log") { Write-Output "--- $q :"; Get-Content "$resultat\$q.log" -Encoding UTF8 | Where-Object { $_.Trim() } | Select-Object -Last 8 | ForEach-Object { "  $_" } }
    }
    exit 0
}

# 1. Le Bac à sable est-il activé ?
$sandbox = Join-Path $env:SystemRoot 'System32\WindowsSandbox.exe'
if (-not (Test-Path $sandbox)) {
    Write-Output "Le Bac à sable Windows n'est pas activé sur ce PC. Pour l'activer (une fois) :"
    Write-Output "  1. Ouvre PowerShell en administrateur (clic droit sur Démarrer -> Terminal (administrateur))"
    Write-Output "  2. Tape : Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All"
    Write-Output "  3. Redémarre le PC, puis relance ce script."
    Write-Output "(Il faut Windows Pro ou Entreprise et la virtualisation activée dans le BIOS ; Gestionnaire des tâches -> Performance -> Processeur -> « Virtualisation : Activé ».)"
    exit 2
}
$libre = [math]::Round((Get-PSDrive ($env:SystemDrive.TrimEnd(':'))).Free / 1GB)
if ($libre -lt 35) { Write-Output "ARRÊT : seulement $libre Go libres sur $env:SystemDrive ; l'essai en demande ~35 (les modèles sont téléchargés dans le Bac à sable)."; exit 1 }
if (Get-Process WindowsSandbox, WindowsSandboxClient -ErrorAction SilentlyContinue) { Write-Output "ARRÊT : un Bac à sable est déjà ouvert (un seul à la fois). Ferme-le, puis relance."; exit 1 }

# 2. Dossier partagé avec le Bac à sable : l'installeur, le script d'essai, et les résultats
New-Item -ItemType Directory -Force $essai | Out-Null
if (Test-Path $resultat) { Rename-Item $resultat ("resultat-" + (Get-Date (Get-Item $resultat).LastWriteTime -Format 'yyyyMMdd_HHmmss')) }   # l'essai d'avant est gardé
Copy-Item (Join-Path $projet 'Installer-oOTA.cmd'), (Join-Path $PSScriptRoot 'lancer-essai.ps1') $essai -Force

# 3. Configuration du Bac à sable : 12 Go de mémoire, Internet, le dossier d'essai en C:\oota-essai, l'essai lancé à l'ouverture
$wsb = @"
<Configuration>
  <MemoryInMB>12288</MemoryInMB>
  <Networking>Enable</Networking>
  <MappedFolders>
    <MappedFolder>
      <HostFolder>$essai</HostFolder>
      <SandboxFolder>C:\oota-essai</SandboxFolder>
      <ReadOnly>false</ReadOnly>
    </MappedFolder>
  </MappedFolders>
  <LogonCommand>
    <Command>cmd.exe /c start "Essai oOTA" powershell.exe -NoExit -NoProfile -ExecutionPolicy Bypass -File C:\oota-essai\lancer-essai.ps1</Command>
  </LogonCommand>
</Configuration>
"@
$fichierWsb = Join-Path $essai 'essai-oota.wsb'
[IO.File]::WriteAllText($fichierWsb, $wsb, (New-Object Text.UTF8Encoding($false)))
Start-Process $fichierWsb
Write-Output "Bac à sable ouvert : l'essai démarre tout seul dans une fenêtre « Essai oOTA »."
Write-Output "Si le dépôt GitHub est privé : connecte-toi à GitHub dans le Bac à sable quand on te le demande."
Write-Output "Pour suivre : $PSCommandPath -Bilan   (résultats dans $resultat)"
