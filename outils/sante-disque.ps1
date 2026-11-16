# sante-disque.ps1 : santé des disques du PC, en lecture seule. Le VERDICT est calculé par le script (pas par le modèle).
# Créé le 15/11/2026 (idée n°45) : « mon SSD est-il en bonne santé ? » -> Goose tournait en rond, puis le 8B devinait
# « probablement à une température normale ».
# Usage :
#   powershell -NoProfile -ExecutionPolicy Bypass -File "<projet>\outils\sante-disque.ps1"            (sans droits admin)
#   ... -Complet   (usure, température, heures d'utilisation : Windows demande la permission administrateur, une fenêtre s'ouvre)
# Mesuré sur ce PC : sans admin, Windows donne l'état (Healthy…) mais REFUSE l'usure et la température
# (Get-StorageReliabilityCounter : « accès à une ressource CIM non disponible »). Le journal Système, lui, est lisible.
param([switch]$Complet, [string]$Mode = 'simple', [string]$Interne = '')
if ($Mode -match '^(complet|oui)') { $Complet = $true }   # -Mode complet : pour l'outil d'oOTA (paramètre texte)
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Compteurs {
    @(Get-PhysicalDisk -ErrorAction Stop | ForEach-Object {
        $d = $_; $c = $d | Get-StorageReliabilityCounter -ErrorAction Stop
        [ordered]@{ disque = $d.FriendlyName; temperature = $c.Temperature; temperature_max = $c.TemperatureMax; usure = $c.Wear
                    heures = $c.PowerOnHours; erreurs_lecture = $c.ReadErrorsTotal; erreurs_ecriture = $c.WriteErrorsTotal }
    })
}
# Mode interne : lancé en administrateur par -Complet, écrit les compteurs dans un fichier puis s'arrête
if ($Interne) {
    try { Compteurs | ConvertTo-Json -Depth 3 | Set-Content -Path $Interne -Encoding UTF8 } catch { "ERREUR : $($_.Exception.Message)" | Set-Content -Path $Interne -Encoding UTF8 }
    exit 0
}

$alertes = New-Object System.Collections.ArrayList; $attention = New-Object System.Collections.ArrayList
$etats = @{ Healthy = 'bon'; Warning = 'ATTENTION'; Unhealthy = 'MAUVAIS'; Unknown = 'inconnu' }

Write-Output "=== Disques physiques ==="
foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
    $etat = $etats["$($d.HealthStatus)"]; if (-not $etat) { $etat = "$($d.HealthStatus)" }
    Write-Output ("- {0} : {1} {2}, {3} Go — état Windows : {4} (fonctionnement : {5})" -f $d.FriendlyName, $d.MediaType, $d.BusType, [int]($d.Size / 1GB), $etat, $d.OperationalStatus)
    if ("$($d.HealthStatus)" -eq 'Unhealthy') { [void]$alertes.Add("Windows dit que le disque $($d.FriendlyName) est en MAUVAIS état") }
    elseif ("$($d.HealthStatus)" -eq 'Warning') { [void]$attention.Add("Windows signale un avertissement sur $($d.FriendlyName)") }
}

Write-Output "`n=== Place libre ==="
foreach ($v in @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.Size })) {
    $pct = [math]::Round(100 * $v.SizeRemaining / $v.Size)
    Write-Output ("- {0}: {1} Go libres sur {2} Go ({3} % libre)" -f $v.DriveLetter, [math]::Round($v.SizeRemaining / 1GB), [math]::Round($v.Size / 1GB), $pct)
    if ($pct -lt 10) { [void]$attention.Add("le disque $($v.DriveLetter): n'a plus que $pct % de place libre (un SSD presque plein ralentit et s'use plus vite)") }
}

# Erreurs SÉRIEUSES seulement (blocs défectueux, erreurs du contrôleur, système de fichiers abîmé). Les n° 32 / 34 du « disk »
# (cache d'écriture activé / désactivé) sont normaux : ignorés.
$graves = @{ disk = 7, 11, 15, 51, 52, 153, 154; Ntfs = 55, 98, 130, 137, 140; stornvme = 11, 129; storahci = 11, 129; volmgr = 161 }
Write-Output "`n=== Erreurs disque dans le journal Windows (30 derniers jours) ==="
$trouvees = @()
try {
    $trouvees = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = @($graves.Keys); StartTime = (Get-Date).AddDays(-30) } -ErrorAction Stop |
        Where-Object { $graves[$_.ProviderName] -contains $_.Id })
} catch { if ($_.Exception.Message -notmatch 'Aucun événement|No events') { Write-Output "- (journal illisible : $($_.Exception.Message))" } }
if ($trouvees.Count) {
    $trouvees | Group-Object ProviderName, Id | ForEach-Object {
        $dernier = ($_.Group | Sort-Object TimeCreated -Descending | Select-Object -First 1)
        $msg = ($dernier.Message -split "`n")[0]; if ($msg.Length -gt 140) { $msg = $msg.Substring(0, 140) + '…' }
        Write-Output ("- {0} fois : {1} n°{2}, dernière le {3} : {4}" -f $_.Count, $dernier.ProviderName, $dernier.Id, $dernier.TimeCreated.ToString('dd/MM/yyyy HH:mm'), $msg.Trim())
    }
    if ($trouvees.Count -ge 5) { [void]$alertes.Add("$($trouvees.Count) erreurs disque sérieuses en 30 jours") } else { [void]$attention.Add("$($trouvees.Count) erreur(s) disque sérieuse(s) en 30 jours") }
} else { Write-Output "- aucune erreur sérieuse" }

