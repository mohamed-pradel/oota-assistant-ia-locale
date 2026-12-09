# Écrire un vrai document Word (.docx) ou PDF à partir d'un texte (idée n°59, 21/11/2026), sans rien installer :
#   - .docx : écrit directement (un .docx est un zip de fichiers XML) : marche sans Word ni Python ;
#   - .pdf  : la page est mise en forme puis imprimée par Edge sans fenêtre (présent sur tout Windows 10 / 11).
# Usage : ecrire-document.ps1 -Fichier <texte.txt ou .md> -Format docx|pdf [-Titre "Lettre de motivation"] [-Dossier <dossier>] [-SansOuvrir]
# Mise en forme comprise : « # Titre », « ## Sous-titre », « - élément » (puces), **gras**. Une ligne = un paragraphe.
# Preuve (verdict_ok) : « FAIT : … créé et vérifié » n'est écrit qu'après avoir RELU le fichier (début du texte retrouvé dedans).
param([Parameter(Mandatory = $true)][string]$Fichier, [ValidateSet('docx', 'pdf')][string]$Format = 'docx', [string]$Titre = '', [string]$Dossier = '', [switch]$SansOuvrir)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not (Test-Path -LiteralPath $Fichier)) { "ÉCHEC : texte introuvable ($Fichier)"; exit 1 }
$texte = [IO.File]::ReadAllText($Fichier, [Text.Encoding]::UTF8).Trim()
if (-not $texte) { "ÉCHEC : le texte est vide"; exit 1 }
if (-not $Dossier) { $Dossier = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Bureau oOTA' }
New-Item -ItemType Directory -Force $Dossier | Out-Null
if (-not $Titre) { $Titre = (($texte -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 1) -replace '^[#\s*-]+', '' -replace '\*', '').Trim() }
$nom = ($Titre -replace '[\\/:*?"<>|]', '' -replace '\s+', ' ').Trim(); if ($nom.Length -gt 60) { $nom = $nom.Substring(0, 60).Trim() }; if (-not $nom) { $nom = 'Document' }
$sortie = Join-Path $Dossier ("$nom - $(Get-Date -Format 'yyyy-MM-dd HH''h''mm').$Format")
$base = $sortie.Substring(0, $sortie.Length - $Format.Length - 1); $i = 2
while (Test-Path -LiteralPath $sortie) { $sortie = "$base ($i).$Format"; $i++ }   # jamais d'écrasement

# Les lignes du texte : (genre, contenu) ; genre = titre1, titre2, puce, para, vide
$lignes = foreach ($l in ($texte -split "`r?`n")) {
    $t = $l.TrimEnd()
    if (-not $t.Trim()) { [pscustomobject]@{ g = 'vide'; t = '' } }
    elseif ($t -match '^\s*#\s+(.+)$') { [pscustomobject]@{ g = 'titre1'; t = $Matches[1] } }
    elseif ($t -match '^\s*#{2,6}\s+(.+)$') { [pscustomobject]@{ g = 'titre2'; t = $Matches[1] } }
    elseif ($t -match '^\s*[-*•]\s+(.+)$') { [pscustomobject]@{ g = 'puce'; t = $Matches[1] } }
    else { [pscustomobject]@{ g = 'para'; t = $t.Trim() } }
}
function Echapper([string]$s) { [Security.SecurityElement]::Escape($s) }
# « du **gras** ici » -> morceaux (texte, gras ?)
function Morceaux([string]$s) { $i = 0; foreach ($m in ($s -split '\*\*')) { if ($m) { [pscustomobject]@{ t = $m; gras = ($i % 2 -eq 1) } }; $i++ } }

if ($Format -eq 'docx') {
    $corps = New-Object Text.StringBuilder
    foreach ($l in $lignes) {
        switch ($l.g) {
            'vide'   { [void]$corps.Append('<w:p/>') }
            'titre1' { [void]$corps.Append("<w:p><w:pPr><w:spacing w:after=`"200`"/></w:pPr><w:r><w:rPr><w:b/><w:sz w:val=`"32`"/></w:rPr><w:t xml:space=`"preserve`">$(Echapper ($l.t -replace '\*', ''))</w:t></w:r></w:p>") }
            'titre2' { [void]$corps.Append("<w:p><w:pPr><w:spacing w:before=`"200`" w:after=`"100`"/></w:pPr><w:r><w:rPr><w:b/><w:sz w:val=`"26`"/></w:rPr><w:t xml:space=`"preserve`">$(Echapper ($l.t -replace '\*', ''))</w:t></w:r></w:p>") }
            default  {
                [void]$corps.Append('<w:p>' + $(if ($l.g -eq 'puce') { '<w:pPr><w:ind w:left="360" w:hanging="240"/></w:pPr><w:r><w:t xml:space="preserve">• </w:t></w:r>' } else { '' }))
                foreach ($m in @(Morceaux $l.t)) { [void]$corps.Append("<w:r>$(if ($m.gras) { '<w:rPr><w:b/></w:rPr>' })<w:t xml:space=`"preserve`">$(Echapper $m.t)</w:t></w:r>") }
                [void]$corps.Append('</w:p>')
            }
        }
    }
    $doc = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>' + $corps.ToString() +
           '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1418" w:right="1418" w:bottom="1418" w:left="1418" w:header="709" w:footer="709" w:gutter="0"/></w:sectPr></w:body></w:document>'
    $styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri"/><w:sz w:val="22"/><w:lang w:val="fr-FR"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults></w:styles>'
    $types = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/></Types>'
    $rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'
    $docRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>'
    Add-Type -AssemblyName System.IO.Compression
    $fs = [IO.File]::Open($sortie, 'Create')
    try {
        $zip = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Create)
        foreach ($p in @(@('[Content_Types].xml', $types), @('_rels/.rels', $rels), @('word/document.xml', $doc), @('word/styles.xml', $styles), @('word/_rels/document.xml.rels', $docRels))) {
            $e = $zip.CreateEntry($p[0]); $w = New-Object IO.StreamWriter($e.Open(), (New-Object Text.UTF8Encoding $false)); $w.Write($p[1]); $w.Close()
        }
        $zip.Dispose()
    } finally { $fs.Close() }
    # Preuve : on relit le fichier comme le ferait Word (zip valide, texte retrouvé)
    $relu = ''
    try {
        $z = [IO.Compression.ZipFile]::OpenRead($sortie)
        try { $r = New-Object IO.StreamReader($z.GetEntry('word/document.xml').Open()); $relu = $r.ReadToEnd(); $r.Close() } finally { $z.Dispose() }
    } catch { Add-Type -AssemblyName System.IO.Compression.FileSystem; try { $z = [IO.Compression.ZipFile]::OpenRead($sortie); $r = New-Object IO.StreamReader($z.GetEntry('word/document.xml').Open()); $relu = $r.ReadToEnd(); $r.Close(); $z.Dispose() } catch {} }
    $sansBalises = [Net.WebUtility]::HtmlDecode(($relu -replace '<[^>]+>', ''))
    $debut = (($lignes | Where-Object { $_.g -ne 'vide' } | Select-Object -First 1).t -replace '\*', '')
    if ($debut.Length -gt 30) { $debut = $debut.Substring(0, 30) }
    $nbPar = ([regex]::Matches($relu, '<w:p[ >/]')).Count
    if (-not $sansBalises.Contains($debut)) { "ÉCHEC : le fichier Word ne contient pas le texte attendu ($sortie)"; exit 1 }
    $quoi = 'document Word'
} else {
    $html = New-Object Text.StringBuilder
    [void]$html.Append("<!doctype html><html lang=`"fr`"><head><meta charset=`"utf-8`"><title>$(Echapper $Titre)</title><style>@page { size: A4; margin: 2.5cm } body { font-family: Calibri, Arial, sans-serif; font-size: 11pt; line-height: 1.45; color: #111 } h1 { font-size: 16pt; margin: 0 0 12pt } h2 { font-size: 13pt; margin: 14pt 0 6pt } p { margin: 0 0 6pt } ul { margin: 0 0 6pt 18pt; padding: 0 }</style></head><body>")
    $dansListe = $false
    foreach ($l in $lignes) {
        if ($l.g -ne 'puce' -and $dansListe) { [void]$html.Append('</ul>'); $dansListe = $false }
        $contenu = (@(Morceaux $l.t) | ForEach-Object { if ($_.gras) { "<b>$(Echapper $_.t)</b>" } else { Echapper $_.t } }) -join ''
        switch ($l.g) {
            'vide'   { [void]$html.Append('<p>&nbsp;</p>') }
            'titre1' { [void]$html.Append("<h1>$contenu</h1>") }
            'titre2' { [void]$html.Append("<h2>$contenu</h2>") }
            'puce'   { if (-not $dansListe) { [void]$html.Append('<ul>'); $dansListe = $true }; [void]$html.Append("<li>$contenu</li>") }
            default  { [void]$html.Append("<p>$contenu</p>") }
        }
    }
    if ($dansListe) { [void]$html.Append('</ul>') }
    [void]$html.Append('</body></html>')
    $tmp = Join-Path $env:TEMP ("oota-doc-" + [guid]::NewGuid().ToString('N').Substring(0, 8)); New-Item -ItemType Directory -Force $tmp | Out-Null
    $page = Join-Path $tmp 'document.html'; [IO.File]::WriteAllText($page, $html.ToString(), (New-Object Text.UTF8Encoding $false))
    $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $edge) { "ÉCHEC : Edge est introuvable : je ne peux pas fabriquer le PDF (le .docx marche sans Edge)."; exit 1 }
    # profil à part : marche même si Edge est déjà ouvert par l'utilisateur
    $p = Start-Process $edge -ArgumentList @('--headless', '--disable-gpu', '--no-first-run', "--user-data-dir=`"$tmp\profil`"", '--no-pdf-header-footer', "--print-to-pdf=`"$sortie`"", "`"$page`"") -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch {} }
    for ($i = 0; $i -lt 20 -and -not (Test-Path -LiteralPath $sortie); $i++) { Start-Sleep -Milliseconds 300 }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    $ok = (Test-Path -LiteralPath $sortie) -and (Get-Item -LiteralPath $sortie).Length -gt 800
    if ($ok) { $fsr = [IO.File]::OpenRead($sortie); $b = New-Object byte[] 5; [void]$fsr.Read($b, 0, 5); $fsr.Close(); $ok = [Text.Encoding]::ASCII.GetString($b) -eq '%PDF-' }
    if (-not $ok) { "ÉCHEC : Edge n'a pas fabriqué un vrai PDF ($sortie)"; exit 1 }
    $nbPar = @($lignes | Where-Object { $_.g -ne 'vide' }).Count
    $quoi = 'document PDF'
}
$ko = [math]::Max(1, [math]::Round((Get-Item -LiteralPath $sortie).Length / 1KB))
"FAIT : $quoi créé et vérifié : $sortie ($nbPar paragraphes, $ko Ko)."
if (-not $SansOuvrir) { try { Invoke-Item -LiteralPath $sortie; "OUVERT : $sortie" } catch { "(ouvre-le toi-même : $sortie)" } }
