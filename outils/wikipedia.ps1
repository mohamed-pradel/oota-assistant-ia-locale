# Wikipédia en français HORS LIGNE (Kiwix, introduction de tous les articles) : qui est X, c'est quoi Y, où est Z.
# 17/11/2026 : idée n°49 (demande de l'utilisateur : « siphonner au maximum » les ressources libres). Sans Internet, sans serveur.
# -Liste (09/12/2026, 2e essai en vrai, point 3) : pour une LISTE (films d'une saga, saisons, albums, jeux d'une série, villes…), le 4B et le
# 8B résumaient des extraits de recherche (« l'Hermione de la Mort », films manquants). Ici, la page Wikipédia COMPLÈTE (en ligne) est lue
# et la liste est extraite par le code (tableaux, listes à puces, sous-titres d'une section), sans modèle. -Html : une page déjà lue (tests).
#   wikipedia.ps1 -Quoi "Harry Potter films" -Liste -Question "liste les films Harry Potter"
#   -> « LISTE : … (page « … », https://fr.wikipedia.org/wiki/…) » puis une ligne « - élément » par élément ; « AUCUNE LISTE : … » sinon.
param([Parameter(Mandatory = $true)][string]$Quoi, [switch]$Liste, [string]$Question = '', [string]$Html = '', [string]$Titre = '')
[Console]::OutputEncoding = [Text.Encoding]::UTF8
if (-not $Liste) {
    $env:PYTHONIOENCODING = 'utf-8'
    $py = (Get-Command python -ErrorAction SilentlyContinue).Source
    if (-not $py) { Write-Output "Python est absent : installe-le avec « winget install Python.Python.3.12 »."; exit 1 }
    # -E -P (pas -I) : libzim est installée dans le dossier Python de l'utilisateur, que -I ignorerait
    & $py -E -P (Join-Path $PSScriptRoot 'wikipedia.py') $Quoi
    exit
}

if (-not $Question) { $Question = $Quoi }
function Texte([string]$h) {
    $h = $h -replace '(?is)<(sup|style|script)\b[^>]*>.*?</\1>', ' ' -replace '(?is)<span class="mw-editsection.*?</span>\s*</span>', ' '
    $t = [Net.WebUtility]::HtmlDecode(($h -replace '<[^>]+>', ' '))
    ($t -replace '\[\s*(modifier|modifier le code|\d+|réf\. nécessaire)[^\]]*\]', '' -replace '\s+', ' ').Trim(' ', ',', ';', ':', '•')
}
function Sans-Accents([string]$s) { ($s.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() }
# Ce que la question énumère : un mot-type (films, saisons…) cherché dans les titres de section et les en-têtes de tableau
$types = [ordered]@{ 'films?|filmographie|long[s-]?m[eé]trages?' = 'film|filmograph|long'; 'saisons?' = 'saison'; '[eé]pisodes?' = 'episode|saison'
    'albums?|discographie|disques?' = 'album|discograph'; 'chansons?|singles?|titres? (de|des) (l.album|chansons)' = 'chanson|single|titre|piste'
    'jeux|jeu' = 'jeu|titre|liste'; 'romans?|livres?|tomes?|bouquins?' = 'roman|livre|tome|bibliograph|oeuvre|serie'; 'villes?' = 'ville|commune|agglomeration'
    'pays' = 'pays|etat'; 'pr[eé]sidents?' = 'president'; 'rois?|reines?|souverains?' = 'roi|reine|souverain|monarque'; 'membres?' = 'membre|composition|formation'
    'plan[eè]tes?' = 'planete'; 'lunes?|satellites?' = 'satellite|lune'; 'vainqueurs?|gagnants?|champions?|palmar[eè]s' = 'vainqueur|palmares|champion|edition' }
$qSA = Sans-Accents $Question
# ce que la question veut en plus de chaque élément (« avec le nombre d'épisodes », « avec leur durée de mandat »)
$motsAvec = @(if ($qSA -match '\bavec (.+)$') { $Matches[1] -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 5 -and $_ -notmatch '^(leurs?|chaque|toutes?)$' } })
$reType = (@($types.Keys | Where-Object { $qSA -match "\b($_)\b" } | ForEach-Object { $types[$_] }) -join '|')
if (-not $reType) { $reType = 'liste' }

