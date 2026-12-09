# modules\correcteur.ps1 : correcteur rapide (chantier 5, 02/12/2026).
# Demande de l'utilisateur : « un correcteur : je lui dis "corrige-moi ça" et il me le corrige rapidement ; il peut s'aider de tout Internet,
# d'un modèle externe ». Avant : « corrige les fautes » partait à l'expert rédaction (gemma4, 8 Go à charger : 9 s à 1 min), qui
# réécrivait parfois des phrases justes.
# Méthode (chacun fait ce qu'il fait le mieux) :
#   1. LanguageTool (correcteur d'orthographe et de grammaire libre, très bon en français ; api.languagetool.org, ~1,5 s) REPÈRE les
#      fautes, avec ses propositions ;
#   2. le petit modèle déjà chargé CHOISIT la bonne correction selon le sens (« coli » -> « colis », pas « col » comme la 1re
#      proposition), sans toucher au reste ;
#   3. le code VÉRIFIE qu'il n'a rien changé d'autre ; sinon il applique lui-même les propositions de LanguageTool.
# Le texte corrigé est copié dans le presse-papiers, et la liste des changements est donnée (« recu -> reçu »).
# Sans Internet : le 8B corrige seul (dit en clair). OOTA_LANGUAGETOOL = autre adresse (serveur LanguageTool local, tests).

