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
# 03/12/2026 (bilan du soir) : le même jour, après la correction, l'utilisateur l'a redemandé autrement (dicté) : « faut que je te donne le
# fichier complet ou son emplacement, c'est ça ? », « Je le dépose dans un fichier, je te le donne, comment je fais pour que tu
# puisses le lire ? » -> le modèle a répondu de tête « dis-moi son nom » (sans glisser, !fichier, Alt+V). $reCommentDonner ne
# connaissait qu'une tournure. La question se reconnaît maintenant à son sens, quelle que soit la phrase : un fichier, un geste de
# l'utilisateur VERS oOTA (« te le donne », « pour que tu puisses le lire ») et une question de méthode. Pas : « je te donne
# rapport.pdf, résume-le » (un fichier nommé : c'est une demande), ni « comment ouvrir un pdf ? » (rien vers oOTA).
$reFichierDonne = '(?i)\b(fichiers?|pdf|documents?|images?|photos?|captures?|scans?|docs?|word|pi[eè]ces? jointes?)\b'
$reVersOota = "(?i)\bte (le |la |les |l.)?(donne[rsz]?|envoie[rsz]?|envoyer|mets|mettre|passe[rsz]?|transmet[st]?|transmettre|joins|joindre|montre[rsz]?|d[eé]pose[rsz]?|file[rsz]?|partage[rsz]?|fai[st] (lire|passer)|faire (lire|passer))\b|\bpour (que|qu.) ?tu (le |la |les |l.)?(puisses?|pourras|arrives? [àa]) (le |la |les |l.)?(lire|voir|ouvrir|r[eé]sumer|recevoir|avoir|analyser|corriger)\b|\bpour (que|qu.) ?tu (le |la |les |l.)?(lises?|voies?|ouvres?|r[eé]sumes?|re[çc]oives?|aies)\b"
$reMethode = "(?i)\?|\bcomment\b|\bqu.est[- ]ce (que|qu.) ?(je|j.|on) (fai[st]|dois|doit)\b|\bfaut[- ](il|que je|que j.)|\bje dois\b|\bo[uù] (je|est-ce que je)\b|\bc.est [çc]a\b"
function Est-Question-Comment-Donner([string]$q) {
    $s = Sans-Interpellation (Sans-Annexes $q)
    if ($s -match $reCommentDonner -and ($s -match $reFichierDonne -or $s -match '(?i)\btextes?\b')) { return $true }
    if ($s -match '(?i)\S\.(pdf|docx?|odt|txt|rtf|xlsx?|csv|pptx?|png|jpe?g|gif|bmp|webp|heic)\b') { return $false }   # un fichier nommé : une vraie demande
    return ($s -match $reFichierDonne -and $s -match $reVersOota -and $s -match $reMethode)
}
# 03/12/2026 (l'utilisateur, 7 h 21) : « mais tu ne peux pas lire les PDF ? » -> « je ne trouve pas ce document » ; « C'est juste une
# question, est-ce que tu peux lire les PDF ? » -> deux réponses de tête qui se contredisent (non, puis oui avec Tesseract).
# « tu peux … ? » est une demande polie quand l'objet est PRÉCIS (« tu peux ouvrir le bloc-notes ? », « … ce fichier »). Quand
# l'objet est un GENRE de choses (« les PDF », « des images ») ou que l'utilisateur dit que c'est une question, il demande ce qu'oOTA
# sait faire. Pas : un fichier nommé (« tu peux lire rapport.pdf ? » reste une demande).
$reGenreChoses = "(pdf|images?|photos?|vid[eé]os?|documents?|fichiers?|words?|excels?|captures?( d.[eé]cran)?|scans?|mails?|e-mails?|sms|messages?|sites?|pages? web|audios?|musiques?|textes?|tableaux?|langues?)"
$reCapaciteGenre = "(?i)(\btu (ne |n.)?(peux|pourrais|sais|saurais)( pas)?|\b(peux|pourrais|sais|saurais)[- ]tu)( m.| me)? \p{L}+(er|ir|re|oir) (les|des|de|d.) ?$reGenreChoses\b"
$reJusteQuestion = "(?i)\b(juste|simple|petite|c.est) (une )?question\b|\bpar curiosit[eé]\b|\bje (demande|me demande) (juste|seulement)\b"
# 04/12/2026 (bilan du soir) : « on ma dit que pouvais lire les image et pdf c'est vrès ? » (12 h 07) -> pris pour « lis cette
# image » -> « je ne trouve pas l'image ». De même « il paraît que tu lis les pdf ? », « on m'a dit que tu savais lire les
# images, c'est vrai ? ». Une capacité RAPPORTÉE par un tiers (« on m'a dit QUE… », « il paraît QUE… », « tu es censée… »)
# puis appliquée à un GENRE de choses (les pdf, des images) est une question sur ce qu'oOTA sait faire, pas un fichier à lire.
# Reconnue au sens, quelle que soit la phrase. Pas : « on m'a dit DE lire les mails » (une consigne, pas « que »), ni un
# fichier nommé (exclu plus haut, « on m'a dit de lire rapport.pdf »).
$reRapportQue = "(?i)\b(on\s+(m['’ ]?a\s+)?(dit|racont[eé]e?|signal[eé]e?|affirm[eé]e?|assur[eé]e?|expliqu[eé]e?)|on\s+dit|il\s+se\s+dit|il\s+para[iî]t|para[iî]t|j['’ ]?ai\s+(entendu|lu|vu|compris|cru\s+comprendre))\s+(que|qu['’])\b|\btu\s+(es|serais|[eé]tais)\s+(cens[eé]e?|suppos[eé]e?)\b"
$reVerbeLecture = "\b(li[rs]|lisai|voi|regard|ouvr|r[eé]sum|analys|corrig|scann|trait|g[eè]r|comprend|reconna|convert|transcri|d[eé]cri|extrai|affich)\p{L}*"
function Est-Capacite-Rapportee([string]$s) {
    return ($s -match $reRapportQue -and $s -match "$reVerbeLecture\s+(les|des|un|une|le|la|du|de|d['’]|[àa])?\s*$reGenreChoses")
}
function Est-Question-Savoir-Faire([string]$q) {
    $s = Sans-Interpellation (Sans-Annexes $q)
    if ($s.Length -gt 250) { return $false }
    if ($s -match $reSavoirFaire -or $s -match $reCommentDonner -or (Est-Question-Comment-Donner $q)) { return $true }
    if ($s -match '(?i)\S\.(pdf|docx?|odt|txt|rtf|xlsx?|csv|pptx?|png|jpe?g|gif|bmp|webp|heic)\b|[a-z]:\\') { return $false }   # un fichier nommé : une vraie demande
    return ($s -match $reCapaciteGenre -or (Est-Capacite-Rapportee $s) -or ($s -match $reJusteQuestion -and $s -match '(?i)\b(tu (ne |n.)?(peux|pourrais|sais)|(peux|pourrais|sais)[- ]tu)\b'))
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
    if (Est-Question-Comment-Donner $q) {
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
