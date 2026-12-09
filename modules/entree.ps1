# Module « entrée » d'oOTA (refonte de l'aiguillage, étapes B, E et I, 28/11/2026) : la porte d'entrée (parler / savoir / projet /
# action) et les questions « qui a répondu ? », décidées par le code avant tout modèle. Chargé par assistant.ps1.
# « qui a répondu ? », « quel modèle as-tu utilisé ? », « c'est Goose qui l'a fait ? » : la réponse se LIT dans le dossier de la
# demande d'avant (outil qui_a_repondu), elle ne se devine pas (Goose avait inventé le modèle, diagnostic du 28/11/2026).
# (mesure du 28/11 sur les vraies phrases : l'utilisateur dicte, « c'est quelle modèle de ia qui ma donner cette reponce ? » : les fautes sont tolérées)
$reQuestionQui = "(?i)\bqui a fait quoi\b|\bqui (t.a|t.as|ta|tas|m.a|ma) (sorti|pondu|donn[eé]|dit|calcul[eé]|invent[eé]|trouv[eé]) (ç|c)a\b|\bd.o[uù] (tu sors|sort|vient|viens) (ç|c)a\b|\bc.est (quel(le)?s?|qu?elle?) (mod[eè]les?|ia|outils?|intelligence)( (de |d.)(l.)?ia)? qui (m.a|ma|t.a|a|l.a|m.as|t.as) (donn|r[eé]pon|fait|trouv|[eé]crit|v[eé]rifi)|\bquel(le)?s? (mod[eè]les?|ia)( (de |d.)(l.)?ia)? (m.a|ma) (donn|r[eé]pon)|\bqui (m.a|ma) (r[eé]pondu|donn[eé] (cette|ta|la) r[eé]pon)|\b(par )?qui (a|t.a|l.a) (r[eé]pondu|fait (ç|c)a|fait (le|ce) travail|trouv[eé] (ç|c)a|[eé]crit (ç|c)a|[eé]crit (cette|ta) r[eé]ponse|v[eé]rifi[eé])|\bquel(le)?s? (ia|mod[eè]les?|outils?|intelligences? artificielles?) (as[- ]tu|tu as|t.as|a (r[eé]pondu|fait|trouv|[eé]crit|v[eé]rifi|travaill|servi)|ont (r[eé]pondu|fait|travaill)|(est|a [eé]t[eé]|était) (utilis|charg|lanc)|tu (utilises|as utilis)|vient de)|\bc.est (goose|qui|le juge|un outil|le code|quel(le)? (ia|mod[eè]le|outil)|le (4|8|14) ?b) qui (a|l.a|les a) (r[eé]pondu|fait|trouv|[eé]crit|v[eé]rifi)"
function Est-Question-Qui([string]$q) {
    $d = (Sans-Annexes $q).Trim()
    # il colle parfois la réponse d'oOTA après sa question (« … cette reponce ? " il est illégal… ») : seule la question compte
    $i = $d.IndexOf('?'); if ($i -ge 0 -and $i -lt 140) { $d = $d.Substring(0, $i + 1) }
    $d.Length -le 140 -and $d -match $reQuestionQui
}
# 29/11/2026 (rejeu final, n°132) : « c'est quel modèle qui m'a donné cette réponse ? " il est illégal… " » -> oOTA parlait de sa
# DERNIÈRE demande (ou de rien), alors que l'utilisateur collait une réponse d'un autre jour. La réponse collée est cherchée dans les
# dossiers de demande (texte de l'étape « reponse ») : c'est CE dossier qui dit qui a répondu.
function Dossier-De-La-Reponse-Collee([string]$q) {
    $d = (Sans-Annexes $q).Trim()
    $i = $d.IndexOf('?'); if ($i -lt 0 -or $i -ge $d.Length - 8) { return $null }
    $norm = { param($t) ((Sans-Accents ([string]$t)).ToLower() -replace '[^a-z0-9]+', ' ').Trim() }
    $cite = & $norm $d.Substring($i + 1)
    # 29/11/2026 (soir, cas g55) : « qui t'as sorti ça ? " 38 × 47 = 1786 " » : citation courte faite de nombres, et la réponse disait
    # « 1 786 » (espace des milliers) ou « fois » au lieu de « × ». Une citation surtout chiffrée se compare par la suite de ses nombres.
    $nombres = { param($t) (@([regex]::Matches(([string]$t -replace '(?<=\d)[\s  .](?=\d{3}(\D|$))', ''), '\d+') | ForEach-Object { $_.Value }) -join ' ') }
    $citeN = & $nombres $d.Substring($i + 1)
    if ($cite.Length -lt 20 -and @($citeN -split ' ' | Where-Object { $_ }).Count -ge 2 -and $citeN.Length -ge 5) { $norm = $nombres; $cite = $citeN }
    elseif ($cite.Length -lt 20) { return $null }
    $cle = $cite.Substring(0, [math]::Min(60, $cite.Length))
    $trouve = { param($dos) foreach ($e in @(Champ $dos 'etapes' | Where-Object { $_ })) { foreach ($c in 'texte', 'sortie_courte') { $v = Champ $e $c; if ($v -and (& $norm $v).Contains($cle)) { return $true } } }; $false }
    $rec = @($script:dossiersRecents); for ($k = $rec.Count - 1; $k -ge 0; $k--) { if ($rec[$k] -and (& $trouve $rec[$k])) { return $rec[$k] } }
    if (-not $fichierParcours -or -not (Test-Path -LiteralPath $fichierParcours)) { return $null }
    $lignes = @(Get-Content -LiteralPath $fichierParcours -Encoding UTF8 -Tail 3000)
    for ($k = $lignes.Count - 1; $k -ge 0; $k--) {
        if (-not (& $norm $lignes[$k]).Contains($cle.Substring(0, [math]::Min(30, $cle.Length)))) { continue }   # tri rapide sur la ligne brute
        try { $dos = $lignes[$k] | ConvertFrom-Json } catch { continue }
        if ($dos -and -not $dos.banc -and [string]$dos.categorie -ne 'qui-a-repondu' -and (& $trouve $dos)) { return $dos }
    }
    return $null
}
function Reponse-Qui-A-Repondu([string]$q) {
    if (-not (Est-Question-Qui $q)) { return $null }
    $colle = Dossier-De-La-Reponse-Collee $q
    if ($colle) { return "J'ai retrouvé la réponse que tu as collée, mon capitaine (dossier du $(([string](Champ $colle 'date')) -replace 'T', ' à ')) ; voici qui a fait quoi (lu dans ce dossier, pas deviné) :`n" + (Detail-Qui $colle) }
    if ((Sans-Annexes $q).IndexOf('?') -ge 0 -and (Sans-Annexes $q).Length - (Sans-Annexes $q).IndexOf('?') -gt 25) { return "Je ne retrouve pas la réponse que tu as collée dans mes dossiers de demande, mon capitaine (ils gardent les dernières semaines) : je ne peux donc pas te dire qui l'a écrite, et je préfère ne pas deviner." }
    $d = Dernier-Dossier
    if (-not $d) { $d = @(Lire-Derniers-Dossiers $fichierParcours 1) | Select-Object -First 1 }
    if (-not $d) { return "Je n'ai encore traité aucune demande dans mon dossier, mon capitaine : je ne peux pas te dire qui a répondu." }
    "Voici qui a fait quoi pour ta demande d'avant, mon capitaine (lu dans mon dossier de demande, pas deviné) :`n" + (Detail-Qui $d)
}
# --- Porte d'entrée à 4 catégories (refonte, étape E, 28/11/2026) ----------------------------------------------------------
# Diagnostic du 23 au 27/11 : rien ne séparait PARLER d'AGIR. « non c'est bon j'ai pas besoin », « je te disais juste que… »
# partaient chez l'aiguilleur IA (qui voyait la demande d'avant et répondait « action »), « tu connais Heretic ? » partait en
# enquête sur le PC. Chaque phrase passe d'abord par une porte : parler (remarque, refus, stop, « non c'est bon ») -> réponse
# directe, jamais Goose ni juge ; savoir (question de connaissance) -> Internet / explication, jamais une action ; projet
# (créer un site, installer un dépôt) -> mode projet ; le reste (action courte) -> le tri habituel et ses outils.
# Le code décide d'abord ; le 4B seulement en cas de doute (Porte-Doute), avec le dernier échange sous les yeux.
$reVerbeActionPorte = $reAgirFort + '|\b(ferme[rsz]?|fai[st]|faites|[eé]cri[st]|r[eé]dige|envoie|coupe|active|d[eé]sactive|[eé]teins|allume|r[eè]gle|baisse|monte|augmente|diminue|calcule|traduis|r[eé]sume|joue|t[eé]l[eé]charge|nettoie|vide|sauvegarde|imprime|convertis|rappelle[- ]moi|v[eé]rifie|regarde|montre|affiche|liste|compte|mesure|donne|annule[rsz]?|supprime[rsz]?|enl[eè]ve[rsz]?|efface[rsz]?|retire[rsz]?|laisse tomber (ce|cette|ces|le|la|les|l.|mon|ma|mes)|oublie[rsz]? (ce|cette|ces|le|la|les|l.|mon|ma|mes)|arr[eê]te[rsz]? (ce|cette|ces|le|la|les|l.|mon|ma|mes)|d[eé]sinstalle|remets?|reviens|quitt\w*|vir(e|er|es|ez)\b|stoppe\w*|termine\w*|d[eé]connecte\w*|[eé]jecte\w*|d[eé]branche\w*|d[eé]gage\w*|d[eé]marre\w*|kill\w*|lib[eè]re\w*|renomme\w*|d[eé]place\w*|copie\w*|colle\w*|ajoute\w*|retire\w*|bloque\w*|d[eé]bloque\w*|redemarre\w*|red[eé]marre\w*|met(s|tez)?)\b'   # 09/12 (g56 « tu peux la quitter », g03 « vire-le ») : un verbe d'action absent de cette liste faisait trancher « parler » par le 4B, et il répondait « on arrête la calculatrice » sans rien faire   # 28/11 (contrôle g14) : « laisse tomber ce rappel » est une action, pas une remarque
$reParlerStop = "(?i)^\W*((non|nan|nope|bof|merci|c.est bon|[çc]a ira|pas (la peine|besoin|maintenant|pour l.instant|n[eé]cessaire)|(j.ai |j.en ai |on a )?(pas|plus) besoin( de [çc]a| de rien)?|je n.en ai (pas|plus) besoin|laisse( tomber| [çc]a)?|oublie( [çc]a)?|annule|stop|arr[eê]te( tout| [çc]a| l[àa])?|tant pis|rien|c.est pas grave|on (arr[eê]te|laisse)( [çc]a| tomber| l[àa])?|une autre fois|plus tard|finalement|en fait|ok|d.accord|mais|merci quand m[eê]me|pour l.instant)[\s,!.]*)+$"
$reParlerInfo = "(?i)^\W*(je (te |de |t.|vous )?(disais|dis|signalais|racontais) (juste|simplement|seulement)|je (te |de |t.)?(disais|signalais|racontais) que\b|je voulais (juste |simplement )?te (dire|pr[eé]venir|signaler|raconter)|c.([eé]tait|est) (juste |seulement |simplement )?(pour (info|te (le )?dire|dire|t.informer|parler)|une (remarque|info|observation))|(juste )?pour (info|ta culture|que tu saches)\b|je t.informe|je t.ai (stopp|arr[eê]t|coup|interromp)\w*\b.{0,20}\b(parce|car|vu que|puisque|comme)\b|c.est pour [çc]a que je t.ai (stopp|arr[eê]t|coup|interromp))"   # 29/11 (rejeu final, n°128) : l'explication d'un arrêt n'est pas une demande
$reParlerVie = "(?i)^\W*((bon|bon ben|bah|ok|alors)\W+)?(je (vais|pars) (manger|dormir|me coucher|me reposer|sortir|faire une pause|au travail|travailler|me doucher)|je reviens|je suis (de retour|rentr[eé]|fatigu[eé]|content|crev[eé])|j.ai (fini|termin[eé]) (ma journ[eé]e|le travail|de manger|de travailler)|bonne (nuit|soir[eé]e|journ[eé]e)|[àa] (plus|tout [àa] l.heure|demain|bient[oô]t))\b"
# petits mots d'ouverture (« ok merci, », « bon alors », « ah d'accord ») : enlevés avant les formules de la porte (28/11, essai en vrai)
$reOuverture = "(?i)^\W*((salut|coucou|bonjour|bonsoir|hello|hey|yo|ok(ay|ey)?|oki|merci( beaucoup| bien| bcp)?|bon|ben|bah|ah|oh|eh|euh|ouais|oui|yes|d.accord|dac|super|cool|parfait|top|g[eé]nial|nickel|tr[eè]s bien|alors|bref|au fait)\b[\s,!.:;-]*)+"
# « explique-moi simplement c'est quoi X », « dis-moi c'est quoi X » (28/11, essai en vrai : ratait, la formule devait ouvrir la phrase)
$reSavoir = "(?i)^\W*(est-ce que |(explique|dis|raconte)[- ]moi( (simplement|vite|rapidement|bri[eè]vement|en gros|en deux mots|un peu))?,? )?(tu connais|connais[- ]tu|tu sais (ce (que|qu.)(c.)?est|qui est)|sais[- ]tu (ce (que|qu.)(c.)?est|qui est)|c.est quoi|qu.est[- ]ce (que|qu.)(c.est|est)|qui (est|était|a (invent|cr[eé]|fond))|que (veut dire|signifie)|[çc]a veut dire quoi|explique[- ]moi (ce (que|qu.)(c.)?est|comment fonctionne|le principe)|d[eé]finition d)" +
    # 01/12/2026 (essai en vrai : « tu sais où je peux trouver un bon tuto gratuit pour apprendre la guitare ? » -> 14B, 113 s, et une
    # chaîne de piano donnée pour la guitare). Une demande de CONSEIL sur le monde extérieur (où trouver, quel site, quelle appli, que
    # me conseilles-tu) est une question de connaissance, pas une étude : les sites, applis et offres changent, la réponse vient d'Internet.
    "|^\W*(est-ce que |dis[- ]moi,? )?((tu sais|sais[- ]tu) o[uù] (je|j.|on|l.on|trouver|acheter|regarder|voir|apprendre)|o[uù] (est-ce que )?(je peux|je pourrais|on peut|peut[- ]on|puis[- ]je|trouver|acheter|regarder|apprendre)\b|(quel|quelle|quels|quelles) (est|sont) (le|la|les) meilleur|(quel|quelle|quels|quelles) (bon |bonne |bons |bonnes )?(sites?|applis?|applications?|cha[iî]nes?|livres?|m[eé]thodes?|podcasts?|marques?) (pour|me|tu|de|est|sont)\b|tu (me )?(conseilles|recommandes|sugg[eè]res)\b|(conseille|recommande)[- ]moi (un|une|des|de|quel))"