Write-Output "`n=== Usure, température, heures d'utilisation ==="
$compteurs = $null
try { $compteurs = Compteurs } catch {
    if ($Complet) {
        $f = Join-Path $env:TEMP "oota_sante_disque_$PID.json"; Remove-Item $f -ErrorAction SilentlyContinue
        Write-Output "- (Windows demande la permission administrateur : une fenêtre s'est ouverte, il faut cliquer sur « Oui »)"
        # 15/11 (essai réel) : Start-Process -Verb RunAs BLOQUE tant que la fenêtre de permission est ouverte (187 s sans clic).
        # Un petit lanceur caché fait la demande ; on ne l'attend PAS (un Start-Job attendait encore 125 s), on guette le fichier 60 s.
        $cmd = "try { Start-Process powershell -Verb RunAs -WindowStyle Hidden -ErrorAction Stop -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','`"$PSCommandPath`"','-Interne','`"$f`"' } catch { exit 1 }"
        $lanceur = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile', '-Command', $cmd)
        $limite = (Get-Date).AddSeconds(60); $refus = $false
        while ((Get-Date) -lt $limite -and -not (Test-Path $f)) {
            if ($lanceur.HasExited -and $lanceur.ExitCode -ne 0) { $refus = $true; break }
            Start-Sleep -Milliseconds 500
        }
        Start-Sleep -Milliseconds 500   # le fichier vient peut-être d'être créé : laisser l'écriture finir
        if (Test-Path $f) {
            $brut = Get-Content -Raw -Encoding UTF8 $f; Remove-Item $f -ErrorAction SilentlyContinue
            if ($brut -match '^\s*ERREUR') { Write-Output "- PAS MESURÉ : $($brut.Trim())" } else { $compteurs = @($brut | ConvertFrom-Json) }
        } elseif ($refus) { Write-Output "- PAS MESURÉ : l'utilisateur a refusé la permission administrateur (« Non » dans la fenêtre)" }
        else { Write-Output "- PAS MESURÉ : personne n'a cliqué sur « Oui » dans la fenêtre de permission en 60 s" }
    } else {
        Write-Output "- pas mesuré : Windows réserve ces chiffres aux administrateurs. Pour les mesurer : relancer avec -Complet (une fenêtre de permission s'ouvre)."
    }
}
foreach ($c in @($compteurs | Where-Object { $_ })) {
    $t = if ($c.temperature) { "$($c.temperature) °C (maximum supporté : $(if ($c.temperature_max) { "$($c.temperature_max) °C" } else { 'inconnu' }))" } else { 'non fournie par le disque' }
    $u = if ($null -ne $c.usure -and "$($c.usure)" -ne '') { "$($c.usure) % de la durée de vie utilisée" } else { 'non fournie' }
    $h = if ($c.heures) { "$($c.heures) heures (≈ $([math]::Round($c.heures / 24)) jours allumé)" } else { 'non fournies' }
    Write-Output "- $($c.disque) : température $t ; usure $u ; $h ; erreurs lecture / écriture : $([int]$c.erreurs_lecture) / $([int]$c.erreurs_ecriture)"
    if ($c.temperature -and $c.temperature_max -and $c.temperature -ge $c.temperature_max - 5) { [void]$alertes.Add("$($c.disque) est presque à sa température maximale ($($c.temperature) °C)") }
    elseif ($c.temperature -ge 70) { [void]$attention.Add("$($c.disque) est chaud ($($c.temperature) °C)") }
    if ("$($c.usure)" -ne '' -and [int]$c.usure -ge 90) { [void]$alertes.Add("$($c.disque) a utilisé $($c.usure) % de sa durée de vie") }
    elseif ("$($c.usure)" -ne '' -and [int]$c.usure -ge 70) { [void]$attention.Add("$($c.disque) a utilisé $($c.usure) % de sa durée de vie") }
    if ([int]$c.erreurs_lecture + [int]$c.erreurs_ecriture -gt 0) { [void]$attention.Add("$($c.disque) a déjà eu des erreurs de lecture ou d'écriture") }
}

Write-Output ''
if ($alertes.Count) { Write-Output "VERDICT : MAUVAIS — $($alertes -join ' ; '). Sauvegarde tes fichiers importants rapidement." }
elseif ($attention.Count) { Write-Output "VERDICT : À SURVEILLER — $($attention -join ' ; ')." }
else { Write-Output "VERDICT : BON — Windows dit que les disques vont bien et aucune erreur sérieuse en 30 jours$(if (-not $compteurs) { " (usure et température pas mesurées)" })." }
