# modules\capacites.ps1 : oOTA sait ce qu'elle sait faire (02/12/2026, demande de l'utilisateur : « il faut qu'oOTA sache ce qu'elle sait
# faire, comme ça quand je lui dis "tu sais faire ça ?", elle me répond oui ou non »).
# Avant : « comment je peux te donner un pdf ? » était pris pour « résume ce pdf » (15 s de recherche, « je ne trouve pas ce
# document ») ; une question « tu sais… ? » passait par l'aiguillage et un modèle répondait de mémoire, parfois faux.
# Maintenant la réponse vient du catalogue capacites.json (écrit d'après les vrais outils et fiches d'oOTA), écrite par le code :
# « oui, je sais … ; dis par exemple « … » », ou « non : la raison, et ce que je peux faire à la place ». Pas dans le catalogue :
# oOTA dit franchement qu'elle n'est pas sûre et propose d'essayer.

$script:fichierCapacites = Join-Path $PSScriptRoot '..\capacites.json'
$script:capacites = $null
function Lire-Capacites {
    if ($null -eq $script:capacites) {
        try { $script:capacites = @(([IO.File]::ReadAllText($script:fichierCapacites, [Text.Encoding]::UTF8) | ConvertFrom-Json).capacites) } catch { $script:capacites = @() }
    }
    return $script:capacites
}
# « tu sais faire X ? », « tu es capable de X ? », « c'est possible de X ? », « tu arrives à X ? », « tu connais un moyen de X ? »,
# « comment je peux te donner X ? ». PAS « tu sais quelle heure il est ? » ni « tu sais où est X ? » (une question d'information,
# sans verbe à l'infinitif), ni « tu peux ouvrir le bloc-notes ? » (une demande polie : on le fait).
$reSavoirFaire = "(?i)^\W*((est[- ]ce que|est ce que|dis[- ]moi( si)?|au fait|alors|et|mais|bon|ok|salut|bonjour|oota)[\s,!.]+)*(tu (sais|sait|saurais|saurait|sauras)( (le|la|les|me|m.|te|en|y|l.))?\s+(faire\b|\p{L}+(er|ir|re|oir)\b)|tu (es|est|serais|serait) (capable|cap)\b|tu (arrives?|arriverais|r[eé]ussis) [àa] |(c.est|ce serait|est[- ]ce|ca serait|[çc]a serait) (possible|faisable) de|tu (connais|as) (un moyen|une fa[çc]on|une solution) (de|pour)|tu (g[eè]res?|prends? en charge|comprends?) (les|des|le|la)\b)"
$reCommentDonner = "(?i)\bcomment (je )?(peux[- ]je |je peux |on peut |faire pour |je dois |je fais pour )?(te |t.)(donner|envoyer|joindre|montrer|transmettre|passer|faire lire|faire passer)\b"
$reListeCapacites = "(?i)\b(qu.est[- ]ce que|que|quoi) (tu sais|tu peux|sais[- ]tu|peux[- ]tu) faire\b|\btu sais faire quoi\b|\btes (capacit[eé]s|fonctions|comp[eé]tences)\b|\b[àa] quoi tu sers\b|\bce que tu sais faire\b|^\s*!capacit[eé]s?\s*$"
function Est-Question-Savoir-Faire([string]$q) {
    $s = Sans-Interpellation (Sans-Annexes $q)
    if ($s.Length -gt 250) { return $false }
    return ($s -match $reSavoirFaire -or $s -match $reCommentDonner)
}
function Est-Question-Liste-Capacites([string]$q) { $q -match '^\s*!capacit[eé]s?\s*$' -or (Sans-Interpellation (Sans-Annexes $q)) -match $reListeCapacites }   # (la commande se lit sur la phrase brute : le nettoyage retire le « ! »)

# la capacité la plus proche : chaque motif reconnu compte pour sa longueur (le plus précis l'emporte : « envoyer un mail » devant
# « mail ») ; $null si rien ne correspond
function Capacite-Pour([string]$q) {
    $s = (Sans-Accents ((Sans-Interpellation (Sans-Annexes $q)).ToLower())) -replace "[’']", "'"
    $meilleure = $null; $note = 0
    foreach ($c in (Lire-Capacites)) {
        $n = 0
        foreach ($m in @($c.mots)) { try { $r = [regex]::Match($s, [string]$m); if ($r.Success) { $n += [math]::Max(3, $r.Length) } } catch {} }
        if ($n -gt $note) { $note = $n; $meilleure = $c }
    }
    return $meilleure
}
# « tu sais faire ça ? » : « ça » = ce dont on vient de parler (la demande d'avant, puis la réponse d'avant)
function Sujet-Capacite([string]$q) {
    $s = Sans-Interpellation (Sans-Annexes $q)
    $reste = [regex]::Replace($s, $reSavoirFaire, '') -replace '(?i)\b(faire|le|la|les|ça|ca|cela|ceci|ce truc|pareil)\b', '' -replace '[\s?!.,]+', ' '
    if ($reste.Trim().Length -ge 3) { return $q }
    $avant = @($historique | Select-Object -Last 2 | ForEach-Object { [string]$_.content }) -join ' '
    if ($avant) { return $avant }
    return $q
}
function Repondre-Capacite([string]$q) {
    if ($q -match $reCommentDonner -and $q -match '(?i)fichier|pdf|image|photo|document|capture|doc\b|word|texte') {
        $c = @(Lire-Capacites | Where-Object { $_.id -eq 'recevoir-fichier' })[0]
        return "oui, tu peux me donner un fichier, de trois façons :`n- **glisse-le** depuis l'explorateur sur ma fenêtre (son chemin s'écrit tout seul), puis Entrée ;`n- tape **!fichier** pour le choisir dans la fenêtre Windows habituelle ;`n- **Alt+V** colle un fichier copié (clic droit > Copier) ou une image copiée (capture d'écran Win+Maj+S).`nJe te propose alors quoi en faire (le résumer, lire son texte, le lire à voix haute, corriger ses fautes), et tes questions suivantes portent sur lui."
    }
    $c = Capacite-Pour (Sujet-Capacite $q)
    if (-not $c) {
        return "je ne suis pas sûre : ce n'est pas dans la liste de ce que je sais faire. Je peux quand même essayer (Goose agit sur le PC, ou je cherche sur Internet comment faire) : redis-le comme une demande, par exemple « fais … ». Tape **!capacites** pour voir tout ce que je sais faire."
    }
    if ($c.oui) { return "oui, je sais $($c.quoi). Dis-moi par exemple : « $($c.exemple) »." }
    return "non, je ne sais pas $($c.quoi) : $($c.raison). Par contre, $($c.alternative)."
}
function Texte-Capacites {
    $l = New-Object Collections.ArrayList
    [void]$l.Add("voici ce que je sais faire (lu dans ma liste, rien d'inventé) :")
    foreach ($g in @(Lire-Capacites | ForEach-Object { $_.groupe } | Select-Object -Unique)) {
        [void]$l.Add("`n**$g**")
        foreach ($c in @(Lire-Capacites | Where-Object { $_.groupe -eq $g })) { [void]$l.Add("- $($c.quoi)$(if ($c.oui) { " (ex. : « $($c.exemple) »)" } else { " : $($c.raison)" })") }
    }
    [void]$l.Add("`nDemande-moi « tu sais faire … ? » pour une chose précise.")
    return ($l -join "`n")
}
