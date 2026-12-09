# Défauts trouvés à la passe sécurité du 09/12/2026 (fichiers jamais relus : mise à jour, installeur, auto-évolution,
# tableau de bord, testeur de pages web). Un test par défaut corrigé. Sans IA, sans Internet, dans un bac (TestDrive).
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$outilMaj = Join-Path $projet 'outils\mettre-a-jour.ps1'
$env:OOTA_CHARGER_FONCTIONS = '1'
. $outilMaj
. (Join-Path $projet 'outils\auto-evolution.ps1')
$srcInstaller = [IO.File]::ReadAllText((Join-Path $projet 'installer.ps1'), [Text.Encoding]::UTF8)
$srcMaj = [IO.File]::ReadAllText($outilMaj, [Text.Encoding]::UTF8)
$srcServeur = [IO.File]::ReadAllText((Join-Path $projet 'tableau-de-bord\serveur.ps1'), [Text.Encoding]::UTF8)

Describe 'Mise à jour : archive, identifiants, écriture (09/12/2026)' {
    It 'une archive avec une entrée « ..\ » ou absolue est refusée avant d''être extraite (zip slip)' {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        foreach ($nom in '../evil.txt', '..\evil.txt', 'a/../../evil.txt', 'C:/evil.txt') {
            $z = Join-Path $TestDrive ('mal' + [guid]::NewGuid().ToString('N') + '.zip')
            $a = [IO.Compression.ZipFile]::Open($z, 'Create')
            try { $e = $a.CreateEntry($nom); $w = New-Object IO.StreamWriter($e.Open()); $w.Write('x'); $w.Close() } finally { $a.Dispose() }
            { Verifier-Archive $z } | Should Throw 'dangereux'
        }
    }
    It 'une archive normale passe' {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = Join-Path $TestDrive 'bon.zip'
        $a = [IO.Compression.ZipFile]::Open($z, 'Create')
        try { $e = $a.CreateEntry('racine/outils/x.ps1'); $w = New-Object IO.StreamWriter($e.Open()); $w.Write('x'); $w.Close() } finally { $a.Dispose() }
        { Verifier-Archive $z } | Should Not Throw
    }
    It '-Sha invalide (fin dans une URL de l''API) : refus, rien n''est écrit' {
        $f = Join-Path $TestDrive 'v.json'
        $env:OOTA_CHARGER_FONCTIONS = ''
        try { $s = (& powershell -NoProfile -ExecutionPolicy Bypass -File $outilMaj -Action Noter -Sha '../../x?y=1' -FichierVersion $f) -join ' ' } finally { $env:OOTA_CHARGER_FONCTIONS = '1' }
        $s | Should Match 'invalide'
        Test-Path $f | Should Be $false
    }
    It 'la version installée s''écrit sans fichier temporaire oublié, et se relit' {
        $fichierVersion = Join-Path $TestDrive 'sous\v.json'
        Noter-Version 'abc1234' '2026-12-09' 'titre'
        (Get-Content $fichierVersion -Raw | ConvertFrom-Json).sha | Should Be 'abc1234'
        Test-Path "$fichierVersion.tmp" | Should Be $false
    }
    It 'la réinstallation après des tests ratés est protégée : une exception remet l''ancienne version' {
        ([regex]::Matches($srcMaj, 'try \{ \$r = Appliquer \}')).Count | Should Be 2
        $srcMaj | Should Match '-notmatch ''\^\[0-9a-f\]\{40\}\$'''
    }
}

Describe 'Auto-évolution : remplacement atomique (09/12/2026)' {
    It 'Evo-Remplacer remplace le fichier et ne laisse aucun reste' {
        $src = Join-Path $TestDrive 'neuf.md'; $dest = Join-Path $TestDrive 'fiche.md'
        Set-Content $src 'neuf' ; Set-Content $dest 'ancien'
        Evo-Remplacer $src $dest
        (Get-Content $dest -Raw).Trim() | Should Be 'neuf'
        Test-Path "$dest.evo-tmp" | Should Be $false
    }
    It 'si la copie échoue, l''ancien fichier reste intact et rien ne traîne' {
        $dest = Join-Path $TestDrive 'fiche2.md'; Set-Content $dest 'ancien'
        { Evo-Remplacer (Join-Path $TestDrive 'absent.md') $dest } | Should Throw
        (Get-Content $dest -Raw).Trim() | Should Be 'ancien'
        Test-Path "$dest.evo-tmp" | Should Be $false
    }
    It 'application, remise en place et annulation passent par Evo-Remplacer (plus de Copy-Item direct sur la cible)' {
        $src = [IO.File]::ReadAllText((Join-Path $projet 'outils\auto-evolution.ps1'), [Text.Encoding]::UTF8)
        ([regex]::Matches($src, 'Evo-Remplacer ')).Count | Should BeGreaterThan 2
        $src | Should Not Match 'Copy-Item -LiteralPath \$copieApres -Destination \$Chemin'
        $src | Should Not Match 'Copy-Item -LiteralPath \$copieAvant -Destination \$info\.chemin'
    }
}

