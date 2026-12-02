# modules\habitudes.ps1 : ce que l'utilisateur demande souvent (chantier 4, 02/12/2026).
# Demande de l'utilisateur : « une mémoire de tes habitudes, très intéressant, il faut mettre ça » : ce qu'il redemande souvent doit aller
# plus vite, sans repasser par les mêmes hésitations. Trois usages, tous décidés par le code à partir des VRAIS dossiers de demande
# (amelioration\donnees\parcours.jsonl), jamais d'une supposition :
#   1. une demande déjà faite plusieurs fois, réussie la dernière fois, reprend la même décision (pas d'aiguilleur IA, 5 à 10 s) ;
#   2. si c'était un outil, les mêmes paramètres sont repris (pas de 4B pour les choisir, ~7 s), toujours vérifiés par le code ;
#   3. une valeur qui manque reprend la valeur habituelle (« la météo » sans ville -> la ville la plus demandée).
# Ne compte pas : les bancs, les tests, les fenêtres d'essai de Claude (ce ne sont pas les habitudes de l'utilisateur), une demande
# qui a eu un incident (outil en échec, juge qui refuse, relance), ou qui a été suivie d'un reproche.
# Le journal est lu UNE fois par session (lecture du fichier entier + un seul décodage JSON : ~1 s), puis tenu à jour en mémoire :
# avant, Exemples-Reussis relisait 2 000 lignes à CHAQUE appel d'outil (2,6 s mesurées le 02/12).

