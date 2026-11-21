# Fabrique les icônes d'oOTA pour la console (20/11/2026, demande de l'utilisateur : « mettre directement les icônes d'oOTA dans le terminal »).
# Windows Terminal (1.22 et plus) affiche des images au format Sixel. Ce script :
#   1. fait dessiner chaque icône image\icones\<nom>.svg par Edge (sans fenêtre), fond transparent ;
#   2. la convertit en Sixel (couleurs réduites, bords adoucis sur le fond sombre du terminal) ;
#   3. l'enregistre dans image\icones\console\<nom>.six, lu par assistant.ps1 (fonction Icone-Console).
# À relancer seulement si un dessin de image\icones change.  Usage : outils\icones-console.ps1 [-Hauteur 20] [-Fond '12,12,12']
param([int]$Hauteur = 20, [string]$Fond = '12,12,12')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$racine = Split-Path -Parent $PSScriptRoot
$src = Join-Path $racine 'image\icones'; $dest = Join-Path $src 'console'
New-Item -ItemType Directory -Force $dest | Out-Null
$noms = @(Get-ChildItem $src -Filter '*.svg' | ForEach-Object BaseName) + 'logo'
$edge = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe').'(default)'
$tmp = Join-Path $env:TEMP "oota-icones-$PID"; New-Item -ItemType Directory -Force $tmp | Out-Null
$fb = @($Fond -split ',' | ForEach-Object { [int]$_ })
$e = [char]27

# 1. une seule page : les icônes en colonne, chacune dans un carré de $Hauteur px, dessinées à 4x puis réduites (bords nets)
$grand = $Hauteur * 4
$html = "<!DOCTYPE html><html><body style='margin:0;background:transparent'>" + (($noms | ForEach-Object {
    $f = if ($_ -eq 'logo') { Join-Path $racine 'image\logo-oota.svg' } else { Join-Path $src "$_.svg" }
    "<img src='file:///$($f -replace '\\','/' -replace ' ','%20')' style='display:block;width:${grand}px;height:${grand}px'>" }) -join '') + "</body></html>"
[IO.File]::WriteAllText("$tmp\p.html", $html, (New-Object Text.UTF8Encoding $false))
$png = "$tmp\p.png"
Start-Process $edge -ArgumentList '--headless=new', '--disable-gpu', '--allow-file-access-from-files', '--force-device-scale-factor=1', '--default-background-color=00000000', '--hide-scrollbars', "--screenshot=$png", "--window-size=$grand,$($grand * $noms.Count)", "file:///$(("$tmp\p.html") -replace '\\','/')" -Wait -WindowStyle Hidden
if (-not (Test-Path $png)) { throw "Edge n'a pas dessiné les icônes" }
$planche = [Drawing.Bitmap]::FromFile($png)

for ($n = 0; $n -lt $noms.Count; $n++) {
    # 2. réduction à la taille d'un caractère (haute qualité)
    $bmp = New-Object Drawing.Bitmap $Hauteur, $Hauteur
    $g = [Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($planche, (New-Object Drawing.Rectangle 0, 0, $Hauteur, $Hauteur), (New-Object Drawing.Rectangle 0, ($n * $grand), $grand, $grand), 'Pixel'); $g.Dispose()
    # 3. couleurs : bord à demi transparent mélangé au fond du terminal ; presque transparent = rien ; couleurs arrondies (palette Sixel)
    $pal = @{}; $px = New-Object 'int[,]' $Hauteur, $Hauteur
    for ($y = 0; $y -lt $Hauteur; $y++) { for ($x = 0; $x -lt $Hauteur; $x++) {
        $c = $bmp.GetPixel($x, $y)
        if ($c.A -lt 70) { $px[$y, $x] = -1; continue }
        $a = $c.A / 255
        $rgb = @(($c.R * $a + $fb[0] * (1 - $a)), ($c.G * $a + $fb[1] * (1 - $a)), ($c.B * $a + $fb[2] * (1 - $a))) | ForEach-Object { [int]([math]::Round($_ / 255 * 100 / 4) * 4) }   # 0..100 par pas de 4
        $k = $rgb -join ';'
        if (-not $pal.ContainsKey($k)) { $pal[$k] = $pal.Count }
        $px[$y, $x] = $pal[$k]
    } }
    $bmp.Dispose()
    # 4. Sixel : en-tête (fond transparent), palette, puis bandes de 6 lignes, une passe par couleur
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append("${e}P0;1;0q`"1;1;$Hauteur;$Hauteur")
    foreach ($k in $pal.Keys) { [void]$sb.Append("#$($pal[$k]);2;$k") }
    for ($y0 = 0; $y0 -lt $Hauteur; $y0 += 6) {
        $premiere = $true
        foreach ($ci in ($pal.Values | Sort-Object)) {
            $ligne = New-Object Text.StringBuilder; $utile = $false
            for ($x = 0; $x -lt $Hauteur; $x++) {
                $bits = 0
                for ($b = 0; $b -lt 6 -and $y0 + $b -lt $Hauteur; $b++) { if ($px[($y0 + $b), $x] -eq $ci) { $bits = $bits -bor (1 -shl $b) } }
                if ($bits) { $utile = $true }
                [void]$ligne.Append([char](63 + $bits))
            }
            if (-not $utile) { continue }
            if (-not $premiere) { [void]$sb.Append('$') }   # retour au début de la bande pour la couleur suivante
            [void]$sb.Append("#$ci").Append(($ligne.ToString() -replace '\?+$', '')); $premiere = $false
        }
        [void]$sb.Append('-')
    }
    [void]$sb.Append("$e\")
    [IO.File]::WriteAllText((Join-Path $dest "$($noms[$n]).six"), $sb.ToString(), (New-Object Text.UTF8Encoding $false))
    "$($noms[$n]) : $($pal.Count) couleurs, $($sb.Length) caractères"
}
$planche.Dispose(); Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
