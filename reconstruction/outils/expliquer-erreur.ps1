# Expliquer un message d'erreur (idée n°65, 21/11/2026) : les FAITS, pas la mémoire d'un modèle.
#   expliquer-erreur.ps1 -Texte "<message copié-collé>"
#   expliquer-erreur.ps1 -Image <capture.png>          (texte lu par la reconnaissance de texte de Windows, en français)
#   expliquer-erreur.ps1 -Ecran [-Delai 3]              (capture de l'écran maintenant, puis lecture)
#   expliquer-erreur.ps1 -DerniereCapture               (la capture d'écran la plus récente : Images\Captures oOTA, Images\Screenshots)
# Sortie : TEXTE LU, CODES (décodés par Windows : certutil -error), PISTES (règles connues + action d'oOTA qui répare),
# JOURNAL (la même erreur vue récemment dans le journal de Windows). Lecture seule : rien n'est modifié.
param([string]$Texte = '', [string]$FichierTexte = '', [string]$Image = '', [switch]$Ecran, [switch]$DerniereCapture, [int]$Delai = 3)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
# -FichierTexte : un long message collé (plusieurs lignes, guillemets) passe par un fichier UTF-8 plutôt que par la ligne de commande
if ($FichierTexte -and (Test-Path -LiteralPath $FichierTexte)) { $Texte = [IO.File]::ReadAllText($FichierTexte, [Text.Encoding]::UTF8) }

function Lire-Image([string]$chemin) {
    # Reconnaissance de texte de Windows (Windows.Media.Ocr), langue de l'utilisateur : rien à installer
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
    $null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
    $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
    $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
    $attendre = { param($op, [Type]$t) $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); [void]$task.Wait(-1); $task.Result }
    $f = & $attendre ([Windows.Storage.StorageFile]::GetFileFromPathAsync((Resolve-Path -LiteralPath $chemin).Path)) ([Windows.Storage.StorageFile])
    $s = & $attendre ($f.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    $dec = & $attendre ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($s)) ([Windows.Graphics.Imaging.BitmapDecoder])
    $bmp = & $attendre ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
    $eng = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
    if (-not $eng) { throw "reconnaissance de texte indisponible" }
    $r = & $attendre ($eng.RecognizeAsync($bmp)) ([Windows.Media.Ocr.OcrResult])
    $s.Dispose()
    (@($r.Lines | ForEach-Object { $_.Text }) -join "`n")
}

$source = 'texte collé'
if ($DerniereCapture) {
    $dossiers = @((Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Captures oOTA'), (Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Screenshots'), (Join-Path ([Environment]::GetFolderPath('MyPictures')) "Captures d'écran"), [Environment]::GetFolderPath('Desktop'))
    $der = @(foreach ($d in $dossiers) { if (Test-Path -LiteralPath $d) { Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match '^\.(png|jpe?g|bmp)$' } } }) | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $der) { "ÉCHEC : je ne trouve aucune capture d'écran (Images\Captures oOTA, Images\Screenshots, Bureau). Colle-moi le texte de l'erreur, ou dis « explique l'erreur à l'écran »."; exit 1 }
    $Image = $der.FullName
}
if ($Ecran) {
    $cap = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'capture-ecran.ps1') -Delai $Delai 2>&1 | Out-String)
    if ($cap -notmatch 'vérifiée : (.+?\.png)') { "ÉCHEC : la capture de l'écran n'a pas marché ($($cap.Trim()))"; exit 1 }
    $Image = $Matches[1].Trim()
}
if ($Image) {
    if (-not (Test-Path -LiteralPath $Image)) { "ÉCHEC : image introuvable : $Image"; exit 1 }
    try { $Texte = Lire-Image $Image } catch { "ÉCHEC : je n'arrive pas à lire le texte de l'image ($($_.Exception.Message)). Colle-moi le texte de l'erreur."; exit 1 }
    $source = "capture $Image"
    if (-not $Texte.Trim()) { "ÉCHEC : je ne vois aucun texte sur l'image ($Image). Est-ce bien la fenêtre d'erreur ?"; exit 1 }
}
$Texte = $Texte.Trim()
if (-not $Texte) { "ÉCHEC : donne-moi le message d'erreur (copié-collé) ou une capture d'écran."; exit 1 }
$court = if ($Texte.Length -gt 1500) { $Texte.Substring(0, 1500) + ' […]' } else { $Texte }
"TEXTE LU ($source) :"
$court

