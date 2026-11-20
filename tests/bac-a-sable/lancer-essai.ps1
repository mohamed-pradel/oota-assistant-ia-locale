# lancer-essai.ps1 : tourne DANS le Bac à sable Windows (un Windows neuf, effacé à la fermeture), lancé par preparer-essai.ps1.
# Fait comme une vraie personne : lance Installer-oOTA.cmd (qui télécharge oOTA depuis GitHub), puis vérifie qu'oOTA marche :
# tests de non-régression, une vraie question, « es-tu à jour ? ». Tout est écrit dans C:\oota-essai\resultat, qui est un
# dossier du PC hôte : les résultats restent après la fermeture du Bac à sable.
$ErrorActionPreference = 'Continue'
$ici = 'C:\oota-essai'
$r = Join-Path $ici 'resultat'
New-Item -ItemType Directory -Force $r | Out-Null
Start-Transcript -Path (Join-Path $r 'essai.log') -Force | Out-Null
function Etape($t) { Write-Host "`n##### $t ($(Get-Date -Format 'HH:mm:ss'))" -ForegroundColor Magenta }

Etape 'PC du Bac à sable'
$os = Get-CimInstance Win32_OperatingSystem
"Windows : $($os.Caption) $($os.BuildNumber) ; mémoire : $([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)) Go ; compte : $env:USERNAME"
"winget : $([bool](Get-Command winget -ErrorAction SilentlyContinue)) ; python : $([bool](Get-Command python -ErrorAction SilentlyContinue | Where-Object { $_.Source -notmatch 'WindowsApps' }))"

Etape 'Installer-oOTA.cmd (comme une vraie personne)'
Write-Host "Si le dépôt est privé : connecte-toi à GitHub quand on te le demande (navigateur du Bac à sable)." -ForegroundColor Yellow
$env:OOTA_SANS_PAUSE = '1'
$chrono = [Diagnostics.Stopwatch]::StartNew()
& cmd.exe /c "$ici\Installer-oOTA.cmd"
$codeInstallation = $LASTEXITCODE
"Installer-oOTA.cmd : code $codeInstallation en $([int]$chrono.Elapsed.TotalMinutes) min"
Copy-Item "$env:LOCALAPPDATA\oOTA\installation*.log" $r -Force -ErrorAction SilentlyContinue

# Ce que verrait une nouvelle fenêtre : PATH et variables écrits par l'installation
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
foreach ($v in [Environment]::GetEnvironmentVariables('User').GetEnumerator()) { if ($v.Key -ne 'Path') { Set-Item "Env:$($v.Key)" $v.Value } }
$projet = Join-Path ([Environment]::GetFolderPath('Desktop')) 'All projects\Assistant oOTA'

Etape 'Ce qui est installé'
"dossier d'oOTA : $(Test-Path "$projet\assistant.ps1") ; raccourci : $(Test-Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'oOTA.lnk'))"
"goose : $(& "$env:USERPROFILE\.local\bin\goose.exe" --version 2>&1)"
"ollama : $(& ollama --version 2>&1)"
& ollama list 2>&1 | Out-String | Set-Content (Join-Path $r 'modeles.txt') -Encoding UTF8
Get-Content (Join-Path $r 'modeles.txt')
"voix piper : $(Test-Path "$env:LOCALAPPDATA\oOTA\voix\piper\fr_FR-siwis-medium.onnx") ; whisper : $(Test-Path "$env:LOCALAPPDATA\oOTA\voix\whisper\models--Systran--faster-whisper-small")"
"version notée : $(Get-Content "$env:LOCALAPPDATA\oOTA\version-github.json" -Raw -ErrorAction SilentlyContinue)"

if (Test-Path "$projet\tests\lancer-tests.ps1") {
    Etape 'Tests de non-régression d''oOTA (sans IA)'
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$projet\tests\lancer-tests.ps1" *>&1 | ForEach-Object { "$_" } | Tee-Object (Join-Path $r 'tests.log') | Select-String 'RATÉ|TOUT PASSE|ÉCHEC'
}
if (Test-Path "$projet\assistant.ps1") {
    $env:OOTA_SANS_WT = '1'
    foreach ($q in @(@('question-bonjour', 'Bonjour, qui es-tu ?'), @('question-maj', 'es-tu à jour ?'))) {
        Etape "Vraie question à oOTA : « $($q[1]) »"
        $c = [Diagnostics.Stopwatch]::StartNew()
        & powershell -NoProfile -ExecutionPolicy Bypass -File "$projet\assistant.ps1" -Question $q[1] *>&1 | ForEach-Object { "$_" } | Tee-Object (Join-Path $r "$($q[0]).log")
        "(réponse en $([int]$c.Elapsed.TotalSeconds) s)" | Tee-Object (Join-Path $r "$($q[0]).log") -Append
    }
}
Etape 'Fini'
"Installation : code $codeInstallation. Résultats dans $r (sur le PC hôte : le dossier de preparer-essai.ps1)."
Set-Content (Join-Path $r 'FINI.txt') (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') -Encoding UTF8
Stop-Transcript | Out-Null
Write-Host "`nEssai terminé. Tu peux fermer le Bac à sable (tout y sera effacé, les résultats restent sur ton PC)." -ForegroundColor Green
