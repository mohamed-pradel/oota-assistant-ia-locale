# Imprimante (idée n°66, 21/11/2026) : état et file d'attente, imprimer un fichier, débloquer une file d'attente coincée.
#   imprimante.ps1 etat                          -> imprimantes (vraies / virtuelles), celle par défaut, état, documents en attente (lecture seule)
#   imprimante.ps1 imprimer <fichier> [imprimante] [copies]
#        PDF, Word .docx, texte, image : chaque page est rendue en image puis envoyée par oOTA (aucune fenêtre, aucun logiciel requis).
#        « Microsoft Print to PDF » : le PDF est enregistré directement dans Documents (pas de fenêtre « Enregistrer sous »).
#   imprimante.ps1 debloquer [imprimante]        -> supprime les documents coincés (après l'accord), relance le service d'impression si besoin
# Preuve (verdict_ok) : « ENVOYÉ : … » seulement si l'impression est partie sans erreur (vue dans la file d'attente ou fichier PDF relu) ;
# « FAIT : … » seulement si la file d'attente est vraiment vide après le déblocage.
# Arguments « nom=valeur » (fichier=…, imprimante=…, copies=…, sortiepdf=… pour les tests) : un argument vide ne décale jamais les autres.
param([string]$Action = 'etat', [Parameter(ValueFromRemainingArguments = $true)][string[]]$Reste)
$ErrorActionPreference = 'Continue'
$Fichier = ''; $Imprimante = ''; $Copies = 1; $SortiePdf = ''
foreach ($a in @($Reste)) {
    if ($a -match '^(fichier|imprimante|copies|sortiepdf)=(.*)$') { $v = $Matches[2].Trim().Trim('"', "'"); switch ($Matches[1]) { 'fichier' { $Fichier = $v } 'imprimante' { $Imprimante = $v } 'copies' { if ($v -match '^\d+$') { $Copies = [int]$v } } 'sortiepdf' { $SortiePdf = $v } } }
    elseif ($a -and -not $Fichier -and $Action -eq 'imprimer') { $Fichier = $a } elseif ($a -and -not $Imprimante) { $Imprimante = $a }
}
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$Action = $Action.ToLower().Trim() -replace 'é', 'e'
$reVirtuelle = '(?i)print to pdf|xps|fax|onenote|pdf|send to|envoyer vers'
$projet = Split-Path $PSScriptRoot

function Imprimantes { @(Get-Printer -ErrorAction SilentlyContinue) }
function Par-Defaut { try { (Get-CimInstance Win32_Printer -Filter 'Default=TRUE' -ErrorAction Stop | Select-Object -First 1).Name } catch { '' } }
function Choisir([string]$nom) {
    $toutes = Imprimantes
    if (-not $nom) { $d = Par-Defaut; return @($toutes | Where-Object { $_.Name -eq $d })[0] }
    $n = $nom.ToLower()
    $x = @($toutes | Where-Object { $_.Name.ToLower() -eq $n }); if ($x.Count) { return $x[0] }
    $x = @($toutes | Where-Object { $_.Name.ToLower().Contains($n) -or ($n -match '^(pdf|en pdf)$' -and $_.Name -match '(?i)print to pdf') }); if ($x.Count) { return $x[0] }
    return $null
}
function Etat-Texte($st) { switch ("$st") { 'Normal' { 'prête' } 'Error' { 'EN ERREUR' } 'Offline' { 'HORS LIGNE (éteinte ou débranchée ?)' } 'PaperOut' { 'PLUS DE PAPIER' } 'PaperJam' { 'BOURRAGE PAPIER' } 'Paused' { 'EN PAUSE' } 'TonerLow' { 'encre / toner presque vide' } default { "$st" } } }
function Travaux([string]$nom) { @(Get-PrintJob -PrinterName $nom -ErrorAction SilentlyContinue) }

