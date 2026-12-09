# modules\pieces-jointes.ps1 : donner un fichier à oOTA dans la conversation (02/12/2026, demande de l'utilisateur : « trouver une solution
# pour envoyer des fichiers directement dans la conversation »). Il ne savait pas comment lui donner un PDF, et rien ne le disait.
# Trois façons, toutes dans la fenêtre :
#   - glisser le fichier depuis l'explorateur sur la fenêtre : Windows Terminal écrit son chemin sur la ligne (un « collage ») ;
#   - !fichier : la fenêtre Windows « Ouvrir » pour le choisir ;
#   - Alt+V : colle un fichier copié (clic droit > Copier) ou une IMAGE copiée (capture d'écran Win+Maj+S, enregistrée dans
#     %LOCALAPPDATA%\oOTA\collages, gardée 7 jours).
# Un fichier donné SEUL (sans autre demande) : oOTA dit qu'elle l'a reçu (nom, type, taille) et propose quoi en faire (1 à 5).
# Ensuite, « 1 », « résume-le », « c'est quand la date limite dedans ? »… portent sur ce fichier (le « fichier joint », 30 min).

$script:fichierJoint = $null; $script:jointDepuis = $null
$script:dossierCollages = Join-Path $env:LOCALAPPDATA 'oOTA\collages'
$reExtTexteJoint = '\.(pdf|docx|txt|md|csv|html?)$'
# les chemins COMPLETS de fichiers qui existent, écrits dans la demande (entre guillemets ou non : un dépôt les écrit tels quels)
function Fichiers-Deposes([string]$q) {
    $vus = New-Object Collections.ArrayList
    foreach ($m in [regex]::Matches($q, '"([A-Za-z]:\\[^"\r\n]+)"|«\s*([A-Za-z]:\\[^»\r\n]+?)\s*»|([A-Za-z]:\\(?:(?!\s+[A-Za-z]:\\)[^"\r\n«»])+)')) {
        $c = @($m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value | Where-Object { $_ })[0]
        $c = $c.TrimEnd(' ', '.', ',', ';', ':', ')', '?', '!')
        while ($c -and -not (Test-Path -LiteralPath $c -PathType Leaf)) { $i = $c.LastIndexOf(' '); if ($i -lt 3) { $c = $null; break }; $c = $c.Substring(0, $i).TrimEnd(' ', '.', ',', ';', ':') }
        if ($c -and $vus -notcontains $c) { [void]$vus.Add($c) }
    }
    return @($vus)
}
# ce qui reste de la demande sans les chemins (et sans les petits mots qui accompagnent un dépôt : « voilà », « tiens »…)
function Reste-Sans-Fichiers([string]$q, $chemins) {
    $r = $q
    foreach ($c in $chemins) { $r = $r.Replace("`"$c`"", ' ').Replace("« $c »", ' ').Replace($c, ' ') }
    $r = $r -replace '(?i)^\W*(voil[àa]|voici|tiens|le voil[àa]|la voil[àa]|c.est (lui|elle|[çc]a)|ok|alors)\W*$', ''
    return ($r -replace '[\s«»"]+', ' ').Trim(' ', ':', ',', '.')
}
function Genre-Fichier([string]$c) {
    $x = [IO.Path]::GetExtension($c).ToLower()
    if ($x -match '^\.(png|jpe?g|jfif|bmp|gif|tiff?|webp|heic)$') { return 'image' }
    if ($x -eq '.pdf') { return 'pdf' }
    if ($x -match '^\.(docx|txt|md|csv|html?)$') { return 'texte' }
    return 'autre'
}
function Taille-Lisible([long]$o) { if ($o -ge 1MB) { '{0:N1} Mo' -f ($o / 1MB) } elseif ($o -ge 1KB) { '{0:N0} Ko' -f ($o / 1KB) } else { "$o octets" } }
# « J'ai reçu … : que veux-tu que j'en fasse ? » (écrit par le code)
function Texte-Joint([string]$c) {
    $f = Get-Item -LiteralPath $c; $g = Genre-Fichier $c
    $type = switch ($g) { 'image' { 'image' } 'pdf' { 'PDF' } 'texte' { "document $($f.Extension.TrimStart('.').ToUpper())" } default { "fichier $($f.Extension.TrimStart('.').ToUpper())" } }
    $t = "j'ai bien reçu « $($f.Name) » ($type, $(Taille-Lisible $f.Length)). Que veux-tu que j'en fasse ?"
    if ($g -eq 'autre') { return "$t Je ne lis pas ce genre de fichier, mais je peux l'ouvrir, le déplacer, le renommer, le compresser ou le convertir : dis-moi quoi." }
    $lignes = if ($g -eq 'image') { @('1. lire le texte écrit dessus (copié pour toi)', '2. te le lire à voix haute', '3. corriger les fautes de ce texte') }
              else { @('1. le résumer', '2. afficher tout son texte (copié pour toi)', '3. te le lire à voix haute', '4. corriger ses fautes') }
    return "$t`n$($lignes -join "`n")`nOu pose-moi directement une question dessus (par exemple « c'est quand la date limite ? »)."
}
function Joint-Actif { $script:fichierJoint -and $script:jointDepuis -and ((Get-Date) - $script:jointDepuis).TotalMinutes -lt 30 -and (Test-Path -LiteralPath $script:fichierJoint) }
function Joindre([string]$c) { $script:fichierJoint = $c; $script:jointDepuis = Get-Date }
# une demande qui parle du fichier joint (sans en nommer un autre)
$reParleDuJoint = "(?i)\b(dedans|dans (ce|le|ton|mon) (fichier|document|pdf|texte|courrier|contrat|doc)|ce (fichier|document|pdf|texte|courrier|contrat|doc)|cette (image|photo|capture|facture|lettre)|l.image|la photo|la capture|le (pdf|document|fichier|courrier|contrat|doc)|il (dit|parle|explique)|elle (dit|parle)|y est [eé]crit|est[- ]il [eé]crit|r[eé]sume[- ](le|la|moi[- ](le|la))|lis[- ](le|la|moi[- ](le|la))|traduis[- ](le|la)|corrige[- ](le|la))\b"
# la demande à faire pour un choix du menu (1, 2, 3…), selon le genre du fichier ; $null si ce n'est pas un choix
function Demande-Pour-Choix([string]$q, [string]$c) {
    if ($q -notmatch '^\W*(\d)\W*$') { return $null }
    $n = [int]$Matches[1]; $g = Genre-Fichier $c
    $actions = if ($g -eq 'image') { @('texte', 'voix', 'fautes') } else { @('resume', 'texte', 'voix', 'fautes') }
    if ($n -lt 1 -or $n -gt $actions.Count) { return $null }
    switch ($actions[$n - 1]) {
        'resume' { return "résume le document « $c »" }
        'texte'  { return "extrais le texte du scan « $c »" }
        'voix'   { return "lis-moi à voix haute le texte du scan « $c »" }
        'fautes' { return "!fautes-du-fichier « $c »" }
    }
}
# 4 (ou 3 pour une image) : corriger les fautes du texte du fichier (le fichier n'est pas modifié ; le texte corrigé est copié)
function Repondre-Fautes-Fichier([string]$c) {
    $t = if ((Genre-Fichier $c) -eq 'texte' -and $c -notmatch '\.pdf$') { Lire-Document $c } else { Lire-Texte-Image $c }
    if ($t -match '^ÉCHEC : (.*)') { return $Matches[1] }
    $texte = (@($t -split "`r?`n" | Select-Object -Skip 1 | Where-Object { $_ -notmatch '^\[page \d+\]$|^\[… COUPÉ' }) -join "`n").Trim()
    if (-not $texte) { return "je n'ai trouvé aucun texte dans « $(Split-Path $c -Leaf) »." }
    $coupe = ''; if ($texte.Length -gt 6000) { $texte = $texte.Substring(0, 6000); $coupe = ' (seulement les 6 000 premiers caractères : il est long)' }
    $r = Corriger-Texte-Rapide $texte
    if ($r.texte -ceq $texte) { return "je n'ai trouvé aucune faute dans « $(Split-Path $c -Leaf) »$coupe (vérifié par $($r.source))." }
    try { Set-Clipboard -Value $r.texte } catch {}
    $ch = @(Mots-Changes $texte $r.texte | Where-Object { $_ })
    "voici le texte de « $(Split-Path $c -Leaf) » corrigé$coupe ($($r.source)) ; le fichier n'est pas modifié, le texte corrigé est copié (Ctrl+V) :`n`n$($r.texte)$(if ($ch.Count -and $ch.Count -le 25) { "`n`nCorrections : " + (($ch | ForEach-Object { "« $_ »" -replace ' -> ', ' » → « ' }) -join ', ') })"
}
# !fichier : la fenêtre Windows « Ouvrir » (au premier plan), le dossier de départ = Téléchargements
function Choisir-Fichier {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $d = New-Object Windows.Forms.OpenFileDialog
        $d.Title = 'oOTA : choisis le fichier à me donner'
        $d.Filter = 'Documents et images|*.pdf;*.docx;*.txt;*.md;*.csv;*.html;*.htm;*.png;*.jpg;*.jpeg;*.bmp;*.gif;*.tif;*.tiff;*.webp;*.heic|Tous les fichiers|*.*'
        $dl = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
        if ($dl -and (Test-Path $dl)) { $d.InitialDirectory = $dl }
        $f = New-Object Windows.Forms.Form; $f.TopMost = $true; $f.ShowInTaskbar = $false; $f.WindowState = 'Minimized'
        $r = $d.ShowDialog($f); $f.Dispose()
        if ($r -eq [Windows.Forms.DialogResult]::OK) { return $d.FileName }
    } catch {}
    return $null
}
# Alt+V : un fichier copié dans l'explorateur, sinon une image copiée (enregistrée) ; $null si le presse-papiers n'a ni l'un ni l'autre
function Coller-Fichier {
    try { $l = @(Get-Clipboard -Format FileDropList -ErrorAction Stop | ForEach-Object { $_.FullName } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }); if ($l.Count) { return $l[0] } } catch {}
    try {
        $img = Get-Clipboard -Format Image -ErrorAction Stop
        if ($img) {
            New-Item -ItemType Directory -Force $script:dossierCollages | Out-Null
            Get-ChildItem $script:dossierCollages -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | Remove-Item -ErrorAction SilentlyContinue   # (ses propres copies seulement)
            $c = Join-Path $script:dossierCollages ("image collée " + (Get-Date -Format 'yyyy-MM-dd HH-mm-ss') + '.png')
            $img.Save($c, [Drawing.Imaging.ImageFormat]::Png); $img.Dispose()
            return $c
        }
    } catch {}
    return $null
}