# 28/11/2026 (essai en vrai) : « c'est quoi un fichier GGUF » -> pris pour un document du PC (oOTA a lu un fichier au hasard) : « fichier »
# ou « dossier » seuls ne parlent pas du PC ; « mon fichier », « ce dossier », « mes fichiers » oui (et ton/ta/mon… restent).
# 28/11/2026 (soir) (étape 1 du plan fiabilité) : « c'est quoi un fichier volumineux dans les images ? » partait sur Internet : un dossier
# de Windows nommé (« dans les images », « sur le bureau », « dans téléchargements ») situe la question sur le PC, comme « mes ».
$reSavoirPC = "(?i)\b(ton|ta|tes|toi|mon|ma|mes|sur (le|mon|ce) (pc|ordi\w*)|(dans|sur|parmi) (les |le |la |l.)?(images|photos|documents|t[eé]l[eé]chargements?|vid[eé]os|musiques?|bureau|corbeille)\b|install[eé]e?s?|(ce|cet|cette|ces|le|les|du|des) (dossiers?|fichiers?)( \S+)? (de|du|sur|dans|que|qui|o[uù])\b|disque|wi-?fi|carte graphique|processeur|m[eé]moire vive|j.ai (mis|rang[eé]|enregistr[eé]|sauvegard[eé]|t[eé]l[eé]charg[eé]|cr[eé][eé]|re[çc]u|laiss[eé]))\b"   # 01/12 : « tu sais où j'ai mis… » cherche sur le PC
# Un constat ou une correction de fait, sans demande (« on est en 2026 le jeu est déjà sorti ») : mesure du 28/11, le juge l'avait
# refusé comme une action ratée (« l'utilisateur ne demandait rien »).
$reParlerConstat = "(?i)^\W*((mais|non|si|bah|ben|bon|enfin|euh|eh)\W+)*(on est (d[eé]j[aà] )?(en|le) \d{4}\b|nous sommes (en|le) \d{4}\b|(il|elle|ils|elles|[çc]a|le \w+|la \w+|les \w+|ce \w+|cette \w+|l.\w+)( \w+){0,2} (est|sont) (d[eé]j[aà] |bien )(sorti|sortie|sortis|sorties|l[àa]|fait|faite|install[eé]e?s?|fini|finie|arriv[eé]e?s?))"
# 01/12/2026 (soir, session IA libres) : « j'ai oublié la combinaison de mon cadenas, comment je fais pour l'ouvrir ? » -> le 8B, réponse
# creuse (« devine avec des dates importantes ») ; avant, localiser puis Goose. Un SAVOIR-FAIRE pratique hors du PC (ouvrir un cadenas,
# détacher une tache, réparer une chaîne de vélo) : les petits modèles le connaissent mal et ne savent pas qu'ils ne savent pas ; la
# méthode vient d'Internet. « mon » ne suffit pas à dire « sur le PC » ici (« mon cadenas ») : seuls les mots du PC et des appareils
# qu'oOTA pilote le disent ($reSujetPC) ; là, oOTA peut agir elle-même.
$reCommentFaire = "(?i)\bcomment (est-ce qu.)?(je (fais|peux|pourrais|dois)|on (fait|peut|doit)|faire|puis-je|peut-on|tu ferais|il faut faire)\b.{0,20}\b(pour )?(ouvrir|d[eé]verrouiller|crocheter|r[eé]parer|enlever|retirer|d[eé]tacher|nettoyer|d[eé]boucher|d[eé]monter|remonter|changer|remplacer|fixer|r[eé]cup[eé]rer|faire partir|se d[eé]barrasser|entretenir|aff[uû]ter|souder|coudre|cuire|faire cuire|conserver|planter|tailler|peindre|poncer|isoler)\b|\bcomment (on |je )?(ouvre|d[eé]bloque|r[eé]pare|enl[eè]ve|d[eé]tache|crochète|crochete)\b"
# 02/12/2026 (nuit, point ouvert du 01/12) : « comment je peux contourner un site bloqué ? » partait chez Goose (110 s, une option de
# proxy inventée) : « site » est un mot du PC, mais la demande ne dit rien à FAIRE sur le PC : elle demande une méthode qui existe
# ailleurs (DNS, VPN…). Contourner, accéder malgré un blocage : c'est un savoir, cherché sur Internet, sources citées.
$reCommentContourner = "(?i)\bcomment\b.{0,40}\b(contourn\w*|passer outre|acc[eé]der [àa] (un|une|des)\b.{0,25}\bbloqu\w*|d[eé]bloquer (un|une|des|le|la|les) (sites?|pages?|vid[eé]os?)\b)"
$reSujetPC ="(?i)\b(pc|ordi\w*|ordinateur|windows|fichiers?|dossiers?|logiciels?|programmes?|applis?|applications?|wi-?fi|bluetooth|[eé]cran|clavier|souris|imprimante|navigateur|chrome|firefox|site|internet|r[eé]seau|disque|cl[eé] usb|t[eé]l[eé]phone|portable|smartphone|android|iphone|mot de passe|compte|session|bureau|son|volume|cache|registre|pilote|driver|mise [àa] jour|oota|goose)\b"
$reProjet ="(?i)\b(cr[eé]e|fais|fabrique|d[eé]veloppe|code|programme|construis)\w*\b.{0,40}\b(site( web)?|jeu|application|appli|logiciel|programme|projet|extension|bot)\b|\binstalle\w*\b.{0,30}\b(projet|d[eé]p[oô]t)\b|github\.com/"
function Porte-Entree([string]$q) {
    $d = (Sans-Interpellation (Sans-Annexes $q)).Trim()
    if (-not $d -or $d -match '^\s*!') { return $null }
    $poli = '\?|(peux|pourrais|veux)[- ]tu|tu (peux|pourrais|veux)|s.il te pla[iî]t|\bstp\b|\bsvp\b'
    # 28/11/2026 (soir, mesure de départ) : « annule » juste après « allume le Bluetooth et monte le son » arrêtait une VIEILLE tâche
    # au lieu de défaire le réglage. Quand la dernière réponse d'oOTA est une commande directe, « annule » la défait (Commande-Inverse).
    $apresCommande = (@($historique | Select-Object -Last 1) | Where-Object { $_.role -eq 'assistant' -and $_.commande }).Count -gt 0
    if ($apresCommande -and $d -match "(?i)^\W*((non|bon|ah|oh|ok|en fait)\W+)*(annule|annules|annuler|d[eé]fais|remets?( (tout|[çc]a))?( comme avant)?)\W*$") { return $null }
    if ($d.Length -le 120 -and $d -match $reParlerStop -and $d -match "(?i)\b(non|nan|nope|pas|plus|laisse|oublie|annule|stop|arr[eê]te|tant pis|rien|ira|grave)\b") { return [pscustomobject]@{ categorie = 'parler'; sorte = 'stop'; raison = 'refus ou arrêt, rien à faire' } }
    # 28/11/2026 (essai en vrai) : « ok merci, je te disais juste que j'ai fini ma partie » est parti chez Goose (2 sessions, 116 s) :
    # les formules ci-dessous ne valaient qu'en DÉBUT de phrase, et l'utilisateur commence souvent par un petit mot (ok, merci, bon…).
    # Ces petits mots d'ouverture sont enlevés avant de chercher la formule (ils ne changent jamais ce qu'il demande).
    $d = $d -replace $reOuverture, ''
    if (-not $d) { return $null }
    if ($d -match $reParlerInfo -and $d -notmatch $poli) { return [pscustomobject]@{ categorie = 'parler'; sorte = 'info'; raison = 'il me dit quelque chose, il ne demande rien' } }
    if ($d.Length -le 80 -and $d -match $reParlerVie -and $d -notmatch $reVerbeActionPorte -and $d -notmatch '\?') { return [pscustomobject]@{ categorie = 'parler'; sorte = 'info'; raison = 'il me raconte sa journée' } }
    if ($d.Length -le 140 -and $d -match $reParlerConstat -and $d -notmatch $reVerbeActionPorte -and $d -notmatch $poli) { return [pscustomobject]@{ categorie = 'parler'; sorte = 'info'; raison = 'il me donne un fait, il ne demande rien' } }
    if ($d -match $reSavoir -and $d -notmatch $reSavoirPC) { return [pscustomobject]@{ categorie = 'savoir'; sorte = ''; raison = 'question de connaissance' } }
    if ($d -match $reCommentFaire -and $d -notmatch $reSujetPC) { return [pscustomobject]@{ categorie = 'savoir'; sorte = 'savoir-faire'; raison = 'savoir-faire pratique hors du PC' } }
    if ($d -match $reCommentContourner) { return [pscustomobject]@{ categorie = 'savoir'; sorte = 'savoir-faire'; raison = "méthode qu'on apprend (contourner un blocage), pas une action sur le PC" } }
    if ($d -match $reProjet) { return [pscustomobject]@{ categorie = 'projet'; sorte = ''; raison = 'travail long en plusieurs étapes' } }
    $null
}
# Plan fiabilité (28/11/2026, soir, rejeu des vraies demandes) : « tu l'as pas ralumé ?? » sans rien avant dans la conversation ->
# Goose avec une fiche sans rapport (tableau de bord). Une demande dont le seul objet est un pronom (le / la / l' / les), quand rien
# avant ne dit de quoi il s'agit (pas d'échange, pas de commande, pas de tâche), se clarifie d'abord : deviner, c'est agir au hasard.
$reObjetPronom = "(?i)\b(l['’]|le |la |les )\s*((as|a|avais|ai)\s+)?(pas\s+|bien\s+|d[eé]j[aà]\s+)?\w{3,}|\b\w{3,}[- ](le|la|les)\b"
function Pronom-Sans-Antecedent([string]$q) {
    if (@($historique).Count -or $script:derniereCommandeDirecte -or (Tache-Active)) { return $false }
    $d = (Sans-Interpellation (Sans-Annexes $q)).Trim()
    if ($d.Length -gt 60 -or $d -notmatch $reObjetPronom) { return $false }
    # il ne reste aucun mot qui nomme une chose (« rallume-le » oui ; « rallume le wifi », « ouvre la calculatrice » non)
    # (mots de 3 lettres compris : « monte le son », « le » article et « son » un nom, passait pour « monte-le » — vu au banc d'aiguillage)
    $reste = @([regex]::Matches((Sans-Accents $d), "[a-z]{3,}") | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^(pas|plus|encore|bien|deja|toujours|vite|maintenant|stp|svp|alors|donc|mais|aussi|merci|vraiment|fais|peux|pourrais|veux|voudrais|est-ce|estce|les|des|une|tes|mes|ses|nos|vos|toi|moi|est|ais|avais|ont|qui|que|quoi|oui|non|bon|ben|bah|hein|stp)$' })
    $verbes = '^(r?all?ume\w*|r?eteins?|eteint|r?active\w*|reactive\w*|desactive\w*|ferme\w*|ouvre\w*|relance\w*|lance\w*|remets?|coupe\w*|arrete\w*|supprime\w*|efface\w*|enleve\w*|installe\w*|desinstalle\w*|redemarre\w*|refais|recommence\w*|mets|monte\w*|baisse\w*|change\w*|verifie\w*|corrige\w*|repare\w*|fait|faite|rallume|ralume\w*|ralum\w*)$'
    @($reste | Where-Object { $_ -notmatch $verbes }).Count -eq 0
}
# Le doute : l'aiguilleur IA a dit « action » pour une phrase courte, sans verbe d'action ni question. Le 4B relit le dernier
# échange et dit seulement si l'utilisateur parle, demande un savoir, ou veut une action (diagnostic : « non c'est bon » après une
# proposition d'oOTA était classé « action » parce que l'aiguilleur ne voyait que la demande d'avant).
function Porte-Doute([string]$q) {
    $d = (Sans-Annexes $q).Trim()
    if ($d.Length -gt 100 -or $d -match '\?' -or $d -match $reVerbeActionPorte -or $d -match '^\s*!') { return $null }
    $h = @($historique | Select-Object -Last 2)
    $avant = ($h | ForEach-Object { "$(if ($_.role -eq 'user') { 'Utilisateur' } else { 'oOTA' }) : $(Couper (([string]$_.content) -replace '\s+', ' ') 220)" }) -join "`n"
    $schema = @{ type = 'object'; required = @('categorie'); properties = @{ categorie = @{ type = 'string'; enum = @('parler', 'savoir', 'action') } } }
    $sys = "$(Maintenant) Tu tries la dernière phrase de l'utilisateur. parler = il fait une remarque, refuse, dit merci, raconte quelque chose, répond « non » ou « c'est bon » : il ne demande rien à faire. savoir = il pose une question de connaissance. action = il demande clairement de faire quelque chose sur l'ordinateur. En cas de doute entre parler et action, choisis parler : agir sans demande est plus grave que demander."
    try {
        $r = Envoyer @{ model = $modeleAiguilleur; stream = $false; think = $false; format = $schema; options = @{ num_ctx = $ctxRapide; temperature = 0; num_predict = 20 }
                        messages = @(@{ role = 'system'; content = $sys }, @{ role = 'user'; content = "Échange juste avant :`n$avant`n`nDernière phrase : $d" }) } 30
        $cat = [string](($r.message.content | ConvertFrom-Json).categorie)
        if ($cat -in 'parler', 'savoir') { return [pscustomobject]@{ categorie = $cat; sorte = $(if ($cat -eq 'parler') { 'info' } else { '' }); raison = 'doute tranché par le 4B avec le dernier échange' } }
    } catch {}
    $null
}
# Le dernier échange (sa demande, la réponse d'oOTA) en vrais messages, pour un modèle qui doit garder le sujet d'une suite courte.
# Les longues réponses sont gardées en début ET en fin (le sujet est souvent en tête, la conclusion à la fin).
function Messages-Echange-Avant([int]$max = 900) {
    $h = @($historique | Select-Object -Last 2)
    if ($h.Count -lt 2 -or $h[0].role -ne 'user' -or $h[1].role -ne 'assistant') { $h = @($historique | Select-Object -Last 1) }
    foreach ($m in $h) {
        $t = ([string]$m.content -replace '\x1b\[[0-9;]*m', '' -replace '[ \t]+', ' ').Trim()
        if ($t.Length -gt $max) { $t = $t.Substring(0, [int]($max * 0.6)) + ' […] ' + $t.Substring($t.Length - [int]($max * 0.3)) }
        if ($t) { @{ role = $(if ($m.role -eq 'user') { 'user' } else { 'assistant' }); content = $t } }
    }
}
# Parler : réponse directe, sans outil, sans Goose, sans juge. Un refus ou un stop arrête aussi la tâche en cours.
function Repondre-Parler([string]$q, $porte) {
    if ($script:parcours) { $script:parcours.categorie = 'parler' }
    if ($porte.sorte -eq 'stop') {
        $rep = if (Tache-Active) { $obj = [string]$script:tache.objectif; $script:tache.fini = $true; "D'accord, mon capitaine, j'arrête là pour « $(Couper $obj 80) ». Dis « continue » si tu veux que je reprenne." } else { "D'accord, mon capitaine, je laisse ça de côté : rien n'a été lancé." }
        Repondre-Sans-Agir $q $rep "Tu me dis non ou stop : je ne lance rien" 'parler'
        return
    }
    # 29/11/2026 (mesure finale) : « on est en 2026 le jeu est déjà sorti » -> « le jeu de la fin des temps… » : l'échange d'avant était
    # collé dans la consigne, coupé à 220 caractères et étiqueté « Lui / Toi » ; le 4B ne le reliait pas à la phrase. Il le reçoit
    # maintenant comme une vraie conversation (ses messages, puis la phrase), et la consigne dit pourquoi le sujet compte.
    $msgsAvant = @(Messages-Echange-Avant)
    $sys = "$(Maintenant) Tu es oOTA, l'assistante de l'utilisateur. Là, il ne te demande rien : il te raconte quelque chose ou te donne une information. Réponds en une ou deux phrases courtes et naturelles, en le tutoyant. Ne propose aucune action, ne prétends rien avoir fait, n'invente rien." +
           $(if ($msgsAvant.Count) { " Sa phrase réagit à l'échange juste avant (au-dessus) : parle du même sujet, avec les mêmes noms, parce que c'est de ça qu'il parle. Pas : « Le jeu de la fin des temps est un classique. » Mais : « Ah oui, tu as raison, il est donc déjà sorti : merci de me corriger. »" } else { '' })
    $rep = ''
    # la décision est notée AVANT l'appel au 4B : sinon la ligne « qui a fait quoi » donnait cette réponse au code (session du 28/11)
    Etape-Parcours 'decision' @{ demande_comprise = $q; force = 'porte'; outil = ''; fiche = ''; type = 'parler'; sujet = '' }
    if (-not $Test) { try { $rep = [string](Repondre (@(@{ role = 'system'; content = $sys }) + $msgsAvant + @(@{ role = 'user'; content = (Sans-Annexes $q) })) -Modele $modeleRapide -NumPredict 120 -Silencieux) } catch {} }
    $rep = ($rep -replace '\s*\[AGIR\]\s*', ' ').Trim()
    # 28/11 (session en vrai) : « d'accord, je vais annuler ce rappel » sans rien lancer : une réponse « parler » ne promet ni n'annonce
    # jamais une action (rien ne tourne derrière). Si le 4B le fait quand même, oOTA dit seulement qu'elle a bien noté.
    if ($rep -match $rePromesseVide -or $rep -match $reAffirmeAction -or $rep -match "(?i)\bje (vais|m.en vais) (l.|le |la |les )?(annuler|supprimer|enlever|faire|lancer|ouvrir|fermer|installer)") { $rep = "C'est noté, mon capitaine." }
    if (-not $rep) { $rep = "C'est noté, mon capitaine." }
    Repondre-Sans-Agir $q $rep "Tu me parles, tu ne me demandes rien : je réponds sans rien lancer" 'parler' -SansDecision
}