if ($Action -eq 'etat') {
    $toutes = Imprimantes; $def = Par-Defaut
    $spool = Get-Service Spooler -ErrorAction SilentlyContinue
    "Service d'impression de Windows : $(if ($spool.Status -eq 'Running') { 'en marche' } else { "ARRÊTÉ ($($spool.Status))" })"
    if (-not $toutes.Count) { "AUCUNE IMPRIMANTE installée. Pour en ajouter une : Paramètres > Bluetooth et appareils > Imprimantes et scanners > Ajouter un appareil."; exit 0 }
    $vraies = @($toutes | Where-Object { $_.Name -notmatch $reVirtuelle -and $_.DriverName -notmatch $reVirtuelle })
    foreach ($i in $toutes) {
        $t = @(Travaux $i.Name)
        $genre = if ($i.Name -match $reVirtuelle -or $i.DriverName -match $reVirtuelle) { 'virtuelle, ne sort pas de papier' } else { 'vraie imprimante' }
        "- $($i.Name)$(if ($i.Name -eq $def) { ' (PAR DÉFAUT)' }) : $(Etat-Texte $i.PrinterStatus) ; $genre ; $($t.Count) document(s) en attente"
        foreach ($j in $t | Select-Object -First 5) { "    · $($j.DocumentName) ($($j.TotalPages) p., $(if ("$($j.JobStatus)" -match 'Error|Blocked|Paused|Offline|PaperOut') { 'BLOQUÉ : ' + $j.JobStatus } elseif ($j.JobStatus) { $j.JobStatus } else { 'en attente' }), envoyé le $($j.SubmittedTime.ToString('dd/MM HH:mm')))" }
    }
    if (-not $vraies.Count) { "Il n'y a AUCUNE vraie imprimante installée (seulement des imprimantes virtuelles). Pour en ajouter une : allume-la, puis Paramètres > Bluetooth et appareils > Imprimantes et scanners > Ajouter un appareil." }
    exit 0
}

if ($Action -eq 'imprimer') {
    if (-not $Fichier) { "ÉCHEC : dis-moi quel fichier imprimer (son nom ou son chemin)."; exit 1 }
    $imp = Choisir $Imprimante
    if (-not $imp) { "ÉCHEC : imprimante « $(if ($Imprimante) { $Imprimante } else { 'par défaut' }) » introuvable. Imprimantes installées : $((Imprimantes | ForEach-Object { $_.Name }) -join ', ')"; exit 1 }
    if ("$($imp.PrinterStatus)" -match 'Offline|Error|PaperOut|PaperJam') { "ÉCHEC : l'imprimante « $($imp.Name) » est $(Etat-Texte $imp.PrinterStatus) : rien n'a été envoyé. Vérifie-la, puis redemande-moi."; exit 1 }
    $tmp = Join-Path $env:TEMP ("oota-impr-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $env:PYTHONIOENCODING = 'utf-8'
    $ancien = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.Encoding]::UTF8
    try { $r = (& python -E -P (Join-Path $PSScriptRoot 'convertir-fichier.py') rendre $Fichier $tmp 2>&1 | ForEach-Object { "$_" }) } finally { [Console]::OutputEncoding = $ancien }
    if (($r -join "`n") -notmatch '(?m)^PAGES : (\d+)') { ($r -join "`n"); Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; exit 1 }
    $source = (($r | Where-Object { $_ -match '^FICHIER : ' }) -replace '^FICHIER : ', '') | Select-Object -First 1
    $pages = @(Get-ChildItem -LiteralPath $tmp -Filter 'page-*.png' | Sort-Object Name | ForEach-Object { $_.FullName })
    Add-Type -AssemblyName System.Drawing
    $doc = New-Object System.Drawing.Printing.PrintDocument
    $doc.PrinterSettings.PrinterName = $imp.Name
    $doc.DocumentName = "oOTA - $(Split-Path $source -Leaf)"
    $doc.PrinterSettings.Copies = [math]::Max(1, [math]::Min(50, $Copies))
    # les pages rendues ont déjà leurs marges : celles de l'imprimante restent petites (0,2 pouce), sinon tout est réduit deux fois
    $doc.DefaultPageSettings.Margins = New-Object System.Drawing.Printing.Margins(20, 20, 20, 20)
    $versPdf = $imp.Name -match '(?i)print to pdf'
    if ($versPdf) {
        if (-not $SortiePdf) { $SortiePdf = Join-Path ([Environment]::GetFolderPath('MyDocuments')) ("Impression oOTA - $([IO.Path]::GetFileNameWithoutExtension($source)) - $(Get-Date -Format 'yyyy-MM-dd HH''h''mm').pdf") }
        $doc.PrinterSettings.PrintToFile = $true; $doc.PrinterSettings.PrintFileName = $SortiePdf
    }
    $script:iPage = 0
    $doc.add_PrintPage({ param($s, $e)
        $img = [System.Drawing.Image]::FromFile($pages[$script:iPage])
        try {
            $zone = $e.MarginBounds
            $k = [math]::Min($zone.Width / $img.Width, $zone.Height / $img.Height)
            $l = [int]($img.Width * $k); $h = [int]($img.Height * $k)
            $e.Graphics.DrawImage($img, [int]($zone.X + ($zone.Width - $l) / 2), [int]($zone.Y + ($zone.Height - $h) / 2), $l, $h)
        } finally { $img.Dispose() }
        $script:iPage++
        $e.HasMorePages = $script:iPage -lt $pages.Count
    })
    $avant = @(Travaux $imp.Name | ForEach-Object { $_.Id })
    try { $doc.Print() } catch { "ÉCHEC : l'impression a été refusée par Windows ($($_.Exception.Message))."; Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue; exit 1 }
    # Preuve : le document apparaît dans la file d'attente (ou en est déjà sorti), ou le PDF est écrit et relisible
    $vu = $false
    for ($i = 0; $i -lt 30 -and -not $vu; $i++) {
        Start-Sleep -Milliseconds 500
        if ($versPdf) { $vu = (Test-Path -LiteralPath $SortiePdf) -and (Get-Item -LiteralPath $SortiePdf).Length -gt 1000 }
        else { $vu = [bool](@(Travaux $imp.Name | Where-Object { $_.Id -notin $avant -and $_.DocumentName -like 'oOTA*' }).Count) }
    }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    if ($versPdf) {
        if ($vu) { "ENVOYÉ : $($pages.Count) page(s) de « $(Split-Path $source -Leaf) » imprimée(s) en PDF, fichier vérifié : $SortiePdf" } else { "ÉCHEC : le PDF n'a pas été écrit ($SortiePdf)." }
    } elseif ($vu) { "ENVOYÉ : $($pages.Count) page(s) de « $(Split-Path $source -Leaf) » envoyée(s) à « $($imp.Name) »$(if ($Copies -gt 1) { " en $Copies exemplaires" }), vues dans la file d'attente. Si rien ne sort : « l'imprimante est bloquée »." }
    else { "ENVOYÉ À VÉRIFIER : $($pages.Count) page(s) parties vers « $($imp.Name) » sans erreur, mais je ne les ai pas vues passer dans la file d'attente (elles sont peut-être déjà imprimées). Regarde si la feuille est sortie." }
    exit 0
}

