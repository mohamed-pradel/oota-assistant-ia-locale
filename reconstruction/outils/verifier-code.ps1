# verifier-code.ps1 : vérifie qu'un fichier de code n'a PAS d'erreur de syntaxe, SANS l'exécuter.
# Idée reprise d'Aider (lint automatique après chaque modification) : on prouve que le fichier est valide avant de dire « c'est fait ».
# Types : .ps1 .psm1 (analyseur de PowerShell), .py (python -m py_compile), .js .mjs .cjs (node --check),
#         .json (ConvertFrom-Json), .html .htm (scripts <script> vérifiés par node + balises principales).
# Usage :
#   powershell -NoProfile -ExecutionPolicy Bypass -File "<projet>\outils\verifier-code.ps1" -Fichier "C:\chemin\script.ps1"
# Sortie : « VALIDE : … », « SYNTAXE INCORRECTE : … » avec la ligne de chaque erreur, ou « ÉCHEC : … » si la vérification est impossible.
# Code de sortie : 0 = la vérification a été faite (valide OU fautes trouvées : lire le texte), 1 = vérification impossible (fichier absent, type inconnu).
# Créé le 13/11/2026 (lecture d'Aider, voir SAVOIR_OPEN_SOURCE.md).
param([Parameter(Mandatory = $true)][string]$Fichier)

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if (-not (Test-Path -LiteralPath $Fichier -PathType Leaf)) { Write-Output "ÉCHEC : le fichier « $Fichier » n'existe pas."; exit 1 }
$Fichier = (Resolve-Path -LiteralPath $Fichier).Path
$ext = [IO.Path]::GetExtension($Fichier).ToLower()
$erreurs = New-Object System.Collections.ArrayList
$tmp = $null

function Verifier-Js([string]$chemin, [int]$decalage = 0) {
    $node = (Get-Command node -ErrorAction SilentlyContinue).Source
    if (-not $node) { [void]$erreurs.Add("node n'est pas installé : JavaScript non vérifié"); return }
    $sortie = (& $node --check $chemin 2>&1 | ForEach-Object { "$_" }) -join "`n"
    if ($LASTEXITCODE -ne 0) {
        $ligne = if ($sortie -match ':(\d+)\r?\n') { [int]$Matches[1] + $decalage } else { '?' }
        $msg = ($sortie -split "`n" | Where-Object { $_ -match 'Error' } | Select-Object -First 1)
        [void]$erreurs.Add("ligne $ligne : $msg")
    }
}

switch -Regex ($ext) {
    '^\.psm?1$' {
        $jetons = $null; $errs = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($Fichier, [ref]$jetons, [ref]$errs)
        foreach ($e in $errs) { [void]$erreurs.Add("ligne $($e.Extent.StartLineNumber) : $($e.Message)") }
        # piège connu d'oOTA : \" dans un fichier écrit depuis PowerShell (le jeu du serpent du 11/11)
        $n = @(Select-String -LiteralPath $Fichier -Pattern '\\"' -SimpleMatch).Count
        if ($n -and $errs.Count) { [void]$erreurs.Add("$n ligne(s) contiennent " + '\" : sans doute des barres obliques laissées par PowerShell') }
    }
    '^\.py$' {
        $py = (Get-Command python -ErrorAction SilentlyContinue).Source
        if (-not $py) { Write-Output "ÉCHEC : python n'est pas installé, impossible de vérifier."; exit 1 }
        $sortie = (& $py -I -X utf8 -c "import ast,sys; ast.parse(open(sys.argv[1],encoding='utf-8-sig').read(), sys.argv[1])" $Fichier 2>&1 | ForEach-Object { "$_" }) -join "`n"
        if ($LASTEXITCODE -ne 0) {
            $ligne = if ($sortie -match 'line (\d+)') { $Matches[1] } else { '?' }
            [void]$erreurs.Add("ligne $ligne : $(($sortie -split "`n" | Select-Object -Last 1).Trim())")
        }
    }
    '^\.(js|mjs|cjs)$' { Verifier-Js $Fichier }
    '^\.json$' {
        try { [void]([IO.File]::ReadAllText($Fichier, [Text.Encoding]::UTF8) | ConvertFrom-Json -ErrorAction Stop) }
        catch { [void]$erreurs.Add("JSON invalide : $($_.Exception.Message -split "`n" | Select-Object -First 1)") }
    }
    '^\.html?$' {
        $html = [IO.File]::ReadAllText($Fichier, [Text.Encoding]::UTF8)
        foreach ($b in 'html', 'body') { if ($html -notmatch "(?i)</$b>") { [void]$erreurs.Add("balise </$b> manquante (fichier coupé ?)") } }
        $scripts = [regex]::Matches($html, '(?is)<script(?![^>]*\bsrc=)[^>]*>(.*?)</script>')
        foreach ($s in $scripts) {
            $avant = ($html.Substring(0, $s.Groups[1].Index) -split "`n").Count - 1
            $tmp = Join-Path $env:TEMP ("oota_verif_{0}.js" -f [guid]::NewGuid().ToString('N').Substring(0, 8))
            [IO.File]::WriteAllText($tmp, $s.Groups[1].Value, (New-Object Text.UTF8Encoding $false))
            Verifier-Js $tmp $avant
            Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
        }
    }
    default { Write-Output "ÉCHEC : type « $ext » non pris en charge (ps1, py, js, json, html)."; exit 1 }
}

if ($erreurs.Count) {
    Write-Output "SYNTAXE INCORRECTE : $($erreurs.Count) faute(s) dans $Fichier"
    $erreurs | Select-Object -First 15 | ForEach-Object { Write-Output "  - $_" }
    Write-Output "Corrige ces lignes (relis-les avec Get-Content), puis relance cette vérification."
    exit 0
}
Write-Output "VALIDE : aucune erreur de syntaxe dans $Fichier ($ext). (Ça ne prouve pas que le programme fait ce qu'il faut : teste-le aussi.)"
exit 0
