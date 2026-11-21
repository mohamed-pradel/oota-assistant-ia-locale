# Capture d'écran (21/11/2026, session de test B : « fais une capture d'écran » partait chez Goose avec la fiche PowerToys ; aucun outil).
#   capture-ecran.ps1 [-Delai 3] [-Dossier <dossier>] [-Ouvrir]
# Le délai laisse le temps d'afficher la fenêtre à capturer. Tous les écrans sont pris. Le fichier est relu (taille, dimensions).
# Sortie : « FAIT : capture enregistrée et vérifiée : <chemin> (1920 x 1080, 245 Ko) » ou « ÉCHEC : … ».
param([int]$Delai = 3, [string]$Dossier = '', [switch]$Ouvrir)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not $Dossier) { $Dossier = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Captures oOTA' }
try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    if (-not (Test-Path $Dossier)) { New-Item -ItemType Directory -Force $Dossier | Out-Null }
    if ($Delai -gt 0) { Start-Sleep -Seconds $Delai }
    $zone = [Windows.Forms.SystemInformation]::VirtualScreen
    $img = New-Object Drawing.Bitmap $zone.Width, $zone.Height
    $g = [Drawing.Graphics]::FromImage($img)
    $g.CopyFromScreen($zone.Left, $zone.Top, 0, 0, $img.Size)
    $f = Join-Path $Dossier ("capture $(Get-Date -Format 'yyyy-MM-dd HH''h''mm''m''ss').png")
    $img.Save($f, [Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $img.Dispose()
    $relu = [Drawing.Image]::FromFile($f); $l = $relu.Width; $h = $relu.Height; $relu.Dispose()
    $ko = [math]::Round((Get-Item -LiteralPath $f).Length / 1KB)
    if ($ko -le 0 -or $l -le 0) { "ÉCHEC : le fichier de la capture est vide ($f)"; exit 1 }
    "FAIT : capture enregistrée et vérifiée : $f ($l x $h, $ko Ko)"
    if ($Ouvrir) { Start-Process -FilePath $f; "OUVERT : $f" }
} catch { "ÉCHEC : la capture n'a pas pu être prise ($($_.Exception.Message))"; exit 1 }
