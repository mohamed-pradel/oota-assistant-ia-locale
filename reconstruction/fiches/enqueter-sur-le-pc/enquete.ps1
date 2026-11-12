# Enquête sur le PC : rassemble TOUTES les sources utiles pour un sujet, une ligne « source : valeur ».
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File enquete.ps1 -Sujet identite|materiel|systeme|reseau|logiciels
param([ValidateSet('identite','materiel','systeme','reseau','logiciels')][string]$Sujet = 'identite')
$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}   # accents corrects même lancé par un autre PowerShell
function S([string]$source, $valeur) { $v = ("$valeur" -replace '\s+', ' ').Trim(); if ($v) { "$source : $v" } }

switch ($Sujet) {
 'identite' {
  S 'Identifiant Windows ($env:USERNAME)' $env:USERNAME
  S 'Nom de l''ordinateur' $env:COMPUTERNAME
  S 'Nom complet du compte Windows (Win32_UserAccount.FullName)' (Get-CimInstance Win32_UserAccount -Filter "Name='$env:USERNAME'").FullName
  S 'Nom complet du compte local (Get-LocalUser)' (Get-LocalUser -Name $env:USERNAME).FullName
  $ms = Get-ChildItem 'HKCU:\Software\Microsoft\IdentityCRL\UserExtendedProperties' | ForEach-Object { $_.PSChildName }
  S 'Compte Microsoft (adresse)' ($ms -join ', ')
  S 'Nom affiché du compte Microsoft' (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accounts\*' -Name DisplayName).DisplayName
  S 'Office (UserName)' (Get-ItemProperty 'HKCU:\Software\Microsoft\Office\Common\UserInfo').UserName
  S 'Office (Initiales)' (Get-ItemProperty 'HKCU:\Software\Microsoft\Office\Common\UserInfo').UserInitials
  S 'Propriétaire déclaré de Windows' (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').RegisteredOwner
  $g = (& git config --global user.name 2>$null); S 'Git (user.name)' $g
  $ge = (& git config --global user.email 2>$null); S 'Git (user.email)' $ge
  foreach ($nav in @(@('Chrome', "$env:LOCALAPPDATA\Google\Chrome\User Data\Local State"), @('Edge', "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Local State"))) {
   try { $j = Get-Content -Raw -Encoding UTF8 $nav[1] | ConvertFrom-Json
         $j.profile.info_cache.PSObject.Properties | ForEach-Object { S "Profil $($nav[0]) ($($_.Name))" ("$($_.Value.gaia_name) $($_.Value.user_name) $($_.Value.name)") } } catch {}
  }
  S 'Dossier de profil' $env:USERPROFILE
 }
 'materiel' {
  $cs = Get-CimInstance Win32_ComputerSystem
  S 'Fabricant / modèle' "$($cs.Manufacturer) $($cs.Model)"
  S 'Mémoire vive (Go)' ([math]::Round($cs.TotalPhysicalMemory / 1GB, 1))
  Get-CimInstance Win32_Processor | ForEach-Object { S 'Processeur' "$($_.Name) ($($_.NumberOfCores) cœurs)" }
  Get-CimInstance Win32_VideoController | ForEach-Object { S 'Carte graphique' "$($_.Name) pilote $($_.DriverVersion)" }
  Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { S "Disque $($_.DeviceID)" ("{0} Go libres sur {1} Go" -f [math]::Round($_.FreeSpace/1GB), [math]::Round($_.Size/1GB)) }
  S 'Numéro de série (BIOS)' (Get-CimInstance Win32_BIOS).SerialNumber
  Get-CimInstance Win32_Battery | ForEach-Object { S 'Batterie (%)' $_.EstimatedChargeRemaining }
 }
 'systeme' {
  $os = Get-CimInstance Win32_OperatingSystem
  S 'Windows' "$($os.Caption) version $($os.Version)"
  S 'Installé le' $os.InstallDate
  S 'Dernier démarrage' $os.LastBootUpTime
  S 'Langue' (Get-Culture).Name
  S 'Fuseau horaire' (Get-TimeZone).DisplayName
 }
 'reseau' {
  Get-NetIPAddress -AddressFamily IPv4 | Where-Object IPAddress -notlike '127.*' | ForEach-Object { S "Adresse IP ($($_.InterfaceAlias))" $_.IPAddress }
  S 'Wi-Fi connecté' ((netsh wlan show interfaces) -match '^\s*SSID\s' -replace '.*:\s*', '')
  try { S 'Adresse IP publique' (Invoke-RestMethod 'https://api.ipify.org' -TimeoutSec 8) } catch {}
 }
 'logiciels' {
  Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*, HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* |
   Where-Object DisplayName | Sort-Object DisplayName -Unique | ForEach-Object { S 'Logiciel' "$($_.DisplayName) $($_.DisplayVersion)" }
 }
}
