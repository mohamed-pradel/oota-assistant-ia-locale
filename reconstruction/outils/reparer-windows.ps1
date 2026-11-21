# Réparer Windows (idée n°61, 21/11/2026) : diagnostic d'abord (sans droits), réparation ensuite (après l'accord, droits administrateur).
#   reparer-windows.ps1 diagnostic                 -> services importants arrêtés, réseau (passerelle, Internet, noms), erreurs graves récentes,
#                                                     redémarrage en attente, place libre ; puis CE QUE JE PROPOSE (lecture seule)
#   reparer-windows.ps1 reparer-reseau             -> vide le cache DNS, renouvelle l'adresse ; si ça ne suffit pas : réinitialise Winsock / IP (admin)
#   reparer-windows.ps1 relancer-service <nom>     -> redémarre un service arrêté (admin), vérifie qu'il tourne
#   reparer-windows.ps1 reparer-systeme            -> sfc /scannow puis DISM /RestoreHealth (admin, 10 à 40 min), lit leur verdict
# Preuve (verdict_ok) : « FAIT : … » seulement après une NOUVELLE mesure (Internet répond, le service tourne, sfc dit « aucune violation »
# ou « réparés »). Rien n'est supprimé.
param([string]$Action = 'diagnostic', [string]$Nom = '', [string]$Hote = 'www.microsoft.com')
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$Action = $Action.ToLower().Trim() -replace 'é', 'e'
# services dont Windows a vraiment besoin au quotidien (son, réseau, impression, recherche, pare-feu…) ; les autres « automatiques »
# arrêtés sont souvent normaux (ils démarrent à la demande puis s'arrêtent : Edge Update, Google Update…)
$importants = [ordered]@{ Audiosrv = 'le son'; AudioEndpointBuilder = 'le son (périphériques audio)'; Spooler = "l'impression"; Dhcp = 'le réseau (adresse IP)'; Dnscache = 'le réseau (noms des sites)'
    nsi = 'le réseau'; NlaSvc = 'la détection du réseau'; LanmanWorkstation = 'les partages réseau'; WlanSvc = 'le Wi-Fi'; BFE = 'le pare-feu'; mpssvc = 'le pare-feu'; WinDefend = "l'antivirus"
    EventLog = 'le journal de Windows'; Winmgmt = 'les mesures du système'; Schedule = 'les tâches planifiées'; Themes = "l'apparence"; WSearch = 'la recherche Windows'; BITS = 'les téléchargements de Windows Update'
    CryptSvc = 'les certificats'; Wcmsvc = 'la connexion réseau'; ShellHWDetection = 'la détection des clés USB'; Power = "l'alimentation"; wuauserv = 'Windows Update' }
$demandeOk = @('wuauserv', 'BITS')   # ces deux-là démarrent à la demande : arrêtés = normal