if ($Action -eq 'debloquer') {
    $cibles = if ($Imprimante) { @(Choisir $Imprimante) | Where-Object { $_ } } else { Imprimantes }
    if (-not @($cibles).Count) { "ÉCHEC : imprimante « $Imprimante » introuvable."; exit 1 }
    $avant = @(foreach ($i in $cibles) { Travaux $i.Name })
    $spool = Get-Service Spooler -ErrorAction SilentlyContinue
    if (-not $avant.Count -and $spool.Status -eq 'Running') { "RIEN À DÉBLOQUER : aucun document en attente, le service d'impression est en marche. Si l'imprimante n'imprime pas : vérifie qu'elle est allumée, branchée (ou sur le même Wi-Fi), et qu'elle a du papier."; exit 0 }
    foreach ($j in $avant) { try { Remove-PrintJob -InputObject $j -ErrorAction Stop } catch {} }
    Start-Sleep -Seconds 2
    $manque = @(foreach ($i in $cibles) { Travaux $i.Name })
    if ($manque.Count -or $spool.Status -ne 'Running') {
        # Documents qui ne partent pas : on relance le service d'impression et on vide son dossier (droits administrateur : une fenêtre s'ouvre)
        "- $($manque.Count) document(s) résistent : je relance le service d'impression (Windows demande la permission administrateur : clique sur « Oui »)."
        $f = Join-Path $env:TEMP "oota_spool_$PID.txt"; Remove-Item $f -ErrorAction SilentlyContinue
        $interne = "Stop-Service Spooler -Force; Remove-Item `"$env:SystemRoot\System32\spool\PRINTERS\*`" -Force -ErrorAction SilentlyContinue; Start-Service Spooler; 'ok' | Set-Content '$f'"
        $cmd = "try { Start-Process powershell -Verb RunAs -WindowStyle Hidden -ErrorAction Stop -ArgumentList '-NoProfile','-Command','$($interne -replace "'", "''")' } catch { exit 1 }"
        $lanceur = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @('-NoProfile', '-Command', $cmd)
        $limite = (Get-Date).AddSeconds(90); $refus = $false
        while ((Get-Date) -lt $limite -and -not (Test-Path $f)) { if ($lanceur.HasExited -and $lanceur.ExitCode -ne 0) { $refus = $true; break }; Start-Sleep -Milliseconds 500 }
        Remove-Item $f -ErrorAction SilentlyContinue
        if ($refus) { "ÉCHEC : la permission administrateur a été refusée : $($manque.Count) document(s) toujours coincé(s)."; exit 1 }
        Start-Sleep -Seconds 2
        $manque = @(foreach ($i in $cibles) { Travaux $i.Name }); $spool = Get-Service Spooler
    }
    if (-not $manque.Count -and $spool.Status -eq 'Running') { "FAIT : file d'attente vidée et vérifiée ($($avant.Count) document(s) supprimé(s)), service d'impression en marche. Tu peux relancer ton impression." }
    else { "ÉCHEC : $($manque.Count) document(s) encore en attente, service d'impression : $($spool.Status). Éteins puis rallume l'imprimante, puis redemande-moi." }
    exit 0
}
"ERREUR : action inconnue « $Action » (etat, imprimer, debloquer)"; exit 1
