# Listes de l'utilisateur (courses, choses à faire, idées…) tenues par oOTA (29/11/2026).
# Pourquoi : « ajoute du pain et du lait à ma liste de courses » -> le 8B a répondu « j'ai ajouté… tu as maintenant : poulet, riz,
# poivrons, pain, lait » : aucune liste n'existait, tout était inventé. La liste est un vrai fichier, et chaque changement est RELU
# avant de dire « OK ».
#   listes.ps1 ajouter "du pain, du lait" [courses]
#   listes.ps1 retirer "le lait" [courses]      listes.ps1 voir [courses]      listes.ps1 vider [courses]      listes.ps1 noms
# Données : %LOCALAPPDATA%\oOTA\listes.json (OOTA_LISTES pour les tests).
param([Parameter(Position = 0)][ValidateSet('ajouter', 'retirer', 'voir', 'vider', 'noms')][string]$Action = 'voir',
      [Parameter(Position = 1)][string]$Elements = '', [Parameter(Position = 2)][string]$Liste = 'courses')
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$fichier = if ($env:OOTA_LISTES) { $env:OOTA_LISTES } else { Join-Path $env:LOCALAPPDATA 'oOTA\listes.json' }

function Sans-Accents([string]$t) { (($t.Normalize([Text.NormalizationForm]::FormD).ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' }) -join '').ToLower() }
function Nom-Liste([string]$n) {
    $n = (Sans-Accents $n) -replace "^\s*(ma |la |mes |les )?(liste )?(de |des |d')?", '' -replace '[^a-z0-9 -]', '' -replace '\s+', ' '
    $n = $n.Trim(); if (-not $n -or $n -match '^(course|courses|commissions)$') { 'courses' } else { $n }
}
function Lire { if (Test-Path $fichier) { $o = [IO.File]::ReadAllText($fichier, [Text.Encoding]::UTF8) | ConvertFrom-Json; $h = [ordered]@{}; foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = @($p.Value | Where-Object { $_ }) }; $h } else { [ordered]@{} } }
function Ecrire($h) {
    New-Item -ItemType Directory -Force (Split-Path $fichier) | Out-Null
    $o = [ordered]@{}; foreach ($k in $h.Keys) { $o[$k] = @($h[$k]) }
    [IO.File]::WriteAllText($fichier, (ConvertTo-Json -InputObject $o -Depth 4), (New-Object Text.UTF8Encoding $false))
}
# « du pain, du lait et des œufs » -> pain, lait, œufs (articles et quantités vagues enlevés ; « 2 baguettes » gardé tel quel)
function Elements-De([string]$t) {
    @(($t -split '\s*(?:,|;|\bet\b|\bpuis\b|\+|\r?\n)\s*') | ForEach-Object {
        ($_.Trim() -replace "^(?i)(aussi |encore |un peu d[e']\s?|du |de la |de l['’]|des |d['’]|un |une |le |la |les |l['’])", '').Trim(' .!?"«»''')
    } | Where-Object { $_ -and $_.Length -ge 2 })
}
function Meme([string]$a, [string]$b) {   # « oeufs » = « œufs », « lait » = « Lait », « tomate » = « tomates »
    $x = (Sans-Accents $a) -replace 'œ', 'oe' -replace 's$', ''; $y = (Sans-Accents $b) -replace 'œ', 'oe' -replace 's$', ''
    $x -eq $y
}
function Contenu($h, $n) { $l = @($h[$n]); if ($l.Count) { "$($l.Count) : " + ($l -join ', ') } else { '0 : elle est vide' } }

# « voir films », « vider films » : pour ces actions, le 2e mot est le nom de la liste (pas un élément)
if ($Action -in 'voir', 'vider' -and $Elements -and -not $PSBoundParameters.ContainsKey('Liste')) { $Liste = $Elements }
$nom = Nom-Liste $Liste
$h = Lire
if (-not $h.Contains($nom)) { $h[$nom] = @() }
switch ($Action) {
    'noms' { if ($h.Keys.Count) { "LISTES : " + (($h.Keys | ForEach-Object { "$_ ($(@($h[$_]).Count))" }) -join ', ') } else { 'Aucune liste pour l''instant.' } }
    'voir' { "Ta liste « $nom » contient $(Contenu $h $nom)." }
    'ajouter' {
        $nouveaux = @(Elements-De $Elements)
        if (-not $nouveaux.Count) { "ÉCHEC : dis-moi quoi ajouter (ex. du pain, du lait)."; exit 1 }
        $ajoutes = @(); $deja = @()
        foreach ($e in $nouveaux) { if (@($h[$nom] | Where-Object { Meme $_ $e }).Count) { $deja += $e } else { $h[$nom] = @($h[$nom]) + $e; $ajoutes += $e } }
        Ecrire $h
        $relu = Lire
        $absents = @($ajoutes | Where-Object { $a = $_; -not @($relu[$nom] | Where-Object { Meme $_ $a }).Count })
        if ($absents.Count) { "ÉCHEC : $($absents -join ', ') pas enregistré(s) dans la liste."; exit 1 }
        "$(if ($ajoutes.Count) { "Ajouté à ta liste « $nom » : $($ajoutes -join ', ')" } else { "Rien de nouveau dans ta liste « $nom »" })$(if ($deja.Count) { " ($($deja -join ', ') y $(if ($deja.Count -gt 1) { 'étaient' } else { 'était' }) déjà)" }) (vérifié) ; elle contient maintenant $(Contenu $relu $nom)."
    }
    'retirer' {
        $cibles = @(Elements-De $Elements)
        if (-not $cibles.Count) { "ÉCHEC : dis-moi quoi retirer."; exit 1 }
        $retires = @(); $absents = @()
        foreach ($c in $cibles) { $t = @($h[$nom] | Where-Object { Meme $_ $c }); if ($t.Count) { $h[$nom] = @($h[$nom] | Where-Object { -not (Meme $_ $c) }); $retires += $t[0] } else { $absents += $c } }
        Ecrire $h
        $relu = Lire
        if (@($retires | Where-Object { $r = $_; @($relu[$nom] | Where-Object { Meme $_ $r }).Count }).Count) { "ÉCHEC : la liste n'a pas changé."; exit 1 }
        "$(if ($retires.Count) { "Retiré de ta liste « $nom » : $($retires -join ', ')" } else { "Rien retiré de ta liste « $nom »" })$(if ($absents.Count) { " ($($absents -join ', ') n'y $(if ($absents.Count -gt 1) { 'étaient' } else { 'était' }) pas)" }) (vérifié) ; elle contient maintenant $(Contenu $relu $nom)."
    }
    'vider' {
        $avant = @($h[$nom]).Count
        $h[$nom] = @(); Ecrire $h
        if (@((Lire)[$nom]).Count) { "ÉCHEC : la liste n'est pas vide."; exit 1 }
        "Ta liste « $nom » est vidée ($avant élément(s) enlevé(s)) (vérifié)."
    }
}