$script:memoireParcours = $null; $script:memoireParcoursFichier = ''
$script:cacheHabitudes = $null; $script:cacheHabitudesTaille = -1
function Parcours-Memoire {
    if ($null -eq $script:memoireParcours -or $script:memoireParcoursFichier -ne $fichierParcours) {   # (un autre journal : celui des tests)
        $script:memoireParcoursFichier = $fichierParcours; $script:cacheHabitudes = $null; $script:cacheHabitudesTaille = -1
        $script:memoireParcours = New-Object System.Collections.ArrayList
        try {
            if (Test-Path -LiteralPath $fichierParcours) {
                $lignes = [IO.File]::ReadAllLines($fichierParcours, [Text.Encoding]::UTF8)
                $deb = [math]::Max(0, $lignes.Count - 3000)
                $bloc = @($lignes[$deb..($lignes.Count - 1)] | Where-Object { $_ -and $_.Trim().StartsWith('{') })
                $objets = $null
                try { $objets = ('[' + ($bloc -join ',') + ']') | ConvertFrom-Json } catch { $objets = $null }
                if ($null -eq $objets) { $objets = @($bloc | ForEach-Object { try { $_ | ConvertFrom-Json } catch {} }) }   # une ligne abîmée : une par une
                foreach ($o in @($objets)) { if ($o) { [void]$script:memoireParcours.Add($o) } }
            }
        } catch {}
    }
    return , $script:memoireParcours
}
# appelé par Fin-Parcours avec la ligne qu'il vient d'écrire : la mémoire reste à jour sans relire le fichier
function Ajouter-Memoire-Parcours([string]$ligneJson) {
    if ($null -eq $script:memoireParcours) { return }
    try { [void]$script:memoireParcours.Add(($ligneJson | ConvertFrom-Json)) } catch {}
}
# la « clé » d'une demande : ses mots importants, sans accents, triés (« ouvre la calculatrice » = « la calculatrice, ouvre-la »)
function Cle-Habitude([string]$q) { (@(Mots-Cles $q) | Sort-Object -Unique) -join ' ' }
# une demande qui dépend de la conversation (« ferme-le », « encore », « la même ») n'est pas une habitude : son sens change
# (vu dans le vrai journal le 02/12 : « laisse tomber ce rappel », « reviens en arrière stp », « et dans mon ancien pc ya quoi » revenaient
# plusieurs fois : rejouer leur décision ou leurs paramètres agirait sur la chose d'une AUTRE conversation)
$reDependConversation = "(?i)\b([çc]a|cela|celui|celle|ceux|celles|encore|continue|suite|aussi|pareil|m[eê]me chose|la m[eê]me|le m[eê]me|refais|recommence|l[àa]-dessus|dessus)\b|-(le|la|les|lui|leur)\b|\b(l|m|t)'(as|ai|a|ouvre|lance|ferme)\b|\bl'(ouvr|lanc|ferm|install|d[eé]sinstall|supprim|effac|envoi|envoy|mett|met|lis|lir|copi|d[eé]plac|renomm|gard|utilis|essai|imprim|montr|affich|r[eé]par|corrig|modifi)\w*|^\W*(et|mais|puis|alors|sinon|du coup|ok|okay|oui|ouais|non|d.accord|vas[- ]y|bon)\b|\b(ce|cet|cette|ces) \p{L}|\b(annule\w*|reviens? en arri[eè]re|d[eé]fai[st]|comme avant|laisse tomber|oublie)\b"
$reReprocheApres = "^\W*(non\b|pas (ça|ca|celui)|c.est (faux|pas (ça|ca|bon))|tu (t.es|tes) tromp|n.importe quoi|ça marche pas|ca marche pas|t.as rien fait)"
# Calcul INCRÉMENTAL (02/12 : 2,2 s pour 3 000 dossiers ; refait à chaque demande, ça aurait coûté plus que ça ne rapporte) : seuls
# les dossiers arrivés depuis le dernier calcul sont lus. Un reproche juste après une demande la rend ratée, même après coup.
$script:groupesHabitudes = @{}; $script:habitudesLus = 0; $script:derniereCleHabitude = $null
# Avant le 23/11/2026 à 18 h, les fenêtres d'essai de Claude ne gardaient pas leur transcription : leurs demandes ne se distinguent plus
# de celles de l'utilisateur (amelioration\marquer-essais.ps1 marque tout ce qui est reconnaissable depuis). Plus ancien = ignoré.
$debutHabitudesFiables = '2026-11-23T18:00:00'
function Habitudes {
    $mem = Parcours-Memoire
    if ($script:cacheHabitudesTaille -lt 0) { $script:groupesHabitudes = @{}; $script:habitudesLus = 0; $script:derniereCleHabitude = $null }   # mémoire rechargée : tout recompter
    if ($script:cacheHabitudes -and $script:cacheHabitudesTaille -eq $mem.Count) { return $script:cacheHabitudes }
    $groupes = $script:groupesHabitudes
    for ($i = $script:habitudesLus; $i -lt $mem.Count; $i++) {
        $p = $mem[$i]
        if (-not $p -or $p.banc -or $p.essai -or -not $p.demande) { continue }
        if ([string]$p.date -lt $debutHabitudesFiables) { continue }
        # un reproche (« non c'est pas ça ») rend ratée la demande d'avant, déjà comptée
        if ([string]$p.demande -match $reReprocheApres -and $script:derniereCleHabitude -and $groupes.ContainsKey($script:derniereCleHabitude)) { $groupes[$script:derniereCleHabitude].reussi = $false }
        $script:derniereCleHabitude = $null
        $q = [string]$p.demande
        if ($q.Trim().StartsWith('!') -or $q -match $reDependConversation) { continue }
        $cle = Cle-Habitude $q
        if (@($cle -split ' ').Count -lt 2) { continue }
        $dec = @($p.etapes | Where-Object { $_.quoi -eq 'decision' }) | Select-Object -Last 1
        if (-not $dec -or -not $dec.type -or $dec.type -in 'parler', 'chaine', 'projet') { continue }
        $reussi = -not $p.incidents
        # paramètres repris seulement si la demande n'a lancé qu'UN outil, une fois (« volume à 45 et coupe le bluetooth » en lance deux :
        # rejouer le dernier seul ferait la moitié du travail) ; sinon seule la décision est reprise
        $outils = @($p.etapes | Where-Object { $_.quoi -eq 'outil' })
        $outil = if ($outils.Count -eq 1) { $outils[0] } else { $null }
        if (-not $groupes.ContainsKey($cle)) { $groupes[$cle] = [pscustomobject]@{ cle = $cle; n = 0; exemple = ''; derniere = ''; reussi = $false; type = ''; fiche = ''; sujet = ''; outil = ''; params = $null } }
        $g = $groupes[$cle]
        $g.n++; $g.exemple = $q; $g.derniere = [string]$p.date; $g.reussi = $reussi   # la DERNIÈRE fois décide (une demande ratée puis redite n'est pas sûre)
        $g.type = [string]$dec.type; $g.fiche = [string]$dec.fiche; $g.sujet = [string]$dec.sujet
        $g.outil = if ($outil -and $outil.ok) { [string]$outil.nom } else { '' }
        $g.params = if ($outil -and $outil.ok) { $outil.params } else { $null }
        $script:derniereCleHabitude = $cle
    }
    $script:habitudesLus = $mem.Count
    $script:cacheHabitudes = @($groupes.Values | Where-Object { $_.n -ge 2 } | Sort-Object n -Descending)
    $script:cacheHabitudesTaille = $mem.Count
    return $script:cacheHabitudes
}
# l'habitude qui correspond EXACTEMENT à la demande (mêmes mots importants), si la dernière fois a réussi ; sinon $null
function Habitude-Pour([string]$q) {
    # un banc, une simulation ou un rejeu de nuit mesurent l'aiguillage : une habitude le court-circuiterait et cacherait une régression
    if ($Test -or $Simuler -or $env:OOTA_SANS_HABITUDES) { return $null }
    if (-not $q -or $q.Trim().StartsWith('!') -or $q -match $reDependConversation) { return $null }
    $cle = Cle-Habitude $q
    if (@($cle -split ' ').Count -lt 2) { return $null }
    $h = @(Habitudes | Where-Object { $_.cle -eq $cle }) | Select-Object -First 1
    if ($h -and $h.reussi) { return $h }
    return $null
}
# la valeur la plus demandée pour un paramètre d'outil (ex. la ville de la météo) ; $null si aucune ne revient au moins 2 fois
function Valeur-Habituelle([string]$quoi) {
    $vals = @()
    foreach ($p in (Parcours-Memoire)) {
        if (-not $p -or $p.banc -or $p.essai -or [string]$p.date -lt $debutHabitudesFiables) { continue }
        if ($quoi -eq 'ville-meteo') {
            foreach ($e in @($p.etapes)) {
                if ($e.quoi -ne 'reponse') { continue }
                $m = [regex]::Match([string]$e.texte, 'la météo à ([^(\r\n]+?) \(')
                if ($m.Success) { $vals += $m.Groups[1].Value.Trim() }
            }
        }
    }
    $top = @($vals | Group-Object | Where-Object { $_.Count -ge 2 } | Sort-Object Count -Descending) | Select-Object -First 1
    if ($top) { return $top.Name }
    return $null
}
# « qu'est-ce que je te demande souvent ? » / !habitudes : la liste, écrite par le code
$reQuestionHabitudes = "(?i)^\s*!habitudes?\s*$|\b(mes|les) habitudes\b.{0,30}\b(avec toi|tu connais|connais[- ]tu|que tu as (vu|rep[eé]r[eé])|tu as rep[eé]r)|\b(qu.est[- ]ce que|que|quoi) (est[- ]ce que )?je (te )?(demande|fais) (le plus )?(souvent|tout le temps|le plus)\b|\btu connais mes habitudes\b|\bquelles sont mes habitudes\b|\bje te demande quoi (le plus )?souvent\b"
function Texte-Habitudes {
    $hs = @(Habitudes | Where-Object { $_.reussi } | Select-Object -First 10)
    if (-not $hs.Count) { return "je n'ai pas encore repéré d'habitude : il faut qu'une même demande revienne au moins deux fois et réussisse." }
    $l = @($hs | ForEach-Object { "- « $($_.exemple) » ($($_.n) fois$(if ($_.outil) { ", outil $($_.outil)" }))" })
    $v = Valeur-Habituelle 'ville-meteo'
    "voici ce que tu me demandes le plus souvent (lu dans mes dossiers de demande, rien d'inventé) :`n$($l -join "`n")$(if ($v) { "`nTa ville habituelle pour la météo : $v." })`nCes demandes vont plus vite : je reprends ce qui a marché la dernière fois, sans hésiter."
}