# ---- codes : hexadécimaux (0x8007…), et nombres annoncés comme code d'erreur (« erreur 1603 », « code : 43 ») ----
$codes = New-Object System.Collections.Generic.List[string]
foreach ($m in [regex]::Matches($Texte, '\b0x[0-9A-Fa-f]{1,8}\b')) { if (-not $codes.Contains($m.Value.ToLower())) { $codes.Add($m.Value.ToLower()) } }
foreach ($m in [regex]::Matches($Texte, '(?i)\b(?:code|erreur|error|err|n°|no\.?)\s*(?:d.erreur\s*)?[:#n°]*\s*(-?\d{1,10})\b')) { $v = $m.Groups[1].Value; if ($v -notmatch '^(19|20)\d\d$' -and -not $codes.Contains($v)) { $codes.Add($v) } }
$oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
$decodes = @()
if ($codes.Count) {
    "CODES (décodés par Windows) :"
    foreach ($c in $codes | Select-Object -First 5) {
        $ancien = [Console]::OutputEncoding; try { [Console]::OutputEncoding = $oem } catch {}
        try { $cu = @(certutil -error $c 2>$null) } finally { try { [Console]::OutputEncoding = $ancien } catch {} }
        # le NOM vient de certutil (ERROR_ACCESS_DENIED) ; la PHRASE vient de .NET, dans la langue de Windows et avec les bons accents
        $nomSym = if ($cu.Count -and $cu[0] -match '\(([^)]*\b[A-Z][A-Z0-9_]{3,}\b[^)]*)\)') { $Matches[1] } else { '' }
        $w32 = $null
        if ($nomSym -match 'WIN32:\s*(\d+)') { $w32 = [int]$Matches[1] } elseif ($c -match '^\d+$') { $w32 = [int64]$c } elseif ($c -match '^0x8007([0-9a-f]{4})$') { $w32 = [Convert]::ToInt32($Matches[1], 16) }
        $msg = ''
        if ($null -ne $w32 -and $w32 -le [int]::MaxValue) { try { $msg = [ComponentModel.Win32Exception]::new([int]$w32).Message } catch {} }
        if ($msg -match '(?i)^(erreur|error) inconnue|unknown error') { $msg = '' }
        $inconnu = -not $nomSym -and -not $msg
        if ($inconnu) { "- $c : Windows n'a pas de description pour ce code (code propre au programme ou à Windows Update : à chercher sur Internet)" }
        else { "- $c : $nomSym$(if ($msg) { " = « $msg »" })"; $decodes += "$c $nomSym $msg" }
    }
}

# ---- à quel programme appartient le .exe nommé ? (08/12/2026 : « GXT177.exe » = le logiciel de la souris, installé sur le PC) ----
$exes = @([regex]::Matches($Texte, '(?i)\b([\w-]+)\.exe\b') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique -First 2)
if ($exes.Count) {
    $installes = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName })
    foreach ($e in $exes) {
        $cle = ($e -replace '[^A-Za-z0-9]', '').ToLower()
        $trouves = @($installes | Where-Object { ($cle.Length -ge 4 -and ($_.DisplayName -replace '[^A-Za-z0-9]', '').ToLower().Contains($cle)) -or ([string]$_.DisplayIcon) -match "(?i)\\$([regex]::Escape($e))\.exe\b" } | ForEach-Object { "installé sous le nom « $($_.DisplayName) »$(if ($_.Publisher) { " ($($_.Publisher))" })$(if ($_.InstallLocation) { ", dossier $($_.InstallLocation)" })" } | Select-Object -Unique -First 2)
        $p = Get-Process -Name $e -ErrorAction SilentlyContinue | Where-Object { $_.Path } | Select-Object -First 1
        if ($p) { $trouves += "en marche en ce moment : $($p.Path)$(if ($p.Description) { " = « $($p.Description) »" })" }
        if ($trouves.Count) { "PROGRAMME (identifié sur ce PC) : $e.exe : $($trouves -join ' ; ')" }
        else { "PROGRAMME : $e.exe : aucun programme installé ou en marche ne porte ce nom." }
    }
}

