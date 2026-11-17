# Source 1 du carnet (17/11/2026) : l'aide intégrée de PowerShell (Get-Help), déjà sur ce PC.
# Exporte, pour chaque commande qui a de VRAIS exemples dans son aide : nom, résumé, exemples (titre + code).
# Sortie : JSON (lu par sources-carnet.py --aide-powershell). Une commande sans exemple est ignorée (aide auto-générée, inutile).
param([Parameter(Mandatory = $true)][string]$Sortie)
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$pages = New-Object System.Collections.ArrayList
# Modules de serveurs d'entreprise (transactions distribuées, BranchCache, App-V, iSCSI…) : jamais utiles sur ce PC, ils noieraient la recherche
$serveur = 'MsDtc|BranchCache|AppvClient|UEV|NetworkTransition|NetEventPacketCapture|iSCSI|MPIO|IscsiTarget|WindowsDeveloperLicense|PSDesiredStateConfiguration|PSWorkflow|HgsClient|ProcessMitigations|VpnClient|DirectAccessClientComponents|NetworkSwitchManager|NetQos|NetLbfo|NetSwitchTeam|NetWNV|SmbWitness|PcsvDevice|WindowsErrorReporting|Wdac|ConfigCI|ServerManager|Pester|PowerShellGet|PackageManagement|PSReadline|ISE'
# 17/11 (banc du carnet) : 938 commandes de tous les modules noyaient la recherche (« voir mon adresse ip » -> Sync-NetIPsecRule,
# Get-DAPolicyChange au lieu d'ipconfig). On ne garde que les modules utiles sur un PC personnel, et pas les noms d'entreprise.
$utiles = 'Microsoft.PowerShell.Management|Microsoft.PowerShell.Utility|Microsoft.PowerShell.Archive|Microsoft.PowerShell.Security|NetAdapter|NetTCPIP|NetSecurity|NetConnection|DnsClient|Storage|ScheduledTasks|Appx|Defender|PnpDevice|PrintManagement|International|BitLocker|Dism|SmbShare|NetworkConnectivityStatus|WindowsUpdateProvider|TroubleshootingPack|Microsoft.PowerShell.LocalAccounts|PSDiagnostics|StartLayout|Bluetooth|Wifi'
$nomsEntreprise = 'IPsec|^(Get|Set|New|Remove|Reset|Enable|Disable|Rename|Copy|Show|Open|Save|Sync|Update|Find|Test)-(DA|Nca|NetQos|NetGPO|NetIPHttps|NetIsatap|Net6to4|NetTeredo|NetNat|NetVirtualization|NetRoute|NetCompartment|NetNeighbor|NetTransportFilter|NetOffload)|Rdma|Vmq|Sriov|Rss|Lso|Rsc|Qos|PacketDirect|Uso|Encapsulated|MainMode|QuickMode|Phase[12]|Initiator|Target(Port|Portal)|MaskingSet|StorageSubSystem|StorageProvider|StorageNode|StorageEnclosure|StorageTier|StorageFaultDomain|StorageHealth|FileIntegrity|Resiliency|StorageJob|StorageReliability|Dedup|SmbBandwidth|SmbMultichannel|SmbWitness|SmbDelegation|SmbClientNetwork|SmbServerNetwork|SmbPath|Chunk|Hgs|Dtc'
$cmds = Get-Command -CommandType Cmdlet, Function | Where-Object { $_.Name -match '^[A-Za-z]+-[A-Za-z0-9]+$' -and $_.Source -notmatch "^($serveur)$" -and $_.Source -match "^($utiles)$" -and $_.Name -notmatch $nomsEntreprise } | Sort-Object Name -Unique
foreach ($c in $cmds) {
    $h = Get-Help $c.Name -Full
    if (-not $h -or -not $h.examples) { continue }
    $ex = @()
    foreach ($e in @($h.examples.example)) {
        $titre = ([string]$e.title) -replace '^-+\s*', '' -replace '\s*-+$', '' -replace '^(Example|Exemple)\s*\d+\s*:\s*', ''
        $code = ([string]$e.code).Trim()
        if (-not $code) { continue }
        # 1re ligne seulement : les suivantes sont souvent le RÉSULTAT affiché (« Confirm », « Are you sure… »), pas du code
        $code = (@($code -split "`r?`n" | Where-Object { $_.Trim() })[0]) -replace '^PS(\s*[A-Za-z]:\\[^>]*)?>\s*', ''
        $code = $code.Trim()
        if (-not $code -or $code -match '^(#|Name\s|----|Id\s)') { continue }
        if ($code.Length -gt 300) { continue }
        $ex += , @($titre.Trim(), $code)
        if ($ex.Count -ge 6) { break }
    }
    if ($ex.Count -eq 0) { continue }
    $syn = ([string]$h.Synopsis).Trim()
    if (-not $syn -or $syn -match '^\s*' + [regex]::Escape($c.Name) + '\s*(\[|$)') { continue }   # résumé absent = aide auto-générée
    [void]$pages.Add([ordered]@{ cle = $c.Name.ToLower(); desc = $syn; ex = $ex; module = [string]$c.Source })
}
$json = ConvertTo-Json @($pages) -Depth 5 -Compress
[IO.File]::WriteAllText($Sortie, $json, (New-Object Text.UTF8Encoding($false)))
"$($pages.Count) commandes exportées"