# les cases d'un tableau, ligne par ligne, avec les cases fusionnées (rowspan / colspan) recopiées là où elles s'étendent
# (3e essai en vrai, 09/12 : « Saison 3 — Nombre d'épisodes : 2010 », la case « 13 » couvrant les saisons 2 à 4)
function Lignes-Tableau($trs) {
    $attente = @{}
    foreach ($tr in $trs) {
        $ligne = New-Object Collections.ArrayList; $col = 0
        foreach ($cel in [regex]::Matches($tr.Groups[1].Value, '(?is)<t[hd]\b([^>]*)>(.*?)</t[hd]>')) {
            while ($attente[$col] -and $attente[$col].n -gt 0) { [void]$ligne.Add($attente[$col].v); $attente[$col].n--; $col++ }
            $v = Texte $cel.Groups[2].Value
            $rs = if ($cel.Groups[1].Value -match '(?i)rowspan="?(\d+)') { [int]$Matches[1] } else { 1 }
            $cs = if ($cel.Groups[1].Value -match '(?i)colspan="?(\d+)') { [int]$Matches[1] } else { 1 }
            for ($k = 0; $k -lt [math]::Min($cs, 20); $k++) { [void]$ligne.Add($v); if ($rs -gt 1) { $attente[$col] = @{ n = $rs - 1; v = $v } }; $col++ }
        }
        while ($attente[$col] -and $attente[$col].n -gt 0) { [void]$ligne.Add($attente[$col].v); $attente[$col].n--; $col++ }
        , @($ligne)
    }
}
function Listes-Page([string]$html, [string]$titrePage) {
    $tetes = @([regex]::Matches($html, '(?is)<h([2-4])\b[^>]*>(.*?)</h\1>'))
    $sections = @()
    for ($i = 0; $i -lt $tetes.Count; $i++) {
        $debut = $tetes[$i].Index + $tetes[$i].Length; $fin = if ($i + 1 -lt $tetes.Count) { $tetes[$i + 1].Index } else { $html.Length }
        $sections += [pscustomobject]@{ niveau = [int]$tetes[$i].Groups[1].Value; titre = (Texte $tetes[$i].Groups[2].Value); corps = $html.Substring($debut, $fin - $debut); i = $i }
    }
    if (-not $sections.Count) { $sections = @([pscustomobject]@{ niveau = 2; titre = $titrePage; corps = $html; i = 0 }) }
    # le début de la page, avant le 1er titre, est une section aussi (« Liste des grandes villes du Maroc par population » : le tableau y est)
    #  (ajouté à la FIN, niveau 9 : les index des sous-titres restent justes et il n'a pas de sous-sections)
    elseif ($tetes[0].Index -gt 200) { $sections += [pscustomobject]@{ niveau = 9; titre = $titrePage; corps = $html.Substring(0, $tetes[0].Index); i = -1 } }
    foreach ($s in $sections) {
        if ((Sans-Accents $s.titre) -match '^(sommaire|notes?|references?|notes et references|voir aussi|liens externes|bibliographie|articles connexes|sources)\b') { continue }
        # 1) tableaux : la colonne dont l'en-tête dit ce qu'on cherche (sinon la 1re qui n'est pas un numéro), + l'année si une colonne la donne
        foreach ($tb in [regex]::Matches($s.corps, '(?is)<table[^>]*class="[^"]*wikitable[^"]*"[^>]*>(.*?)</table>')) {
            $trs = @([regex]::Matches($tb.Groups[1].Value, '(?is)<tr\b[^>]*>(.*?)</tr>'))
            $lignes = @(Lignes-Tableau $trs)
            # les lignes de données ont au moins une case <td> (une 2e ligne d'en-tête « Année | Début | Fin » n'est pas un élément)
            $donnees = @(for ($k = 1; $k -lt $trs.Count; $k++) { if ($trs[$k].Groups[1].Value -match '(?i)<td\b') { , $lignes[$k] } })
            if ($lignes.Count -lt 4) { continue }
            $entete = @($lignes[0]); $col = -1; $colAn = -1
            if (@($entete | Where-Object { (Sans-Accents $_) -match $reType }).Count -ge 3) { continue }   # tableau couché (« Film 1 | Film 2 | … ») : ses colonnes ne sont pas une liste
            for ($c = 0; $c -lt $entete.Count; $c++) { $e = Sans-Accents $entete[$c]; if ($col -lt 0 -and $e -match "($reType)|^(titre|nom|titre original|titre francais)") { $col = $c }; if ($colAn -lt 0 -and $e -match 'annee|date|sortie|parution') { $colAn = $c } }
            $typeVu = $col -ge 0 -and (Sans-Accents $entete[$col]) -match $reType
            if ($col -lt 0) { $col = 0; while ($col -lt $entete.Count - 1 -and @($donnees | Where-Object { $_.Count -gt $col -and $_[$col] -match '^\W*\d+\W*$' }).Count -gt ($lignes.Count / 2)) { $col++ } }
            # 3e essai en vrai (09/12) : « les saisons de Breaking Bad AVEC le nombre d'épisodes » : la colonne qui répond à « avec … » est
            # ajoutée à chaque élément (sinon le 4B inventait les nombres), et un numéro seul (« 1 ») reçoit le nom de sa colonne (« Saison 1 »)
            $colAttr = -1
            if ($motsAvec.Count) { for ($c = 0; $c -lt $entete.Count; $c++) { if ($c -ne $col -and $colAttr -lt 0 -and @($motsAvec | Where-Object { (Sans-Accents $entete[$c]) -match [regex]::Escape($_) }).Count) { $colAttr = $c } } }
            $el = @($donnees | Where-Object { $_.Count -gt $col -and $_[$col] -and $_[$col].Length -le 120 } | ForEach-Object {
                $an = if ($colAn -ge 0 -and $_.Count -gt $colAn -and $_[$colAn] -match '\b(1[5-9]\d\d|20\d\d)\b') { " ($($Matches[1]))" } else { '' }
                $nom = if ($_[$col] -match '^\W*\d+\W*$') { "$($entete[$col]) $($_[$col])" } else { $_[$col] }
                $plus = if ($colAttr -ge 0 -and $_.Count -gt $colAttr -and $_[$colAttr]) { " — $($entete[$colAttr]) : $($_[$colAttr])" } else { '' }
                "$nom$an$plus" })
            [pscustomobject]@{ section = $s.titre; elements = $el; type = ($typeVu -or (Sans-Accents $s.titre) -match $reType); tableau = $typeVu; attribut = ($colAttr -ge 0) }
        }
        # 2) listes à puces de la section (sans les sous-listes)
        $corpsL = $s.corps -replace '(?is)<table\b.*?</table>', ' ' -replace '(?is)<div[^>]*class="[^"]*(navbox|reflist|references|thumb|bandeau)[^"]*".*?</div>', ' '
        $li = @([regex]::Matches($corpsL, '(?is)<li\b[^>]*>(.*?)</li>') | ForEach-Object { Texte ($_.Groups[1].Value -replace '(?is)<(ul|ol)\b.*$', '') } | Where-Object { $_.Length -ge 2 -and $_.Length -le 150 })
        if ($li.Count -ge 3) { [pscustomobject]@{ section = $s.titre; elements = $li; type = ((Sans-Accents $s.titre) -match $reType) } }
        # 3) sous-titres : une section dont les sous-sections sont les éléments (« Synopsis » -> un sous-titre par film, « Épisodes » -> par saison)
        $sous = @(); for ($k = $s.i + 1; $k -lt $sections.Count -and $sections[$k].niveau -gt $s.niveau; $k++) { if ($sections[$k].niveau -eq $s.niveau + 1) { $sous += $sections[$k].titre } }
        # (des lettres seules « A », « B »… sont un index alphabétique, pas des éléments)
        if ($sous.Count -ge 3 -and @($sous | Where-Object { $_.Length -gt 2 }).Count -ge 3) { [pscustomobject]@{ section = $s.titre; elements = $sous; type = ((Sans-Accents (($s.titre) + ' ' + ($sous -join ' '))) -match $reType) } }
        # 4) lignes séparées par des retours (<br>) dans un paragraphe (« 2017 : Wii U / Nintendo Switch (Breath of the Wild) ») ; sur une
        #    page « Liste de jeux… », ces lignes sont des jeux même si la section s'appelle « Série principale » (3e essai en vrai, 09/12)
        $pageListe = (Sans-Accents $titrePage) -match '^liste' -and (Sans-Accents $titrePage) -match $reType
        foreach ($bl in [regex]::Matches(($s.corps -replace '(?is)<table\b[^>]*wikitable.*?</table>', ' '), '(?is)<(p|div)\b[^>]*>((?:(?!</?(p|div)\b).)*?<br\s*/?>(?:(?!</?(p|div)\b).)*)</\1>')) {
            $lb = @($bl.Groups[2].Value -split '(?i)<br\s*/?>' | ForEach-Object { Texte $_ } | Where-Object { $_.Length -ge 3 -and $_.Length -le 150 })
            if ($lb.Count -ge 3) { [pscustomobject]@{ section = $s.titre; elements = $lb; type = ($pageListe -or (Sans-Accents $s.titre) -match $reType) } }
        }
    }
}
function Meilleure([object[]]$cands, [string]$titrePage) {
    $mots = @($qSA -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 4 })
    $notes = foreach ($c in $cands) {
        $n = @($c.elements).Count; if ($n -lt 3 -or @($c.elements | Where-Object { $_ -match '^\W*\d+\W*$' }).Count -ge $n / 2) { continue }   # des numéros seuls ne sont pas une liste
        $s = 0
        if ($c.type) { $s += 3 }
        if ((Sans-Accents $titrePage) -match $reType) { $s += 1 }
        if ($n -le 60) { $s += 1 } elseif ($n -gt 100) { $s -= 2 }
        if ($n -ge 5) { $s += 1 }
        if ($c.attribut) { $s += 2 }   # elle donne aussi ce que la question demande « avec » chaque élément
        if ($c.tableau) { $s += 1 }   # un tableau dont l'en-tête nomme ce qu'on cherche (« Film », « Album ») est la liste la plus sûre
        if (@($c.elements | Where-Object { $_ -match '\b(1[5-9]\d\d|20\d\d)\b' }).Count -ge $n / 2) { $s += 1 }
        $s += [math]::Min(2, @($mots | Where-Object { (Sans-Accents $c.section) -match [regex]::Escape($_) }).Count)
        [pscustomobject]@{ c = $c; s = $s }
    }
    $m = @($notes | Sort-Object s -Descending)[0]
    if ($m -and $m.s -ge 4 -and $m.c.type) { return $m.c }   # une liste qui ne parle pas de ce qu'on cherche ne sert pas (mieux vaut rien)
    return $null
}

