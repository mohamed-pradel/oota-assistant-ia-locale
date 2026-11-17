# Installe le serveur SSH de Windows pour parler à oOTA depuis un autre ordinateur (via Tailscale).
# À lancer en administrateur. Journal : %TEMP%\installer-ssh.log
$log = Join-Path $env:TEMP 'installer-ssh.log'
Start-Transcript -Path $log -Force | Out-Null
try {
    Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0 -ErrorAction Stop | Out-Null
    Set-Service sshd -StartupType Automatic
    Start-Service sshd
    # Pare-feu : SSH accepté seulement depuis le réseau Tailscale (100.64.0.0/10)
    if (Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue) {
        Set-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -RemoteAddress '100.64.0.0/10' -Enabled True
    } else {
        New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -DisplayName 'OpenSSH Server (Tailscale)' -Direction Inbound -Protocol TCP -LocalPort 22 -RemoteAddress '100.64.0.0/10' -Action Allow | Out-Null
    }
    # Shell par défaut : PowerShell
    New-Item -Path 'HKLM:\SOFTWARE\OpenSSH' -Force | Out-Null
    New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -Value "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -PropertyType String -Force | Out-Null
    'RESULTAT: OK'
} catch {
    "RESULTAT: ERREUR $($_.Exception.Message)"
}
Stop-Transcript | Out-Null
