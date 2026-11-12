# allumer-telephone.ps1 : démarre un téléphone Android dont le bouton marche est cassé.
# Méthode : téléphone éteint -> garder Volume BAS enfoncé et brancher le câble USB au PC -> mode Fastboot (le lapin)
#           -> ce script envoie « fastboot reboot » -> le téléphone démarre normalement.
# Pilote nécessaire (une seule fois) : « Android Bootloader Interface » (pilote USB Google), voir fiche telephone-sans-bouton.
param([int]$Minutes = 5)

$pt = Join-Path $env:LOCALAPPDATA 'Android\platform-tools'
$fastboot = Join-Path $pt 'fastboot.exe'; $adb = Join-Path $pt 'adb.exe'
Write-Host "=== Allumer le téléphone sans bouton marche ===" -ForegroundColor Cyan
Write-Host "1. Téléphone éteint : garde le bouton VOLUME BAS enfoncé."
Write-Host "2. Sans lâcher, branche le câble USB au PC. Lâche quand le lapin (FASTBOOT) apparaît."
Write-Host "   (S'il est déjà sur le lapin, branche-le simplement.)"
Write-Host "J'attends le téléphone pendant $Minutes min…`n"
$fin = (Get-Date).AddMinutes($Minutes)
while ((Get-Date) -lt $fin) {
    if ((& $fastboot devices 2>$null | Out-String).Trim()) {
        Write-Host "Téléphone vu sur le lapin : démarrage…" -ForegroundColor Green
        & $fastboot reboot 2>&1 | Out-Null
        Write-Host "C'est parti : il démarre (logo Mi, puis Android). Laisse-le branché s'il a peu de batterie." -ForegroundColor Green
        Start-Sleep 8; exit 0
    }
    $etat = (& $adb get-state 2>$null)
    if ($etat -eq 'device') { Write-Host "Le téléphone est déjà allumé." -ForegroundColor Green; Start-Sleep 5; exit 0 }
    $pb = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'USB\VID_18D1&PID_D00D*' -and $_.Status -ne 'OK' }
    if ($pb) {
        Write-Host "Le lapin est vu par Windows, mais SANS PILOTE. Gestionnaire de périphériques -> Android -> Mettre à jour le pilote" -ForegroundColor Yellow
        Write-Host "-> Parcourir -> Choisir dans une liste -> Google, Inc. -> Android Bootloader Interface." -ForegroundColor Yellow
        Start-Process devmgmt.msc; Start-Sleep 20
    }
    Start-Sleep 2
}
Write-Host "Téléphone non vu en $Minutes min. Essaie un autre câble (pas « charge seulement ») ou un autre port USB." -ForegroundColor Yellow
Start-Sleep 10; exit 1