# Le SUJET de la liste (« Zelda » dans « les jeux Zelda sortis sur Nintendo Switch ») doit être dans le titre de la page : sinon la page
# « Nintendo Switch » donnait la liste de ses éditions. Sujet = le 1er nom propre de la question, sinon le 1er mot utile de la recherche.
$sujet = ''
$mp = [regex]::Match($Question.Trim(), '(?<=\S\s+(?:\S+\s+)*?)\p{Lu}[\p{L}\d''-]{2,}')
if ($mp.Success) { $sujet = Sans-Accents $mp.Value }
else { $sujet = @((Sans-Accents $Quoi) -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 4 -and $_ -notmatch "^($reType|liste|plus|grand\w*|petit\w*|sorti\w*|quel\w*|donne|tous|toutes|meilleur\w*|premier\w*|dernier\w*|films?|saisons?|episodes?|albums?|jeux|romans?|livres?|villes?)$" })[0] }
# Les AUTRES noms propres de la question sont des critères (« Nintendo Switch » dans « les jeux Zelda sortis sur Nintendo Switch ») :
# la page de la série donne tous les jeux ; seuls les éléments qui citent ces critères sont gardés (s'il y en a, et pas tous).
# (le nom du sujet en plusieurs mots, « Breaking Bad », « Harry Potter », n'est pas un critère : seuls les noms propres d'après)
$nomSujet = @((Sans-Accents ([regex]::Match($Question.Trim(), '(?<=\S\s+(?:\S+\s+)*?)\p{Lu}[\p{L}\d''-]*(\s+\p{Lu}[\p{L}\d''-]*)*').Value)) -split '\s+')
$crit = @([regex]::Matches($Question.Trim(), '(?<=\S\s+(?:\S+\s+)*?)\p{Lu}[\p{L}\d''-]{1,}') | ForEach-Object { Sans-Accents $_.Value } | Where-Object { $_ -ne $sujet -and $_ -notin $nomSujet } | Select-Object -Unique)
function Filtrer-Criteres($els) {
    if (-not $crit.Count) { return @() }
    $f = @($els | Where-Object { $e = Sans-Accents $_; -not @($crit | Where-Object { $e -notmatch "\b$([regex]::Escape($_))\b" }).Count })
    if ($f.Count -lt @($els).Count) { return $f } else { return @() }
}
$pages = @()
if ($Html) { $pages = @([pscustomobject]@{ titre = $(if ($Titre) { $Titre } else { $Quoi }); html = [IO.File]::ReadAllText($Html, [Text.Encoding]::UTF8) }) }
else {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $api = 'https://fr.wikipedia.org/w/api.php?format=json&formatversion=2'
    $titres = @()
    # deux recherches : « liste … » d'abord (les pages « Liste des épisodes de … »), puis la demande telle quelle
    # 3e essai en vrai (09/12) : « jeux Zelda Nintendo Switch » ne trouvait que des pages Switch ; « liste jeux zelda » trouve la page de la série
    $motType = [regex]::Match($qSA, "\b($(@($types.Keys) -join '|'))\b").Value
    $rqs = @("liste $Quoi", $Quoi); if ($sujet -and $crit.Count) { $rqs = @("liste $motType $sujet") + $rqs }
    foreach ($rq in $rqs) {
        try { $titres += @((Invoke-RestMethod "$api&action=query&list=search&srlimit=3&srsearch=$([uri]::EscapeDataString($rq))" -TimeoutSec 15 -UserAgent 'oOTA-assistant-local/1.0').query.search.title) } catch {}
    }
    $titres = @($titres | Select-Object -Unique | Select-Object -First 5)
    if (-not $titres.Count) { Write-Output "AUCUNE LISTE : Wikipédia n'a rien trouvé pour « $Quoi » (ou pas d'Internet)."; exit 0 }
    foreach ($t in $titres) {
        try { $pages += [pscustomobject]@{ titre = $t; html = [string](Invoke-RestMethod "$api&action=parse&redirects=1&prop=text&page=$([uri]::EscapeDataString($t))" -TimeoutSec 20 -UserAgent 'oOTA-assistant-local/1.0').parse.text } } catch {}
    }
}
$meil = $null; $pageM = $null; $scoreM = -1
$motsQ = @($qSA -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 4 -and $_ -notmatch '^(liste|quels?|quelles?|sont|donne|cite|tous|toutes|avec|dans|leur|leurs)$' } | Select-Object -Unique)
foreach ($p in $pages) {
    if ($sujet -and (Sans-Accents $p.titre) -notmatch [regex]::Escape($sujet)) { continue }
    $cands = @(Listes-Page $p.html $p.titre)
    $filt = @($cands | Where-Object { $_.type } | ForEach-Object { Filtrer-Criteres $_.elements } | Select-Object -Unique)
    if ($filt.Count) { $meil = [pscustomobject]@{ section = "éléments qui citent « $($crit -join ' ') »"; elements = $filt; type = $true }; $pageM = $p.titre; break }
    $c = Meilleure $cands $p.titre
    # 3e essai en vrai (09/12) : « les 5 plus grandes villes du Maroc » -> « Liste des villes du Maroc » (A à Z) au lieu de « Liste des grandes
    # villes du Maroc par population » : la page dont le TITRE reprend le plus de mots de la question passe devant
    $sc = @($motsQ | Where-Object { (Sans-Accents $p.titre) -match "\b$([regex]::Escape($_))" }).Count
    if ($c -and ($sc -gt $scoreM -or ($sc -eq $scoreM -and ((@($c.elements).Count -le 60) -or -not $meil) -and (-not $meil -or ((Sans-Accents $p.titre) -match '^liste' -and (Sans-Accents $p.titre) -match $reType))))) { $meil = $c; $pageM = $p.titre; $scoreM = $sc }
}
if (-not $meil) { Write-Output "AUCUNE LISTE : pas de liste de « $reType » trouvée dans les pages Wikipédia lues ($(($pages | ForEach-Object { $_.titre }) -join ' ; '))."; exit 0 }
$el = @($meil.elements | Select-Object -Unique)
# « les 5 plus grandes… », « les 3 premiers… » : les N premiers éléments, dans l'ordre de la page (3e essai en vrai, 09/12 : le 4B
# avait 39 villes et a changé l'ordre du classement)
$nombres = @{ deux = 2; trois = 3; quatre = 4; cinq = 5; six = 6; sept = 7; huit = 8; neuf = 9; dix = 10 }
if ($qSA -match '\bles (\d{1,2}|deux|trois|quatre|cinq|six|sept|huit|neuf|dix) (plus|premier|premiers|premieres)\b') {
    $mn = $Matches[1]; $nb = if ($mn -match '^\d+$') { [int]$mn } else { $nombres[$mn] }
    if ($nb -ge 1 -and $nb -lt $el.Count) { $el = @($el | Select-Object -First $nb); $meil.section = "$($meil.section), les $nb premiers dans l'ordre de la page" }
}
Write-Output "LISTE : $($meil.section) ($($el.Count) éléments, page Wikipédia « $pageM », https://fr.wikipedia.org/wiki/$([uri]::EscapeDataString(($pageM -replace ' ', '_'))))"
$el | Select-Object -First 60 | ForEach-Object { "- $_" }
if ($el.Count -gt 60) { "- … et $($el.Count - 60) autre(s)" }