# ---- pistes connues -> ce qu'oOTA sait réparer (ses vrais outils) ----
$tout = ($Texte + ' ' + ($decodes -join ' ')).ToLower()
$pistes = [ordered]@{
    'ACCESS_DENIED|acc[eè]s refus|access is denied|permission (refus|denied)|0x80070005' = "droits insuffisants ou fichier utilisé par un autre programme : fermer le programme qui l'utilise, ou relancer en administrateur (clic droit > Exécuter en tant qu'administrateur)"
    'DISK_FULL|espace (disque )?insuffisant|not enough (disk )?space|disque (est )?plein|0x80070070|\b112\b' = "disque plein  : je peux le faire, dis-moi « nettoie mon PC »"
    'name_not_resolved|dns_probe|dns|0x800704cf|pas (de |d.acc[eè]s [àa] )?internet|no internet|err_internet_disconnected|network (is )?unreachable|connexion (a [eé]chou|impossible|refus)|timed? ?out' = "problème de réseau  : je peux le faire, dis-moi « répare le réseau »"
    '(msvcp|vcruntime|msvcr)\d+\w*\.dll|api-ms-win-crt' = "il manque les composants Visual C++ de Microsoft  : je peux le faire, dis-moi « installe Microsoft Visual C++ Redistributable »"
    '\.dll\b.{0,60}(introuvable|est manquant|missing|not found|was not found)|(introuvable|manquant|missing|not found).{0,60}\.dll\b' = "un fichier .dll manque : réinstaller le programme qui affiche l'erreur (je peux le faire, dis-moi « désinstalle » puis « installe » avec le nom du programme)"
    'install_failure|\b1603\b|\b1618\b|0x80070643' = "l'installation a échoué (souvent : une autre installation en cours, ou un reste d'ancienne version) : redémarrer le PC puis réessayer"
    '0x8024|windows update|0x800f0922|0x800f081f|0x80073712|composant (est )?(endommag|corrompu)|corrupt' = "Windows Update ou fichiers système abîmés  : je peux le faire, dis-moi « répare les fichiers système » (sfc + DISM)"
    'spooler|spouleur|impression|imprimante|printer' = "impression bloquée  : je peux le faire, dis-moi « débloque l'imprimante »"
    'traceback|exception|syntaxerror|nameerror|typeerror|is not recognized as|n.est pas reconnu|uncaught' = "erreur dans un programme ou un script (code)  : colle-moi le code et je le fais corriger"
    'critical_process_died|irql_not_less|page_fault|system_service_exception|video_tdr|dpc_watchdog|kernel|[eé]cran bleu|blue ?screen|whea|memory_management' = "écran bleu (plantage de Windows) : souvent un pilote ou la mémoire  ; je peux vérifier, dis-moi « diagnostic Windows » puis « santé du disque »"
    'certificat|certificate|ssl|err_cert|horloge|clock' = "certificat refusé : vérifier la date et l'heure du PC, puis réessayer"
    '\b404\b|not found.{0,20}(page|url)|page (introuvable|non trouv)' = "page web introuvable (le lien est faux ou la page a été retirée) : rien à réparer sur le PC"
    '\b(500|502|503|504)\b.{0,30}(server|serveur|gateway|unavailable|indisponible)|service unavailable' = "le site lui-même est en panne : rien à réparer sur le PC, réessayer plus tard"
}
$vues = @(foreach ($k in $pistes.Keys) { if ($tout -match "(?i)$k") { "- $($pistes[$k])" } })
if ($vues.Count) { "PISTES (règles connues d'oOTA ; une phrase « dis-moi « … » » est une réparation qu'oOTA sait faire) :"; $vues | Select-Object -First 3 }
else { "PISTES : aucune règle connue ne correspond : chercher le message exact sur Internet." }

# ---- la même erreur dans le journal de Windows (3 derniers jours) ----
$motsCles = @($codes | Select-Object -First 3) + @([regex]::Matches($Texte, '\b[\w-]+\.(dll|exe|sys)\b') | ForEach-Object { $_.Value } | Select-Object -First 2)
if ($motsCles.Count) {
    $ev = @(try { Get-WinEvent -FilterHashtable @{ LogName = 'Application', 'System'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-3) } -MaxEvents 3000 -ErrorAction Stop } catch { })
    $pareils = @($ev | Where-Object { $msg = $_.Message; @($motsCles | Where-Object { $msg -and $msg.ToLower().Contains($_.ToLower()) }).Count })
    if ($pareils.Count) {
        "JOURNAL DE WINDOWS (même code ou même fichier, 3 derniers jours) : $($pareils.Count) fois"
        $pareils | Select-Object -First 3 | ForEach-Object { $m = (($_.Message -split "`n")[0]).Trim(); if ($m.Length -gt 140) { $m = $m.Substring(0, 140) + '…' }; "- $($_.TimeCreated.ToString('dd/MM HH:mm')) $($_.ProviderName) : $m" }
    } else { "JOURNAL DE WINDOWS : rien de pareil ces 3 derniers jours." }
}
exit 0
