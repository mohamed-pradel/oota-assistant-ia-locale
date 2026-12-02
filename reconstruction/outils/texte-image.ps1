# texte-image.ps1 (02/12/2026, chantier 5, demande de l'utilisateur : « je lui donne une image et il m'extrait le texte ») :
# lit le TEXTE d'une image (photo, capture d'écran, scan) ou d'un PDF scanné, avec la reconnaissance de texte intégrée à Windows
# (Windows.Media.Ocr, en français si la langue est installée : rien à télécharger, rien n'est envoyé sur Internet).
# Un PDF qui contient déjà du texte est lu directement (outils\lire-document.py) : plus juste et plus rapide qu'une reconnaissance.
# Pourquoi pas Tesseract (déjà sur ce PC pour outils\ocr-pdf.py) : il n'a que l'anglais ; installer le français demande les droits
# administrateur (dossier Program Files), alors que Windows connaît déjà fr-FR.
# Usage : outils\texte-image.ps1 -Fichier <chemin> [-MaxPages 30]
# Sortie : « TEXTE LU : <nom> (…) » puis le texte, ligne par ligne ; ou « ÉCHEC : <raison> ». Rien n'est modifié.
param([Parameter(Mandatory = $true)][string]$Fichier, [int]$MaxPages = 30)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
if (-not (Test-Path -LiteralPath $Fichier -PathType Leaf)) { Write-Output "ÉCHEC : fichier introuvable : $Fichier"; exit 1 }
$Fichier = (Resolve-Path -LiteralPath $Fichier).Path
$nom = Split-Path $Fichier -Leaf
$ext = [IO.Path]::GetExtension($Fichier).ToLower()
$images = '.png', '.jpg', '.jpeg', '.bmp', '.gif', '.tif', '.tiff', '.webp', '.heic', '.jfif'
if ($ext -ne '.pdf' -and $ext -notin $images) { Write-Output "ÉCHEC : « $nom » n'est ni une image ni un PDF (formats lus : $($images -join ' '), .pdf)"; exit 1 }

# --- reconnaissance de texte de Windows (WinRT depuis PowerShell 5.1 : chaque appel asynchrone est attendu avec AsTask) ---------
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
$null = [Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Attendre($op, [type]$type) { $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op)); [void]$t.Wait(-1); $t.Result }
$moteur = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language 'fr-FR'))
if (-not $moteur) { $moteur = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages() }
if (-not $moteur) { Write-Output "ÉCHEC : la reconnaissance de texte de Windows n'est pas disponible (Paramètres > Heure et langue > Langue : ajouter « Français » avec la reconnaissance optique)"; exit 1 }
function Lire-Image([string]$chemin) {
    $f = Attendre ([Windows.Storage.StorageFile]::GetFileFromPathAsync($chemin)) ([Windows.Storage.StorageFile])
    $flux = Attendre ($f.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    try {
        $dec = Attendre ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($flux)) ([Windows.Graphics.Imaging.BitmapDecoder])
        # une photo de téléphone (4 000 px et plus) dépasse la taille que le moteur accepte : elle est réduite, proportions gardées
        $max = [Windows.Media.Ocr.OcrEngine]::MaxImageDimension
        $w = $dec.PixelWidth; $h = $dec.PixelHeight
        if ($w -gt $max -or $h -gt $max) {
            $k = [math]::Min($max / $w, $max / $h)
            $tr = New-Object Windows.Graphics.Imaging.BitmapTransform
            $tr.ScaledWidth = [uint32][math]::Floor($w * $k); $tr.ScaledHeight = [uint32][math]::Floor($h * $k)
            $bmp = Attendre ($dec.GetSoftwareBitmapAsync([Windows.Graphics.Imaging.BitmapPixelFormat]::Bgra8, [Windows.Graphics.Imaging.BitmapAlphaMode]::Premultiplied, $tr, [Windows.Graphics.Imaging.ExifOrientationMode]::RespectExifOrientation, [Windows.Graphics.Imaging.ColorManagementMode]::DoNotColorManage)) ([Windows.Graphics.Imaging.SoftwareBitmap])
        } else {
            $bmp = Attendre ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        }
        $res = Attendre ($moteur.RecognizeAsync($bmp)) ([Windows.Media.Ocr.OcrResult])
        return @($res.Lines | ForEach-Object { $_.Text })
    } finally { $flux.Dispose() }
}

try {
    if ($ext -eq '.pdf') {
        $py = (Get-Command python -ErrorAction SilentlyContinue).Source
        if (-not $py) { Write-Output "ÉCHEC : Python est introuvable pour ouvrir le PDF (installer.ps1 l'installe)"; exit 1 }
        # 1. un PDF avec du texte : lu tel quel
        $lu = ((& $py -E -P (Join-Path $PSScriptRoot 'lire-document.py') $Fichier 60000 2>&1 | ForEach-Object { "$_" }) -join "`n")
        if ($lu -notmatch 'PDF SCANN' -and $lu -match '^DOCUMENT : ') { Write-Output ("TEXTE LU : $nom (texte du PDF, lu directement)`n" + ($lu -replace '^DOCUMENT : [^\n]*\n', '')); exit 0 }
        # 2. un PDF scanné : chaque page devient une image, lue par Windows
        $tmp = Join-Path $env:TEMP ("oota-texte-image-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
        New-Item -ItemType Directory -Force $tmp | Out-Null
        try {
            $code = "import pymupdf,sys,os`nd=pymupdf.open(sys.argv[1])`nn=min(d.page_count,int(sys.argv[3]))`nfor i in range(n): d[i].get_pixmap(dpi=200).save(os.path.join(sys.argv[2],'p%03d.png'%(i+1)))`nprint(d.page_count)"
            $total = [int]((& $py -E -c $code $Fichier $tmp $MaxPages 2>$null) | Select-Object -Last 1)
            $pages = @(Get-ChildItem $tmp -Filter 'p*.png' | Sort-Object Name)
            if (-not $pages.Count) { Write-Output "ÉCHEC : impossible de transformer les pages de « $nom » en images"; exit 1 }
            $sortie = New-Object Text.StringBuilder
            $i = 0
            foreach ($p in $pages) { $i++; [void]$sortie.AppendLine("[page $i]"); foreach ($l in (Lire-Image $p.FullName)) { [void]$sortie.AppendLine($l) } }
            $reste = if ($total -gt $pages.Count) { " ; seules les $($pages.Count) premières pages sur $total" } else { '' }
            Write-Output "TEXTE LU : $nom ($($pages.Count) pages, PDF scanné, reconnaissance de texte de Windows, $($moteur.RecognizerLanguage.LanguageTag)$reste)"
            Write-Output $sortie.ToString().TrimEnd()
        } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        exit 0
    }
    $lignes = @(Lire-Image $Fichier)
    if (-not $lignes.Count) { Write-Output "TEXTE LU : $nom (aucun texte reconnu dans l'image)"; exit 0 }
    Write-Output "TEXTE LU : $nom ($($lignes.Count) lignes, reconnaissance de texte de Windows, $($moteur.RecognizerLanguage.LanguageTag))"
    $lignes | ForEach-Object { Write-Output $_ }
} catch { Write-Output "ÉCHEC : lecture impossible de « $nom » : $($_.Exception.Message)"; exit 1 }