function Lancer-Admin([string]$script, [int]$maxSec = 120) {
    # même méthode que sante-disque.ps1 (15/11) : un petit lanceur caché demande la permission ; on guette le fichier résultat
    $f = Join-Path $env:TEMP ("oota_admin_" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
    $ps = Join-Path $env:TEMP ([IO.Path]::GetFileNameWithoutExtension($f) + '.ps1')
    [IO.File]::WriteAllText($ps, "`$ErrorActionPreference='Continue'`n& { $script } *>&1 | Out-File -LiteralPath '$f.part' -Encoding UTF8`nMove-Item -LiteralPath '$f.part' -Destination '$f' -Force", (New-Object Text.UTF8Encoding $true))
    $cmd = "try { Start-Process powershell -Verb RunAs -WindowStyle Hidden -ErrorAction Stop -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','`"$ps`"' } catch { exit 1 }"
    $lanceur = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile', '-Command', $cmd)
    $limite = (Get-Date).AddSeconds($maxSec)
    while ((Get-Date) -lt $limite -and -not (Test-Path $f)) { if ($lanceur.HasExited -and $lanceur.ExitCode -ne 0) { Remove-Item $ps -ErrorAction SilentlyContinue; return 'REFUS' }; Start-Sleep -Seconds 1 }
    Start-Sleep -Milliseconds 500
    Remove-Item $ps -ErrorAction SilentlyContinue
    if (-not (Test-Path $f)) { return 'TROP LONG' }
    $t = (Get-Content -Raw -Encoding UTF8 $f) -replace "`0", ''; Remove-Item $f -ErrorAction SilentlyContinue
    return $t
}
function Test-Reseau {
    $gw = (Get-NetRoute -DestinationPrefix 0.0.0.0/0 -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
    $r = [ordered]@{ passerelle = $gw; box = $false; internet = $false; noms = $false }
    if ($gw) { $r.box = [bool](Test-Connection $gw -Count 1 -Quiet -ErrorAction SilentlyContinue) }
    $r.internet = [bool](Test-Connection 1.1.1.1 -Count 1 -Quiet -ErrorAction SilentlyContinue) -or [bool](Test-Connection 8.8.8.8 -Count 1 -Quiet -ErrorAction SilentlyContinue)
    try { $r.noms = [bool](Resolve-DnsName $Hote -QuickTimeout -ErrorAction Stop | Select-Object -First 1) } catch {}
    [pscustomobject]$r
}
function Texte-Reseau($r) {
    if (-not $r.passerelle) { return "PAS CONNECTÉ : le PC n'a aucune box / aucun réseau (Wi-Fi coupé ou câble débranché ?)" }
    if (-not $r.box) { return "la box ($($r.passerelle)) ne répond pas" }
    if (-not $r.internet) { return "la box répond, mais Internet NON (panne de la box ou de l'opérateur ?)" }
    if (-not $r.noms) { return "Internet répond, mais les NOMS de sites ne se trouvent pas (problème DNS)" }
    return 'Internet marche (box, Internet et noms des sites)'
}

if ($Action -eq 'diagnostic') {
    $propositions = @()
    "=== Services importants ==="
    # code 1077 = « jamais démarré depuis l'allumage » : normal pour un service qui démarre à la demande (21/11 : NlaSvc sur ce PC, avec
    # Internet qui marche). Signalé seulement pour les services vitaux, qui doivent toujours tourner.
    $vitaux = 'Audiosrv', 'AudioEndpointBuilder', 'Spooler', 'Dhcp', 'Dnscache', 'nsi', 'WlanSvc', 'BFE', 'mpssvc', 'EventLog', 'Winmgmt', 'Schedule', 'Power'
    $arretes = @(foreach ($k in $importants.Keys) { $s = Get-CimInstance Win32_Service -Filter "Name='$k'" -ErrorAction SilentlyContinue; if ($s -and $s.StartMode -ne 'Disabled' -and $s.State -ne 'Running' -and ($k -notin $demandeOk -or $s.ExitCode -ne 0) -and ($s.ExitCode -ne 1077 -or $k -in $vitaux)) { $s } })
    if ($arretes.Count) { foreach ($s in $arretes) { "- ARRÊTÉ : $($s.DisplayName) ($($s.Name)) : sert à $($importants[$s.Name])$(if ($s.ExitCode) { " ; code d'erreur $($s.ExitCode)" })"; $propositions += "relancer le service $($s.Name) ($($importants[$s.Name]))" } }
    else { "- tous en marche (son, réseau, impression, pare-feu, antivirus, recherche…)" }
    "=== Réseau ==="
    $r = Test-Reseau; "- $(Texte-Reseau $r)"
    if (-not ($r.internet -and $r.noms) -and $r.passerelle) { $propositions += 'réparer le réseau (cache DNS, nouvelle adresse, puis Winsock si besoin)' }
    "=== Erreurs graves de Windows (7 derniers jours) ==="
    $ev = @(try { Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2; StartTime = (Get-Date).AddDays(-7) } -ErrorAction Stop } catch { })
    if ($ev.Count) {
        $ev | Group-Object ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 5 | ForEach-Object { $d = $_.Group | Sort-Object TimeCreated -Descending | Select-Object -First 1; $m = (($d.Message -split "`n")[0]).Trim(); if ($m.Length -gt 120) { $m = $m.Substring(0, 120) + '…' }; "- $($_.Count) fois : $($d.ProviderName) n°$($d.Id) (dernière le $($d.TimeCreated.ToString('dd/MM HH:mm'))) : $m" }
        $crit = @($ev | Where-Object { $_.Level -eq 1 }).Count
        if ($crit) { "- dont $crit arrêt(s) brutal(aux) du PC (coupure, plantage)" }
        if (@($ev | Where-Object { $_.ProviderName -match 'Ntfs|disk|volmgr|WHEA' }).Count) { $propositions += 'vérifier le disque (outil sante_disque, mode complet)' }
    } else { "- aucune" }
    "=== Fichiers système ==="
    $cbs = "$env:windir\Logs\CBS\CBS.log"
    $vu = if (Test-Path $cbs) { @(try { Select-String -LiteralPath $cbs -Pattern 'Repairing corrupted file|Cannot repair member file|corrupt' -ErrorAction Stop | Select-Object -Last 3 } catch { }) } else { @() }
    if ($vu.Count) { "- le dernier contrôle de Windows a vu des fichiers abîmés ($($vu.Count) ligne(s) dans CBS.log)"; $propositions += 'réparer les fichiers système (sfc puis DISM, 10 à 40 min)' }
    else { "- rien d'abîmé noté dans le journal de Windows (pour être sûr : « répare les fichiers système », 10 à 40 min)" }
    $attente = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    if ($attente) { "- REDÉMARRAGE EN ATTENTE : une mise à jour attend que le PC redémarre"; $propositions = @('redémarrer le PC (une mise à jour attend)') + $propositions }
    $c = Get-PSDrive C; $pct = [math]::Round(100 * $c.Free / ($c.Used + $c.Free))
    "- place libre sur C: : $([math]::Round($c.Free / 1GB)) Go ($pct %)"; if ($pct -lt 10) { $propositions += 'libérer de la place (outil nettoyer_pc)' }
    "=== Ce que je propose ==="
    if ($propositions.Count) { $i = 0; $propositions | ForEach-Object { $i++; "$i. $_" }; "Rien n'a été modifié. Dis-moi laquelle faire (ça demande ton accord et la permission administrateur)." }
    else { "RIEN À RÉPARER : je n'ai trouvé aucun problème. Si quelque chose précis ne marche pas, dis-moi quoi (son, Wi-Fi, impression…)." }
    exit 0
}

if ($Action -eq 'reparer-reseau') {
    $avant = Test-Reseau
    "Avant : $(Texte-Reseau $avant)"
    if ($avant.internet -and $avant.noms) { "RIEN À RÉPARER : Internet marche déjà. Si un SITE précis ne marche pas, c'est sans doute le site."; exit 0 }
    if (-not $avant.passerelle) { "ÉCHEC : le PC n'est connecté à aucun réseau : allume le Wi-Fi (« active le wifi ») ou branche le câble, puis redemande-moi."; exit 1 }
    "- étape 1 (sans droits) : vidage du cache DNS et nouvelle adresse IP…"
    ipconfig /flushdns | Out-Null; ipconfig /renew | Out-Null; Start-Sleep -Seconds 5
    $apres = Test-Reseau
    if ($apres.internet -and $apres.noms) { "Après : $(Texte-Reseau $apres)"; "FAIT : réseau réparé et vérifié (cache DNS vidé, nouvelle adresse)."; exit 0 }
    "- étape 2 (droits administrateur : clique sur « Oui ») : réinitialisation de Winsock, de TCP/IP et de la carte réseau…"
    $carte = (Get-NetRoute -DestinationPrefix 0.0.0.0/0 -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).InterfaceAlias
    $sortie = Lancer-Admin "netsh winsock reset; netsh int ip reset; $(if ($carte) { "Restart-NetAdapter -Name '$($carte -replace "'", "''")' -Confirm:`$false; Start-Sleep 8;" }) ipconfig /flushdns" 120
    if ($sortie -eq 'REFUS') { "ÉCHEC : la permission administrateur a été refusée : seule l'étape 1 a été faite. $(Texte-Reseau $apres)."; exit 1 }
    Start-Sleep -Seconds 5; $apres = Test-Reseau
    "Après : $(Texte-Reseau $apres)"
    if ($apres.internet -and $apres.noms) { "FAIT : réseau réparé et vérifié (Winsock et TCP/IP réinitialisés). Un redémarrage du PC finira le travail." }
    else { "ÉCHEC : toujours pas d'Internet après les réparations. Redémarre le PC ; si ça ne suffit pas, éteins la box 30 secondes puis rallume-la." }
    exit 0
}

if ($Action -eq 'relancer-service') {
    if (-not $Nom) { "ÉCHEC : dis-moi quel service relancer (ex. Spooler, Audiosrv)."; exit 1 }
    $n = $Nom.Trim()
    $s = Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $n -or $_.DisplayName -ieq $n } | Select-Object -First 1
    if (-not $s) { $cands = @(Get-CimInstance Win32_Service | Where-Object { $_.DisplayName -like "*$n*" -or $_.Name -like "*$n*" }); if ($cands.Count -eq 1) { $s = $cands[0] } elseif ($cands.Count) { "À PRÉCISER : plusieurs services correspondent : $(($cands | Select-Object -First 6 | ForEach-Object { "$($_.Name) ($($_.DisplayName))" }) -join ' ; ')"; exit 0 } }
    if (-not $s) { "ÉCHEC : service « $Nom » introuvable."; exit 1 }
    if ($s.StartMode -eq 'Disabled') { "REFUS : le service $($s.DisplayName) est DÉSACTIVÉ exprès (par toi ou un logiciel) : je ne le réactive pas sans que tu me le demandes clairement."; exit 1 }
    $avant = $s.State
    $sortie = Lancer-Admin "Restart-Service -Name '$($s.Name)' -Force -ErrorAction Stop; Start-Sleep 2; (Get-Service '$($s.Name)').Status" 90
    if ($sortie -eq 'REFUS') { "ÉCHEC : la permission administrateur a été refusée : le service n'a pas été relancé."; exit 1 }
    $apres = (Get-Service $s.Name).Status
    if ("$apres" -eq 'Running') { "FAIT : service « $($s.DisplayName) » relancé et vérifié : $avant -> en marche." }
    else { "ÉCHEC : le service « $($s.DisplayName) » ne démarre pas (état : $apres). $(($sortie -split "`n" | Where-Object { $_ -match '\S' } | Select-Object -First 2) -join ' ')" }
    exit 0
}

if ($Action -eq 'reparer-systeme') {
    "- (Windows demande la permission administrateur : clique sur « Oui ». Ensuite 10 à 40 minutes : le PC reste utilisable.)"
    $debut = Get-Date
    $sortie = Lancer-Admin "Write-Output '=== SFC ==='; cmd /u /c 'sfc /scannow'; Write-Output '=== DISM ==='; DISM /Online /Cleanup-Image /RestoreHealth; Write-Output '=== SFC2 ==='; cmd /u /c 'sfc /verifyonly'" 3600
    if ($sortie -eq 'REFUS') { "ÉCHEC : la permission administrateur a été refusée : rien n'a été réparé."; exit 1 }
    if ($sortie -eq 'TROP LONG') { "ÉCHEC À VÉRIFIER : la réparation dure plus d'une heure ; elle continue peut-être en arrière-plan. Redemande « diagnostic Windows » plus tard."; exit 1 }
    $txt = $sortie -replace "`0", ''
    $min = [math]::Round(((Get-Date) - $debut).TotalMinutes)
    $sfc = if ($txt -match '(?s)=== SFC ===(.*?)=== DISM') { $Matches[1] } else { '' }
    $dism = if ($txt -match '(?s)=== DISM ===(.*?)=== SFC2') { $Matches[1] } else { '' }
    $sfc2 = if ($txt -match '(?s)=== SFC2 ===(.*)$') { $Matches[1] } else { '' }
    $ok1 = $sfc -match "(?i)aucune violation|did not find any integrity|a trouvé des fichiers endommagés et les a réparés|found corrupt files and successfully repaired"
    $ko1 = $sfc -match "(?i)certains d.entre eux n.ont pas pu|unable to fix some|n.a pas pu effectuer|could not perform"
    $okD = $dism -match "(?i)opération de restauration s.est terminée correctement|restore operation completed successfully|L.opération a réussi|operation completed successfully"
    $ok2 = $sfc2 -match "(?i)aucune violation|did not find any integrity"
    "- sfc : $(if ($ok1) { 'terminé' } elseif ($ko1) { 'a trouvé des fichiers abîmés qu''il n''a pas tous pu réparer' } else { 'verdict illisible' })"
    "- DISM : $(if ($okD) { 'image de Windows réparée / saine' } else { 'verdict illisible ou échec' })"
    "- contrôle final (sfc /verifyonly) : $(if ($ok2) { 'aucune violation' } else { 'encore des problèmes, ou verdict illisible' })"
    if ($ok2) { "FAIT : fichiers système réparés et vérifiés en $min min (contrôle final : aucune violation). Redémarre le PC pour finir." }
    else { "ÉCHEC : après $min min, le contrôle final n'est pas propre. Redémarre le PC puis redemande « répare les fichiers système » (une 2e passe suffit souvent)." }
    exit 0
}
"ERREUR : action inconnue « $Action » (diagnostic, reparer-reseau, relancer-service, reparer-systeme)"; exit 1