$reCorrection = "(?i)^\W*((salut|bonjour|oota|stp|svp)\W+)*((peux|pourrais)[- ]tu |tu (peux|pourrais) )?(me |m.)?(corrige[rz]?|v[eé]rifie[rz]?|relis)([- ]moi)?\b"
$reObjetCorrection = "(?i)\b(fautes?|orthographe|grammaire|conjugaison|accords?)\b|^\W*((salut|bonjour|oota|stp|svp)\W+)*((peux|pourrais)[- ]tu |tu (peux|pourrais) )?(me |m.)?(corrige[rz]?|relis|v[eé]rifie[rz]?)([- ]moi)?\s*(([çc]a|ce texte|ce message|cette phrase|ce mail|ce paragraphe|mon texte|le texte|ce que j.ai copi[eé]|le presse[- ]papiers?)\b|\s*[:\r\n])"
# la consigne = ce qui précède le texte à corriger (avant « : » ou le 1er retour à la ligne, 100 caractères au plus)
function Consigne-Correction([string]$q) {
    $m = [regex]::Match($q, '^[^:\r\n]{0,100}(?=[:\r\n]|$)')
    return $m.Value
}
function Est-Correction-Fautes([string]$q) {
    if (-not $q) { return $false }
    $c = Consigne-Correction $q
    if ($c -notmatch $reCorrection) { return $false }
    if ($c -notmatch $reObjetCorrection -and $q -notmatch $reObjetCorrection) { return $false }
    # du code, une page, un jeu, un fichier à modifier : ce n'est pas un texte collé (chemins habituels : expert code, Goose)
    if ($c -match "(?i)\b(code|script|programme|fonction|page|site|jeu|serpent|html|python|powershell|fichier|document|dossier)\b|\.[a-z]{2,4}\b") { return $false }
    return $true
}
# le texte à corriger : après « : » ou le 1er retour à la ligne ; sinon celui que l'utilisateur vient de copier
function Texte-A-Corriger([string]$q) {
    $c = Consigne-Correction $q
    $reste = $q.Substring($c.Length).TrimStart(':', ' ', "`r", "`n").Trim()
    $reste = $reste.Trim([char]0x00AB, [char]0x00BB, '"', [char]0x201C, [char]0x201D).Trim()
    # un texte écrit après « : » est à corriger même d'un seul mot (jamais le presse-papiers à sa place)
    $apresDeuxPoints = $reste -and $q.Length -gt $c.Length -and $q[$c.Length] -eq ':'
    if ($apresDeuxPoints -or ($reste -split '\s+').Count -ge 2) { return [pscustomobject]@{ texte = $reste; source = 'demande' } }
    try { $pp = [string](Get-Clipboard -Raw -ErrorAction Stop) } catch { $pp = '' }
    if ($pp -and ($pp.Trim() -split '\s+').Count -ge 2 -and $pp.Length -le 20000 -and $pp.Trim() -notmatch '^[a-z]:\\[^\r\n]*$') { return [pscustomobject]@{ texte = $pp.Trim(); source = 'presse-papiers' } }
    return $null
}
function Appeler-LanguageTool([string]$texte) {
    $url = if ($env:OOTA_LANGUAGETOOL) { $env:OOTA_LANGUAGETOOL } else { 'https://api.languagetool.org/v2/check' }
    $req = [Net.HttpWebRequest]::Create($url); $req.Method = 'POST'; $req.Timeout = 15000
    $req.ContentType = 'application/x-www-form-urlencoded; charset=utf-8'; $req.UserAgent = 'oOTA'
    $corps = [Text.Encoding]::UTF8.GetBytes('language=fr&text=' + [uri]::EscapeDataString($texte))
    $s = $req.GetRequestStream(); $s.Write($corps, 0, $corps.Length); $s.Close()
    $rep = $req.GetResponse()
    try { $lu = (New-Object IO.StreamReader($rep.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd() } finally { $rep.Close() }
    return ($lu | ConvertFrom-Json)
}
# les propositions de LanguageTool appliquées par le code (de la fin vers le début, pour garder les positions)
function Appliquer-Propositions([string]$texte, $fautes) {
    foreach ($f in @($fautes | Where-Object { $_.propositions.Count } | Sort-Object debut -Descending)) { $texte = $texte.Remove($f.debut, $f.longueur).Insert($f.debut, $f.propositions[0]) }
    return $texte
}
# alignement mot à mot de deux versions (plus longue sous-suite commune) : des blocs « égal » ou « changé », avec la position de
# chaque mot d'origine dans le texte (pour savoir si LanguageTool l'avait signalé) et l'espace qui suit chaque mot corrigé
function Blocs-Changes([string]$a, [string]$b) {
    $x = @([regex]::Matches($a, '\S+') | ForEach-Object { [pscustomobject]@{ mot = $_.Value; pos = $_.Index } })
    $y = @([regex]::Matches($b, '(\S+)(\s*)') | ForEach-Object { [pscustomobject]@{ mot = $_.Groups[1].Value; sep = $_.Groups[2].Value } })
    $n = $x.Count; $m = $y.Count
    if ($n * $m -gt 250000) { return $null }
    $L = New-Object 'int[,]' ($n + 1), ($m + 1)
    for ($i = $n - 1; $i -ge 0; $i--) {
        for ($j = $m - 1; $j -ge 0; $j--) {
            if ($x[$i].mot -eq $y[$j].mot) { $v = $L[($i + 1), ($j + 1)] + 1 } else { $bas = $L[($i + 1), $j]; $droite = $L[$i, ($j + 1)]; $v = [math]::Max($bas, $droite) }
            $L[$i, $j] = $v
        }
    }
    $blocs = New-Object Collections.ArrayList; $i = 0; $j = 0; $av = @(); $ap = @()
    while ($i -lt $n -or $j -lt $m) {
        if ($i -lt $n -and $j -lt $m -and $x[$i].mot -eq $y[$j].mot) {
            if ($av.Count -or $ap.Count) { [void]$blocs.Add([pscustomobject]@{ egal = $false; x = $av; y = $ap }); $av = @(); $ap = @() }
            [void]$blocs.Add([pscustomobject]@{ egal = $true; x = @($x[$i]); y = @($y[$j]) }); $i++; $j++
        }
        elseif ($j -lt $m -and ($i -ge $n -or $L[$i, ($j + 1)] -ge $L[($i + 1), $j])) { $ap += $y[$j]; $j++ }
        else { $av += $x[$i]; $i++ }
    }
    if ($av.Count -or $ap.Count) { [void]$blocs.Add([pscustomobject]@{ egal = $false; x = $av; y = $ap }) }
    return , $blocs
}
# les mots changés entre deux versions, pour dire « recu -> reçu »
function Mots-Changes([string]$a, [string]$b) {
    $blocs = Blocs-Changes $a $b
    if ($null -eq $blocs) { return $null }
    return @($blocs | Where-Object { -not $_.egal } | ForEach-Object { ("$(@($_.x | ForEach-Object { $_.mot }) -join ' ') -> $(@($_.y | ForEach-Object { $_.mot }) -join ' ')").Trim() })
}
# 02/12/2026 (essais en vrai) : malgré « ne change rien d'autre », le modèle changeait des mots justes (« Pouvez-vous » -> « Pourriez-vous »,
# « on se voit » -> « on se verra »). Le code remet tel quel tout mot changé que LanguageTool n'avait pas signalé (ni touché), sauf
# un simple changement de majuscule, d'accent ou de ponctuation. Une vraie faute oubliée par LanguageTool reste donc à corriger soi-même.
function Garder-Seulement-Fautes([string]$orig, [string]$corr, $spans) {
    $blocs = Blocs-Changes $orig $corr
    if ($null -eq $blocs) { return $corr }
    $simple = { param($s) ((Sans-Accents $s).ToLower() -replace '[^\p{L}\p{N}]', '') }
    $sb = New-Object Text.StringBuilder
    foreach ($b in $blocs) {
        $garder = $b.egal
        if (-not $garder) {
            $xs = @($b.x); $ys = @($b.y)
            $memes = (& $simple (@($xs | ForEach-Object { $_.mot }) -join '')) -eq (& $simple (@($ys | ForEach-Object { $_.mot }) -join ''))
            $signale = $false
            if ($xs.Count) {
                $d = $xs[0].pos - 2; $f = $xs[$xs.Count - 1].pos + $xs[$xs.Count - 1].mot.Length + 2   # (mots touchant la faute)
                foreach ($s in $spans) { if ($s.debut -lt $f -and ($s.debut + $s.longueur) -gt $d) { $signale = $true; break } }
            } else { $signale = $true }   # un mot AJOUTÉ (« ne » de « je n'ai ») : gardé, il ne remplace rien de juste
            $garder = $memes -or $signale
            # 09/12/2026 (A_AMELIORER du 02/12) : un mot SIGNALÉ pouvait être remplacé par un autre mot juste (« Pouvez vous » ->
            # « Pourriez-vous ») : le modèle réécrivait au lieu de corriger. Sa version est gardée si elle reste proche de l'original
            # (une faute corrigée change peu de lettres) ou si c'est une proposition de LanguageTool ; sinon la proposition la plus
            # proche de sa version la remplace (pas forcément la 1re : « les enfant » -> « l'enfant » était faux).
            if ($signale -and -not $memes -and $xs.Count -and $ys.Count) {
                $deb = $xs[0].pos; $fin = $xs[$xs.Count - 1].pos + $xs[$xs.Count - 1].mot.Length
                $origBloc = $orig.Substring($deb, $fin - $deb); $modBloc = @($ys | ForEach-Object { $_.mot }) -join ' '
                $cands = @(foreach ($s in $spans) { if ($s.debut -ge $deb -and ($s.debut + $s.longueur) -le $fin) { foreach ($p in @($s.propositions)) { $origBloc.Remove($s.debut - $deb, $s.longueur).Insert($s.debut - $deb, $p) } } })
                $sm = & $simple $modBloc; $so = & $simple $origBloc
                $proche = (Distance-Mots $so $sm) -le [math]::Max(2, [math]::Floor($so.Length / 4))
                if ($cands.Count -and -not $proche -and -not @($cands | Where-Object { (& $simple $_) -eq $sm }).Count) {
                    $meilleur = @($cands | Sort-Object { Distance-Mots (& $simple $_) $sm } | Select-Object -First 1)[0]
                    [void]$sb.Append($meilleur + $b.y[$b.y.Count - 1].sep); continue
                }
            }
        }
        if ($garder) { foreach ($w in $b.y) { [void]$sb.Append($w.mot + $w.sep) } }
        else {
            $sep = if (@($b.y).Count) { $b.y[$b.y.Count - 1].sep } else { ' ' }
            [void]$sb.Append((@($b.x | ForEach-Object { $_.mot }) -join ' ') + $sep)
        }
    }
    return $sb.ToString().TrimEnd()
}# le modèle appelé SANS le style d'oOTA (Repondre passe au tutoiement, enlève « mon capitaine »… : il changerait « Pouvez-vous » en « Peux-tu »)
function Modele-Brut([string]$modele, [string]$sys, [string]$texte) {
    $ctx = if ($modele -eq $modeleRapide) { $ctxRapide } else { 8192 }
    $r = Envoyer @{ model = $modele; stream = $false; think = $false; options = @{ num_ctx = $ctx; temperature = 0; num_predict = [math]::Min(3000, [int]($texte.Length / 2) + 200) }
                    messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = $texte }) } 120
    return [string]$r.message.content
}
function Corriger-Texte-Modele([string]$texte) {
    $lt = $null
    try { $lt = Appeler-LanguageTool $texte } catch { $lt = $null }
    if (-not $lt) {
        # sans Internet : le 8B corrige seul (consigne stricte), et le code vérifie qu'il n'a pas réécrit le texte
        $r = Modele-Brut $modele8b "Tu corriges les fautes d'orthographe, de grammaire, d'accord et de conjugaison d'un texte français. Ne change RIEN d'autre : ni le style, ni l'ordre des mots, ni les mots justes. Réponds seulement avec le texte corrigé, sans guillemets ni commentaire." $texte
        return [pscustomobject]@{ texte = ([string]$r).Trim(); fautes = @(); source = 'le 8B seul (LanguageTool injoignable : pas d''Internet ?)' }
    }
    # (02/12, essai) les conseils de place de la virgule ne sont pas des fautes, et le modèle les suivait (« les enfants, on a mangé »
    # au lieu de « les enfants ont mangé ») : seules les fautes sont gardées
    $fautes = @($lt.matches | Where-Object { [string]$_.rule.category.id -notmatch 'VIRGULE|STYLE|REDUNDANCY|PLAIN_ENGLISH' } | ForEach-Object { [pscustomobject]@{ debut = [int]$_.offset; longueur = [int]$_.length; mot = $texte.Substring([int]$_.offset, [int]$_.length); propositions = @($_.replacements | Select-Object -First 3 | ForEach-Object { [string]$_.value }); raison = [string]$_.message } })
    if (-not $fautes.Count) { return [pscustomobject]@{ texte = $texte; fautes = @(); source = 'LanguageTool' } }
    # (02/12, essais) donner d'abord les propositions de LanguageTool ÉGARAIT les modèles (« son partie » -> « sa partie », « les enfant »
    # -> « l'enfant » : sa 1re proposition) : le 4B, le 8B et gemma4 les suivaient. Ordre inversé : le modèle corrige seul, puis
    # LanguageTool CONTRÔLE son texte ; une 2e passe (avec ces indices) seulement s'il reste des fautes.
    $consigne = "Tu corriges les fautes d'un texte français : orthographe, accords (sujet et verbe, pluriels, participes passés), conjugaison, homophones (on/ont, son/sont, a/à, et/est, ou/où, ces/ses, mon/m'ont…). Relis chaque phrase et rends-la grammaticalement juste, en gardant le sens voulu par l'auteur. Ne change rien d'autre : ni le style, ni l'ordre des mots, ni les mots justes, ni le niveau de langue. Réponds seulement avec le texte corrigé, sans guillemets ni commentaire."
    $r = ''
    try { $r = ([string](Modele-Brut $modeleRapide $consigne $texte)).Trim().Trim([char]0x00AB, [char]0x00BB, '"').Trim() } catch { $r = '' }
    $passes = 1
    if ($r) {
        $reste = @()
        try { $lt2 = Appeler-LanguageTool $r; $reste = @($lt2.matches | Where-Object { [string]$_.rule.category.id -notmatch 'VIRGULE|STYLE|REDUNDANCY|PLAIN_ENGLISH|TYPOGRAPHY' }) } catch {}
        if ($reste.Count) {
            $liste = ($reste | ForEach-Object { "- « $($r.Substring([int]$_.offset, [int]$_.length)) » : $([string]$_.message)$(if (@($_.replacements).Count) { " Propositions : $(@($_.replacements | Select-Object -First 3 | ForEach-Object { [string]$_.value }) -join ' / ')" })" }) -join "`n"
            $r2 = ''
            try { $r2 = ([string](Modele-Brut $modeleRapide "$consigne`n`nUn correcteur automatique signale encore ces endroits ; ce sont des indices, ses propositions peuvent être fausses : corrige seulement s'il y a vraiment une faute.`n$liste" $r)).Trim().Trim([char]0x00AB, [char]0x00BB, '"').Trim() } catch {}
            if ($r2) { $r = $r2; $passes = 2 }
        }
    }
    if ($r) { $r = Garder-Seulement-Fautes $texte $r @($lt.matches | ForEach-Object { [pscustomobject]@{ debut = [int]$_.offset; longueur = [int]$_.length; propositions = @($_.replacements | Select-Object -First 3 | ForEach-Object { [string]$_.value }) } }) }
    # contrôle par le code : longueur proche, et pas plus de mots changés que de fautes repérées (+ 3 oubliées), sinon les
    # propositions de LanguageTool sont appliquées telles quelles
    $ch = Mots-Changes $texte $r
    $ok = $r -and $r.Length -ge 0.8 * $texte.Length -and $r.Length -le 1.25 * $texte.Length -and ($null -eq $ch -or $ch.Count -le $fautes.Count + 3)
    if (-not $ok) { return [pscustomobject]@{ texte = (Appliquer-Propositions $texte $fautes); fautes = $fautes; source = 'LanguageTool (propositions appliquées telles quelles : le modèle avait trop changé le texte)' } }
    return [pscustomobject]@{ texte = $r; fautes = $fautes; source = "$modeleRapide, contrôlé par LanguageTool$(if ($passes -gt 1) { ' (2 passes)' })" }
}
# 09/12/2026 (essai en vrai) : « un dérangement occasionner » (pour « occasionné ») n'était vu ni par LanguageTool ni par le 4B. Règle du
# code, sûre parce que très étroite : un NOM en -ment / -tion / -sion / -age / -ité directement suivi d'un infinitif en -er, lui-même
# suivi d'une ponctuation, d'une préposition ou de la fin du texte, est un participe passé (accord en genre et en nombre avec le nom).
# shortcut: seulement les verbes en -er, et une courte liste de mots en -er qui ne sont pas des verbes ; à étendre si un cas revient.
function Corriger-Nom-Infinitif([string]$texte) {
    $re = "(?i)\b((?:le|la|un|une|du|des|ce|cette|ces|les|son|sa|ses|leur|leurs|notre|votre|mon|ma|mes)\s+\w+(?:ment|tion|sion|age|ité)s?)\s+(?!(?:hiver|enfer|cancer|laser|super|hyper)\b)(\w{3,}?)er(?=\s*[.,;:!?]|\s+(?:par|à|de|d'|dans|sur|pour|aux?|lors|suite)\b|\s*$)"
    [regex]::Replace($texte, $re, {
        param($m)
        $nom = $m.Groups[1].Value.ToLower()
        $fem = $nom -match '(tion|sion|ité|age)s?$' -and $nom -notmatch '(?<!\w)(le|un|du|ce|son|mon)\s+\w+age'
        $fin = if ($nom -match '(tion|sion|ité)s?$') { 'ée' } else { 'é' }
        if ($nom -match 's$') { $fin += 's' }
        "$($m.Groups[1].Value) $($m.Groups[2].Value)$fin"
    })
}
function Corriger-Texte-Rapide([string]$texte) {
    $c = Corriger-Texte-Modele $texte
    if ($c -and $c.texte) {
        $t2 = Corriger-Nom-Infinitif ([string]$c.texte)
        if ($t2 -cne [string]$c.texte) { $c.texte = $t2; $c.source = "$($c.source) + règle nom/participe du code" }
    }
    $c
}
# la réponse, écrite par le code
function Repondre-Correction([string]$q) {
    $t = Texte-A-Corriger $q
    if (-not $t) { return "colle le texte après « corrige : », sur la même ligne ou à la ligne, ou copie-le (Ctrl+C) puis dis « corrige ce que j'ai copié »." }
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    if ($t.source -eq 'presse-papiers') { Write-Host "  (je corrige le texte que tu as copié)" -ForegroundColor DarkGray }
    $c = Corriger-Texte-Rapide $t.texte
    if (-not $c.texte) { return "je n'ai pas réussi à corriger ce texte (ni LanguageTool ni le modèle n'ont répondu)." }
    if ($c.texte -ceq $t.texte) { return "je n'ai trouvé aucune faute dans ce texte (vérifié par $($c.source))." }
    $copie = $false; try { Set-Clipboard -Value $c.texte; $copie = $true } catch {}
    $ch = @(Mots-Changes $t.texte $c.texte | Where-Object { $_ })
    $liste = if ($ch.Count -and $ch.Count -le 25) { "`n`nCorrections : " + (($ch | ForEach-Object { "« $_ »" -replace ' -> ', ' » → « ' }) -join ', ') } else { '' }
    "voici ton texte corrigé ($([math]::Round($chrono.Elapsed.TotalSeconds)) s, $($c.source))$(if ($copie) { ' ; il est copié : Ctrl+V pour le coller' }) :`n`n$($c.texte)$liste"
}