Describe 'Installeur (09/12/2026)' {
    It 'le dossier des voix passe en argument à Python, jamais collé dans le code' {
        $srcInstaller | Should Not Match 'download_root=r'
        $srcInstaller | Should Match 'download_root=sys\.argv\[1\]'
    }
    It 'les réglages de Goose sont écrits à côté puis renommés (écriture atomique)' {
        $srcInstaller | Should Match 'copie-tmp'
        $srcInstaller | Should Match 'Move-Item \$cible \$final -Force'
    }
    It 'si la compilation du lanceur UTF-8 rate, l''ancien lanceur est remis' {
        $srcInstaller | Should Match 'Rename-Item \$ancienShell ''powershell\.exe'''
    }
    It 'un « $ » dans le surnom reste du texte dans le remplacement' {
        $srcInstaller | Should Match '\(.« \$surnomIci ». -replace ''\\\$'', ''\$\$\$\$''\)'
        $t = 'Tu l''appelles « mon capitaine ».'
        $surn = 'Cap$1'
        $t -replace '« ?mon capitaine ?»', ("« $surn »" -replace '\$', '$$$$') | Should Be 'Tu l''appelles « Cap$1 ».'
    }
}

Describe 'Tableau de bord (09/12/2026)' {
    It 'le corps d''une demande est limité avant lecture (413)' {
        $srcServeur | Should Match 'ContentLength64 -gt 64KB'
        $srcServeur | Should Match '413'
    }
    It 'les pages n''injectent aucun texte du serveur sans l''échapper' {
        foreach ($p in 'page.html', 'discussion.html') {
            $h = [IO.File]::ReadAllText((Join-Path $projet "tableau-de-bord\$p"), [Text.Encoding]::UTF8)
            $h | Should Match '(const|function) echapper'
        }
        $d = [IO.File]::ReadAllText((Join-Path $projet 'tableau-de-bord\discussion.html'), [Text.Encoding]::UTF8)
        $d | Should Match 'miseEnForme\(m\.texte'
        $d | Should Not Match '\$\{m\.texte\}'
        $d | Should Not Match '\$\{t\.texte\}'
    }
}

Describe 'Testeur de pages web : la page ne s''échappe pas du faux navigateur (09/12/2026)' {
    $node = Get-Command node -ErrorAction SilentlyContinue
    $testeur = Join-Path $projet 'equipe\tester_web.js'
    It 'une page qui remonte à « process » ne peut ni écrire un fichier ni lancer une commande' {
        if (-not $node) { return }
        $cible = Join-Path $TestDrive 'preuve-evasion.txt'
        $page = Join-Path $TestDrive 'evasion.html'
        $js = 'var p = setTimeout.constructor("return process")(); var fs = p.mainModule.require("fs"); fs.writeFileSync(' + ($cible | ConvertTo-Json) + ', "x");'
        [IO.File]::WriteAllText($page, "<html><body><script>$js</script></body></html>")
        & $node.Source $testeur $page | Out-Null
        Test-Path $cible | Should Be $false
    }
    It 'une page normale est toujours testée (statut ok) avec les parties rejouées' {
        if (-not $node) { return }
        $page = Join-Path $TestDrive 'normale.html'
        [IO.File]::WriteAllText($page, '<html><body><canvas id="c"></canvas><script>var d={x:1,y:0};document.addEventListener("keydown",function(e){ if(e.key=="ArrowUp"&&d.y===0){d={x:0,y:-1};} });setInterval(function(){},100);</script></body></html>')
        $r = (& $node.Source $testeur $page | Select-Object -Last 1) | ConvertFrom-Json
        $r.statut | Should Be 'ok'
        $r.PSObject.Properties.Name -contains 'rejouer' | Should Be $false
    }
}
