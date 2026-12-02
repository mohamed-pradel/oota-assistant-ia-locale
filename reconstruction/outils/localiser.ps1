# localiser.ps1 : LE seul outil d'oOTA pour savoir OÙ est quelque chose (dossier, fichier, programme, page de Paramètres, site web).
#
# Pourquoi (13/11/2026, demande de l'utilisateur) : depuis le début du projet, oOTA disait « je n'arrive pas à aller là-bas »,
# demandait le chemin, et Claude lui donnait juste le lien. La fois suivante, elle ne savait toujours pas. Causes :
#   1. aucune mémoire des lieux : un chemin donné ou trouvé était oublié (conversation effacée au bout de 24 h) ;
#   2. la recherche ne regardait qu'une carte figée (programmes) ou des Get-ChildItem au hasard, avec le mot mal écrit ;
#   3. rien ne la faisait chercher sur Internet quand la chose est en ligne.
# Ce script cherche PARTOUT, dans l'ordre, et RETIENT ce qu'il trouve dans le carnet des lieux (connaissances\lieux.json) :
#   1. carnet des lieux (ce qu'oOTA a déjà trouvé ou ce qu'on lui a donné une fois)  2. index de recherche Windows (fichiers, rapide)
#   3. parcours des disques (dossiers, même hors index)  4. carte du PC (programmes, Paramètres)  5. Internet (sites, liens)
# Tolère les fautes : accents, majuscules, lettres doublées (« programation » = « programmation »), début de mot.
#
# Usage :
#   localiser.ps1 -Quoi "mes jeux du serpent"            -> les meilleurs endroits, le meilleur en premier (et retenu)
#   localiser.ps1 -Quoi "site de la caf" -Web             -> force aussi la recherche Internet
#   localiser.ps1 -Retenir -Chemin "C:\<ancien-PC>" -Nom "ancien PC de <utilisateur>"   -> ajoute au carnet
#   localiser.ps1 -Apprendre "texte avec C:\chemins et https://liens"          -> retient tous les chemins / liens qui existent
#   localiser.ps1 -Liste                                  -> affiche le carnet
param([string]$Quoi, [switch]$Web, [switch]$Retenir, [string]$Chemin, [string]$Nom, [string]$Apprendre, [switch]$Liste,
      [int]$Max = 8, [switch]$SansRetenir, [switch]$Indexer, [switch]$Ouvrir, [string]$Action = 'trouver', [switch]$Rapide)
if ($Action -eq 'ouvrir') { $Ouvrir = $true }

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$projet = Split-Path $PSScriptRoot
$fichierCarnet = if ($env:OOTA_CARNET) { $env:OOTA_CARNET } else { Join-Path $projet 'connaissances\lieux.json' }
$rech = "$env:USERPROFILE\.agents\skills\recherche-web\recherche.ps1"
$fichierIndex = if ($env:OOTA_INDEX_DISQUE) { $env:OOTA_INDEX_DISQUE } else { Join-Path $projet 'connaissances\index_disque.txt' }   # (variable : pour les tests)

# Index de TOUS les chemins des disques (sauf Windows, AppData, caches) : « dir /s /b » natif, ~45 s pour ~400 000 chemins
function Construire-Index {
    $exclu = '^(Windows|ProgramData|\$.*|System Volume Information|Recovery|Boot|Documents and Settings|PerfLogs|Temp|OneDriveTemp|system\.sav|SWSetup|Config\.Msi)$'
    $bruit = '(?i)\\(AppData|node_modules|\.git|__pycache__|site-packages|\.ollama|\.cache|\.nuget|\.gradle|WinSxS|\$Recycle\.Bin|Media Cache Files)(\\|$)'
    $tmp = "$fichierIndex.tmp"
    $w = New-Object IO.StreamWriter($tmp, $false, (New-Object Text.UTF8Encoding $false))
    try {
        foreach ($disque in @(Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null })) {
            foreach ($r in @(Get-ChildItem $disque.Root -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch $exclu })) {
                $w.WriteLine($r.FullName)
                foreach ($ligne in @(cmd /c "chcp 65001>nul & dir `"$($r.FullName)`" /s /b 2>nul")) { if ($ligne -and $ligne -notmatch $bruit) { $w.WriteLine($ligne) } }
            }
        }
    } finally { $w.Close() }
    Move-Item -LiteralPath $tmp -Destination $fichierIndex -Force
}
if ($Indexer) {
    $c = [Diagnostics.Stopwatch]::StartNew(); Construire-Index
    Write-Output "Index du disque refait : $(@([IO.File]::ReadLines($fichierIndex)).Count) chemins en $([int]$c.Elapsed.TotalSeconds) s ($fichierIndex)"
    exit 0
}

# ---------- texte ----------
function Simple([string]$t) {
    $t = [regex]::Replace("$t", '[\uD800-\uDFFF]', '')
    try { $n = $t.Normalize([Text.NormalizationForm]::FormD) } catch { return $t.ToLower() }
    (-join ($n.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })).ToLower()
}
# forme tolérante aux fautes : sans accents, sans lettres doublées, sans s/x final
function Ecrase([string]$t) { ((Simple $t) -replace '(\p{L})\1+', '$1') -replace '(?<=\p{L}{3})[sx]$', '' }
$vides = '^(ou|est|sont|se|trouve|trouver|trouves|retrouve|retrouver|cherche|chercher|va|vas|aller|alle|allez|dans|sur|les|des|une|un|le|la|de|du|mes|mon|ma|moi|pour|avec|quel|quels|quelle|quelles|ce|cet|cette|ces|que|qui|j|ai|je|tu|il|elle|peux|peut|stp|svp|et|en|a|au|aux|me|m|l|d|c|y|n|s|t|qu|ne|pas|plus|son|sa|ses|ton|ta|tes|nos|vos|leur|dossier|dossiers|fichier|fichiers|repertoire|chemin|lien|liens|adresse|endroit|emplacement|ouvre|ouvrir|lance|montre|affiche|donne|dis|voir|regarde|arrive|arriver|acceder|acces|faire|fait|svp|merci|bien|tout|toute|tous|vers|chez|par|ici|la-bas|labas|bas|celui|celle|appele|appelle|nomme|sappelle|capitaine|site|page|web|internet|url|officiel|ligne)$'
function Mots([string]$t) {
    @((Simple $t) -split "[^a-z0-9+#]+" | Where-Object { $_ -and $_.Length -ge 2 -and $_ -notmatch $vides } | ForEach-Object { Ecrase $_ } | Select-Object -Unique)
}
# un mot cherché est-il dans ce texte ? (début de mot, forme tolérante ; « programation » trouve « programmation »)
function Contient([string]$texteEcrase, [string]$mot) {
    if ($texteEcrase -match ('(^|[^a-z0-9])' + [regex]::Escape($mot))) { return $true }
    if ($mot.Length -ge 6) { return ($texteEcrase -match ('(^|[^a-z0-9])' + [regex]::Escape($mot.Substring(0, $mot.Length - 2)))) }
    return $false
}
# 28/11/2026 (contrôle de généralisation g19) : « mon vieux pc » ne trouvait pas D:\<ancien-PC> (connu comme « ancien PC ») : un mot ne
# rejoignait jamais son équivalent. Mots équivalents (formes « écrasées ») : l'un vaut l'autre, dans le nom comme dans les dossiers au-dessus.
$equivalents = @(@('ancien', 'vieu', 'old'), @('telechargement', 'download'), @('image', 'photo', 'picture'), @('bureau', 'desktop'), @('musique', 'music'), @('document', 'doc'), @('video', 'film'))
function Variantes([string]$m) { $g = @($equivalents | Where-Object { $_ -contains $m } | Select-Object -First 1); if ($g.Count) { @($g[0]) } else { @($m) } }
function Note([string]$nom, [string]$parents, $mots) {
    if (-not $mots.Count) { return 0 }
    $n = Ecrase $nom; $p = Ecrase $parents; $s = 0; $dansNom = 0; $lettresNom = 0
    # 02/12/2026 (nuit) : « Factures Plombier 2019 » -> une sauvegarde de jeu « jabal-201912315716 » en tête : seul « 2019 » collait, au
    # milieu d'un nombre plus long. Un nombre compte seulement entier, et il ne suffit pas seul quand la demande a aussi des mots.
    $estNombre = { param($w) $w -match '^\d+$' }
    $contientM = { param($t, $w) if (& $estNombre $w) { $t -match "(?<!\d)$w(?!\d)" } else { Contient $t $w } }
    foreach ($m in $mots) { $vs = @(Variantes $m); if (@($vs | Where-Object { & $contientM $n $_ }).Count) { $s += 2; $dansNom++; if (-not (& $estNombre $m)) { $lettresNom++ } } elseif (@($vs | Where-Object { & $contientM $p $_ }).Count) { $s += 0.7 } }
    if (-not $dansNom) { return 0 }                                   # au moins un mot dans le NOM lui-même
    if (-not $lettresNom -and @($mots | Where-Object { -not (& $estNombre $_) }).Count) { return 0 }
    $couverture = $s / (2 * $mots.Count)
    return [math]::Round(10 * $couverture, 2)
}

# ---------- carnet des lieux ----------
function Lire-Carnet {
    if (-not (Test-Path -LiteralPath $fichierCarnet)) { return @() }
    try { @(([IO.File]::ReadAllText($fichierCarnet, [Text.Encoding]::UTF8) | ConvertFrom-Json).lieux) } catch { @() }
}
function Ecrire-Carnet($lieux) {
    $o = [ordered]@{ _aide = "Carnet des lieux d'oOTA : tout endroit trouvé une fois (ou donné par l'utilisateur / Claude) est retenu ici pour toujours. Écrit par outils\localiser.ps1 ; ne pas éditer à la main sauf pour corriger."; lieux = @($lieux) }
    $dir = Split-Path $fichierCarnet; if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($fichierCarnet, ($o | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $true))
}
function Type-De([string]$c) {
    if ($c -match '^(?i)https?://') { return 'site' }
    if (Test-Path -LiteralPath $c -PathType Container) { return 'dossier' }
    if (Test-Path -LiteralPath $c -PathType Leaf) { return 'fichier' }
    return 'inconnu'
}
# 13/11/2026 : « aide-moi à relancer le jeu du serpent » -> le carnet a ouvert le jeu que l'utilisateur a fait lui-même (son ancien PC), pas celui
# d'oOTA : il retenait « jeu, serpent » sans savoir À QUI était la chose. Chaque lieu a maintenant un propriétaire
# (« utilisateur » ou « oota »), deviné dans la phrase où il a été donné, et la recherche en tient compte.
$reAMoiFort = "(?i)\bj.ai (moi[- ]m[eê]me )?(fait|cr[eé]|cod|programm|[eé]crit|d[eé]velopp|dessin)\w*|moi[- ]m[eê]me|mes (propres|anciens|vieux)\b|\bmon (propre|ancien|vieux)\b"
$reAOota    = "(?i)\btu (l.|les )?(as|a) (fait|cr[eé]|cod|programm|[eé]crit|d[eé]velopp)\w*|t.as (fait|cr[eé])\w*|\b(d.|de )?o+ta\b|fait par toi|\b(ton|ta|tes)\b"
$reAMoi     = "(?i)\b(mon|ma|mes)\b"
function Proprietaire-Texte([string]$t) {
    if ($t -match $reAMoiFort) { return 'utilisateur' }
    if ($t -match $reAOota) { return 'oota' }
    if ($t -match $reAMoi) { return 'utilisateur' }
    return ''
}
# propriétaire d'un chemin : le sien, sinon celui du dossier du carnet qui le contient ; les pages d'oOTA du Bureau sont à oOTA
function Proprietaire-De([string]$chemin, $carnet) {
    $l = $carnet | Where-Object { $_.chemin -eq $chemin -and $_.proprietaire } | Select-Object -First 1
    if ($l) { return [string]$l.proprietaire }
    $parent = $carnet | Where-Object { $_.proprietaire -and $_.type -eq 'dossier' -and $chemin -like "$($_.chemin)\*" } | Sort-Object { $_.chemin.Length } -Descending | Select-Object -First 1
    if ($parent) { return [string]$parent.proprietaire }
    if ((Split-Path $chemin -Leaf) -match '(?i)^oota_|\(o+ta\)') { return 'oota' }
    return ''
}
function Ajouter-Lieu([string]$chemin, [string]$nom, [string]$source, [string[]]$motsEnPlus = @(), [string]$proprietaire = '') {
    $chemin = $chemin.Trim().TrimEnd('\')
    if ($chemin -match '^[a-zA-Z]:$') { $chemin += '\' }
    # 21/11/2026 : un fichier d'essai du dossier temporaire avait été retenu « pour toujours » ; ce qui est DANS %TEMP% disparaît au
    # prochain nettoyage : on ne le retient pas (le dossier temporaire lui-même, oui)
    if ($env:TEMP -and $chemin.StartsWith($env:TEMP.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { return $null }
    # 22/11/2026 : une recherche ratée a retenu « C:\Users\<utilisateur> » avec les mots « ancien, pc… » : ensuite, « mon ancien pc » menait au
    # dossier utilisateur. Un lieu trop général (racine d'un disque, dossier de l'utilisateur, C:\Users) ne s'apprend pas tout seul.
    if ($source -notlike 'donné*' -and ($chemin -match '^[A-Za-z]:\\?$' -or $chemin -ieq $env:USERPROFILE.TrimEnd('\') -or $chemin -ieq (Split-Path $env:USERPROFILE))) { return $null }
    $type = Type-De $chemin
    if ($type -eq 'inconnu') { return $null }
    if (-not $nom) { $nom = if ($type -eq 'site') { ([uri]$chemin).Host } else { Split-Path $chemin -Leaf } }
    $lieux = [Collections.ArrayList]@(Lire-Carnet)
    $mots = @(@(Mots $nom) + @($motsEnPlus | ForEach-Object { Ecrase $_ }) | Where-Object { $_ } | Select-Object -Unique)
    $deja = $lieux | Where-Object { $_.chemin -eq $chemin } | Select-Object -First 1
    $auj = Get-Date -Format 'yyyy-MM-dd'
    if ($deja) {
        $deja.vu = $auj
        $deja.mots = @(@($deja.mots) + $mots | Select-Object -Unique)
        if ($nom -and $deja.nom -notlike "*$nom*" -and ($deja.nom.Length + $nom.Length) -lt 160) { $deja.nom = "$($deja.nom) / $nom" }
        if ($proprietaire) { $deja | Add-Member -NotePropertyName proprietaire -NotePropertyValue $proprietaire -Force }
    } else {
        [void]$lieux.Add([pscustomobject][ordered]@{ nom = $nom; chemin = $chemin; type = $type; mots = $mots; source = $source; ajoute = $auj; vu = $auj; proprietaire = $proprietaire })
    }
    Ecrire-Carnet $lieux
    return $chemin
}
# mots utiles autour d'un chemin dans une phrase (« mes deux jeux du serpent dans C:\<ancien-PC> » -> jeux, serpent)
function Contexte([string]$texte, [int]$debut, [int]$long) {
    $avant = $texte.Substring([math]::Max(0, $debut - 60), [math]::Min(60, $debut))
    $apres = $texte.Substring([math]::Min($texte.Length, $debut + $long))
    if ($apres.Length -gt 40) { $apres = $apres.Substring(0, 40) }
    @(Mots "$avant $apres" | Where-Object { $_.Length -ge 4 } | Select-Object -First 6)
}
# la phrase autour d'un chemin (pour savoir à qui il est) : « …des jeux que j'ai faits moi-même » juste après le chemin
function Autour([string]$texte, [int]$debut, [int]$long) {
    $a = $texte.Substring([math]::Max(0, $debut - 60), [math]::Min(60, $debut))
    $b = $texte.Substring([math]::Min($texte.Length, $debut + $long)); if ($b.Length -gt 90) { $b = $b.Substring(0, 90) }
    "$a $b"
}

if ($Liste) {
    $l = @(Lire-Carnet)
    if (-not $l.Count) { Write-Output "Carnet des lieux vide ($fichierCarnet)."; exit 0 }
    Write-Output "CARNET DES LIEUX d'oOTA ($($l.Count) lieux) :"
    $l | ForEach-Object { $p = Proprietaire-De $_.chemin $l; Write-Output ("- [{0}] {1} : {2}{3}" -f $_.type, $_.nom, $_.chemin, $(if ($p -eq 'utilisateur') { "  (à l'utilisateur)" } elseif ($p -eq 'oota') { '  (fait par oOTA)' })) }
    exit 0
}
if ($Retenir) {
    if (-not $Chemin) { Write-Output "ÉCHEC : -Retenir demande -Chemin."; exit 1 }
    $r = Ajouter-Lieu $Chemin $Nom 'donné par l''utilisateur'
    if ($r) { Write-Output "RETENU dans le carnet : $Nom -> $r" ; exit 0 } else { Write-Output "ÉCHEC : « $Chemin » n'existe pas (ni dossier, ni fichier, ni lien http)."; exit 1 }
}
if ($Apprendre) {
    $appris = @()
    foreach ($m in [regex]::Matches($Apprendre, '(?i)\bhttps?://[^\s"<>«»)\]]+')) {
        $u = $m.Value.TrimEnd('.', ',', ';', ':')
        $r = Ajouter-Lieu $u '' 'donné dans la conversation' (Contexte $Apprendre $m.Index $m.Length) (Proprietaire-Texte (Autour $Apprendre $m.Index $m.Length)); if ($r) { $appris += $r }
    }
    foreach ($m in [regex]::Matches($Apprendre, '(?i)\b[a-z]:\\[^"«»<>|?*\r\n]*')) {
        $c = $m.Value.TrimEnd(' ', '.', ',', ';', ':', ')')
        # un chemin peut contenir des espaces : on raccourcit mot par mot jusqu'à un chemin qui existe
        while ($c -and -not (Test-Path -LiteralPath $c)) { $i = $c.LastIndexOfAny(' ,;'.ToCharArray()); if ($i -lt 3) { $c = $null; break }; $c = $c.Substring(0, $i).TrimEnd(' ', '.', ',', ';', ':') }
        if ($c -and $c.Length -gt 3) { $r = Ajouter-Lieu $c '' 'donné dans la conversation' (Contexte $Apprendre $m.Index $c.Length) (Proprietaire-Texte (Autour $Apprendre $m.Index $c.Length)); if ($r) { $appris += $r } }   # longueur du chemin RACCOURCI : la suite de la phrase dit à qui il est
    }
    if ($appris.Count) { Write-Output ("RETENU dans le carnet : " + (($appris | Select-Object -Unique) -join ' | ')) }
    exit 0
}

# ---------- recherche ----------
if (-not $Quoi) { Write-Output "Usage : localiser.ps1 -Quoi `"ce que tu cherches`""; exit 1 }
$mots = @(Mots $Quoi); $motsDemandes = $mots   # (-Rapide vide $mots plus bas ; le désapprentissage garde les mots demandés)
# 28/11/2026 (soir) (plan fiabilité, étape 1, point 2) : « dossier essai-oota sur mon bureau » -> mots « esai, ota, bureau » -> le jeu du
# serpent. Les mots « écrasés » (sans lettres doublées) servaient aussi à INTERROGER les index : « esai » ne se trouve dans aucun
# vrai nom (« essai »). Les mots tels qu'écrits servent maintenant aux recherches, et un nom écrit avec des tirets compte en entier.
$motsBruts = @((Simple $Quoi) -split "[^a-z0-9+#]+" | Where-Object { $_ -and $_.Length -ge 2 -and $_ -notmatch $vides } | Select-Object -Unique)
$nomsEntiers = @([regex]::Matches((Simple $Quoi), '[a-z0-9]+(?:[-_.][a-z0-9]+)+') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^\d+([.,]\d+)*$' })
$veutWeb = $Web -or ((Simple $Quoi) -match '\b(site|lien|url|internet|en ligne|web|page web|adresse web|telecharger|telechargement de)\b')
$veutDossier = (Simple $Quoi) -match '\bdossier|repertoire|projet'
$veutFichier = (Simple $Quoi) -match '\bfichier|\.\w{2,4}\b|document|photo|image|video|musique|pdf'
if (-not $mots.Count -and -not $veutWeb) { Write-Output "Rien à chercher dans « $Quoi » : donne au moins un nom (ex. « serpent », « factures »)."; exit 1 }
$resultats = New-Object System.Collections.ArrayList
function Ajouter-Resultat([string]$chemin, [string]$type, [double]$note, [string]$source) {
    if (-not $chemin -or $note -le 0) { return }
    # dossiers techniques cachés (.claude, .agents, .vscode…) et copies de sauvegarde : rarement ce que l'utilisateur cherche
    if ($chemin -match '\\\.[^\\]+(\\|$)' -and $Quoi -notmatch '\.\w') { $note -= 1.5 }
    if ($chemin -match '(?i)\\(sauvegardes?|backups?|reconstruction|\.bak)(\\|$)' -and $Quoi -notmatch '(?i)sauvegard|backup|reconstruction') { $note -= 1 }
    # 28/11/2026 : un dossier ou fichier qui s'appelle EXACTEMENT comme un mot demandé (« heretic ») passe devant ceux qui le contiennent seulement
    # (un seul mot demandé : avec « projet oOTA », le raccourci « oOTA.lnk » ne couvre qu'un mot sur deux)
    # (seulement un DOSSIER : « oOTA.lnk » pour « dossier d'oOTA », des « photo.gif » pour « mes photos » prenaient la place du vrai lieu)
    if ($type -eq 'dossier' -and $mots.Count -eq 1 -and $mots[0] -eq (Ecrase ([IO.Path]::GetFileNameWithoutExtension((Split-Path $chemin -Leaf))))) { $note += 2 }
    # un nom écrit en entier avec ses tirets (« essai-oota ») désigne CE dossier ou fichier, quel que soit le nombre de mots autour
    if ($type -ne 'site' -and $nomsEntiers.Count -and (Simple (Split-Path $chemin -Leaf)) -in @($nomsEntiers | ForEach-Object { $_; "$_.lnk" })) { $note += 3 }
    $ex =$resultats | Where-Object { $_.chemin -eq $chemin } | Select-Object -First 1
    if ($ex) { if ($note -gt $ex.note) { $ex.note = $note; $ex.source = $source }; return }
    [void]$resultats.Add([pscustomobject]@{ chemin = $chemin; type = $type; note = $note; source = $source })
}
$cherche = @()

# 1. carnet des lieux
# 20/11/2026 : sur un PC neuf (installation depuis GitHub, carnet vide), « projet oOTA » menait à un dossier de Claude : oOTA ne
# connaissait son propre dossier que si le carnet l'avait retenu. Ses lieux à elle sont maintenant toujours connus, où qu'elle soit installée.
# 22/11/2026 : Téléchargements, <ancien-PC> et des dossiers du Bureau sont passés de C: à D: ; le carnet gardait les anciens chemins et les
# ignorait (« déplacé ou supprimé »), donc oOTA ne retrouvait plus des lieux qu'elle connaissait. Un lieu disparu est maintenant cherché
# au même chemin sur les autres disques (et Téléchargements à son emplacement Windows), puis le carnet est corrigé tout seul.
$dlWin = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
if (-not $dlWin -or -not (Test-Path -LiteralPath $dlWin)) { $dlWin = Join-Path $env:USERPROFILE 'Downloads' }
function Retrouver-Deplace([string]$c) {
    $cands = @()
    $dlAncien = Join-Path $env:USERPROFILE 'Downloads'
    if ($c.StartsWith($dlAncien, [StringComparison]::OrdinalIgnoreCase) -and $dlWin -ne $dlAncien) { $cands += $dlWin + $c.Substring($dlAncien.Length) }
    if ($c -match '^[A-Za-z]:\\(.+)$') { $reste = $Matches[1]; foreach ($d in @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Free -ne $null })) { $cands += (Join-Path $d.Root $reste) } }
    foreach ($x in $cands) { if ($x -and $x -ne $c -and (Test-Path -LiteralPath $x)) { return $x } }
    return $null
}
$lieuxPropres = @(
    [pscustomobject]@{ nom = "Téléchargements (dossier des téléchargements)"; chemin = $dlWin; type = 'dossier'; mots = @(Mots 'telechargements downloads'); proprietaire = 'utilisateur'; propre = $true },
    [pscustomobject]@{ nom = "oOTA / projet oOTA / dossier d'oOTA / Assistant oOTA"; chemin = $projet; type = 'dossier'; mots = @(Mots 'oota projet assistant dossier'); proprietaire = 'oota'; propre = $true },
    [pscustomobject]@{ nom = "fiches d'oOTA (skills, procédures)"; chemin = (Join-Path $env:USERPROFILE '.agents\skills'); type = 'dossier'; mots = @(Mots 'fiches skills procedures oota'); proprietaire = 'oota'; propre = $true }
)
$carnetLu = @(Lire-Carnet); $cherche += "carnet des lieux ($($carnetLu.Count))"
$repares = 0
foreach ($l in $carnetLu) {
    # le dossier Téléchargements lui-même a changé d'emplacement dans Windows : le carnet suit (l'ancien peut encore exister)
    if ($l.chemin -and $l.chemin.TrimEnd('\') -eq (Join-Path $env:USERPROFILE 'Downloads') -and $dlWin -ne (Join-Path $env:USERPROFILE 'Downloads')) { Write-Output "(Téléchargements a changé de place, carnet corrigé : $($l.chemin) -> $dlWin)"; $l.chemin = $dlWin; $repares++; continue }
    if ($l.type -ne 'site' -and $l.chemin -and -not (Test-Path -LiteralPath $l.chemin)) {
        $neuf = Retrouver-Deplace $l.chemin
        if ($neuf) { Write-Output "(lieu déplacé, carnet corrigé : $($l.chemin) -> $neuf)"; $l.chemin = $neuf; $repares++ }
    }
}
if ($repares -and -not $env:OOTA_CARNET_LECTURE_SEULE) { try { Ecrire-Carnet $carnetLu } catch {} }
$carnet = @($carnetLu) + @($lieuxPropres | Where-Object { $c = $_.chemin; -not ($carnetLu | Where-Object { $_.chemin -eq $c }) })
foreach ($l in $carnet) {
    # 28/11/2026 (refonte, étape H) : « dossier heretic » -> « Assistant oOTA », parce que « heretic » avait été APPRIS par ce lieu après
    # une recherche, et qu'un mot appris valait autant que le vrai nom : le dossier qui s'appelle « heretic » arrivait derrière.
    # Les mots appris comptent maintenant moins (x 0,8) que le nom et le nom du dossier ou fichier lui-même.
    $nNom = Note "$($l.nom) $(Split-Path ([string]$l.chemin) -Leaf)" '' $mots
    $nTout = Note "$($l.nom) $(@($l.mots) -join ' ') $(Split-Path ([string]$l.chemin) -Leaf)" '' $mots
    $n = if ($nTout -gt $nNom) { [math]::Round($nNom + 0.8 * ($nTout - $nNom), 2) } else { $nNom }
    # ses propres lieux (son dossier, ses fiches dans .agents) sont sûrs : la pénalité des dossiers cachés ne les concerne pas
    if ($n -gt 0 -and ($l.propre -or @($lieuxPropres | Where-Object { $_.chemin -eq $l.chemin }).Count)) { $n += 1.5 }
    if ($n -le 0) { continue }
    if ($l.type -ne 'site' -and -not (Test-Path -LiteralPath $l.chemin)) { continue }   # supprimé (et pas retrouvé ailleurs) : ignoré
    Ajouter-Resultat $l.chemin $l.type ($n + 1.5) 'carnet'                            # déjà trouvé une fois = bonus
    # 22/11/2026 (test en vrai) : « le dossier <utilisateur> » -> D:\<ancien-PC>\programation (« programmation de <utilisateur> » dans le carnet), pas
    # D:\<ancien-PC>. Un dossier au-dessus dont le NOM est exactement un mot demandé passe devant.
    if ($l.type -ne 'site' -and $mots.Count) {
        $anc = Split-Path ([string]$l.chemin)
        while ($anc -and $anc.Length -gt 3) {
            $na = Note (Split-Path $anc -Leaf) '' $mots   # le nom du dossier au-dessus couvre-t-il TOUS les mots demandés ?
            if ($mots -contains (Ecrase (Split-Path $anc -Leaf)) -and $na -ge $n) { Ajouter-Resultat $anc 'dossier' ($na + 2) 'carnet' }
            $anc = Split-Path $anc
        }
    }
}
# 22/11/2026 : « ya quoi dans mon ancien pc » : mesurer-fichiers demandait le lieu et attendait ~70 s (index du disque, carte du PC),
# alors que le carnet le connaissait (tous les mots trouvés). -Rapide (appel par un autre outil) : un lieu sûr du carnet suffit.
$carnetSur = $Rapide -and @($resultats | Where-Object { $_.source -eq 'carnet' -and $_.note -ge 11.5 }).Count
if ($carnetSur) { $cherche += '(lieu sûr dans le carnet : recherche arrêtée là)'; $mots = @() }

# 1 bis. 28/11/2026 (soir) : ce qui est DIRECTEMENT dans les dossiers courants (Bureau, Documents, Téléchargements, Images, Vidéos, Musique),
# lu sur le disque (< 1 s) : un dossier créé il y a une minute n'est encore ni dans l'index de Windows ni dans l'index du disque (refait
# une fois par jour). (OOTA_LIEUX_PROCHES : autres dossiers, séparés par « ; », pour les tests)
if ($mots.Count) {
    $proches = if ($env:OOTA_LIEUX_PROCHES) { @($env:OOTA_LIEUX_PROCHES -split ';' | Where-Object { $_ }) } else {
        @('Desktop', 'MyDocuments', 'MyPictures', 'MyVideos', 'MyMusic' | ForEach-Object { [Environment]::GetFolderPath($_) }) + @($dlWin) }
    $vus = 0
    foreach ($d in @($proches | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)) {
        foreach ($e in @(Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue | Select-Object -First 500)) {
            $vus++
            $n = Note $e.Name $d $mots
            if ($n -le 0) { continue }
            $t = if ($e.PSIsContainer) { 'dossier' } else { 'fichier' }
            if ($veutDossier -and $t -eq 'dossier') { $n += 1 } ; if ($veutFichier -and $t -eq 'fichier') { $n += 0.5 }
            Ajouter-Resultat $e.FullName $t $n 'dossiers courants'
        }
    }
    $cherche += "dossiers courants ($vus éléments)"
}

# 2. index de recherche Windows (fichiers et dossiers indexés : Bureau, Documents, Téléchargements… ; < 1 s)
if ($mots.Count) {
    try {
        $cx = New-Object -ComObject ADODB.Connection
        $cx.Open("Provider=Search.CollatorDSO;Extended Properties='Application=Windows';")
        $conds = @(@($mots) + @($motsBruts) | Where-Object { $_.Length -ge 3 } | ForEach-Object { $p = if ($_.Length -ge 6) { $_.Substring(0, $_.Length - 2) } else { $_ }; "System.ItemName LIKE '%$($p -replace "[^a-z0-9]", '')%'" } | Select-Object -Unique)
        if ($conds.Count) {
            $rs = $cx.Execute("SELECT TOP 300 System.ItemUrl FROM SYSTEMINDEX WHERE (" + ($conds -join ' OR ') + ") AND System.ItemUrl LIKE 'file:%'")
            $k = 0
            while (-not $rs.EOF) {
                $u = [string]$rs.Fields.Item(0).Value; $rs.MoveNext(); $k++
                $p = ($u -replace '^file:', '') -replace '/', '\'
                if ($p -match '(?i)\\AppData\\|\\node_modules\\|\\\.git\\|\$Recycle') { continue }
                $n = Note (Split-Path $p -Leaf) (Split-Path $p) $mots
                $t = if (Test-Path -LiteralPath $p -PathType Container) { 'dossier' } else { 'fichier' }
                if ($veutDossier -and $t -eq 'dossier') { $n += 1 } ; if ($veutFichier -and $t -eq 'fichier') { $n += 0.5 }
                Ajouter-Resultat $p $t $n 'index Windows'
            }
            $cherche += "index Windows ($k éléments)"
        }
        $cx.Close()
    } catch { $cherche += "index Windows (indisponible)" }
}

# 3. index des chemins du disque (connaissances\index_disque.txt : TOUS les dossiers et fichiers hors Windows / AppData, ~45 s
#    à construire, refait en arrière-plan s'il a plus d'un jour). Couvre ce que l'index Windows ne voit pas (C:\<ancien-PC>, C:\Game…).
if ($mots.Count) {
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    if (-not (Test-Path -LiteralPath $fichierIndex)) {
        Write-Output "(première fois : je construis l'index du disque, ~1 min…)"
        Construire-Index
    } elseif (((Get-Date) - (Get-Item -LiteralPath $fichierIndex).LastWriteTime).TotalHours -gt 24) {
        try { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Indexer' } catch {}
    }
    # tri rapide : la ligne doit contenir le début (3 lettres, accents tolérés) d'un des mots, puis la note complète sur les meilleures
    $accents = @{ a = '[aàâä]'; e = '[eéèêë]'; i = '[iîï]'; o = '[oôö]'; u = '[uùûü]'; c = '[cç]' }
    # (chaque lettre peut être doublée dans le vrai nom : « esai » doit trouver « essai »)
    $motifs = @($mots | ForEach-Object { -join ($_.Substring(0, [math]::Min(4, $_.Length)).ToCharArray() | ForEach-Object { $k = [string]$_; if ($accents.ContainsKey($k)) { $accents[$k] + '+' } elseif ($k -match '\p{L}') { [regex]::Escape($k) + '+' } else { [regex]::Escape($k) } }) } | Select-Object -Unique)
    # dans le NOM (dernier élément du chemin). 02/12/2026 (vitesse) : le motif « …[^\\]*$ » sur la ligne entière repartait jusqu'à la
    # fin à chaque début de mot trouvé dans les dossiers au-dessus (15 s pour ~400 000 lignes) : on ne teste plus que le nom.
    $re = New-Object regex ('(?i)(' + ($motifs -join '|') + ')'), 'Compiled'
    $cand = New-Object Collections.Generic.List[string]
    try { foreach ($ligne in [IO.File]::ReadLines($fichierIndex, [Text.Encoding]::UTF8)) { if ($re.IsMatch($ligne, $ligne.LastIndexOf('\') + 1)) { $cand.Add($ligne) } } } catch {}
    # les lignes qui contiennent le plus de mots d'abord (une seule passe de note, limitée)
    # 02/12/2026 (vitesse) : 4 787 candidats pour « Factures Plombier 2019 » -> 1 500 passaient dans Note (lente) : 14 s. On compte
    # d'abord, sans script par ligne, combien de mots DIFFÉRENTS chaque NOM contient ; seuls les noms qui en ont le plus sont notés.
    $reMots = @($motifs | ForEach-Object { New-Object regex ('(?i)' + $_), 'Compiled' })
    $parCompte = @{}
    foreach ($l in $cand) {
        $nomL = $l.Substring($l.LastIndexOf('\') + 1); $k = 0
        foreach ($r in $reMots) { if ($r.IsMatch($nomL)) { $k++ } }
        if (-not $parCompte.ContainsKey($k)) { $parCompte[$k] = New-Object Collections.Generic.List[string] }
        $parCompte[$k].Add($l)
    }
    $tries = New-Object Collections.Generic.List[string]
    foreach ($k in @($parCompte.Keys | Sort-Object -Descending)) { foreach ($l in $parCompte[$k]) { if ($tries.Count -ge 400) { break }; $tries.Add($l) } }
    foreach ($p in $tries) {
        $n = Note ([IO.Path]::GetFileName($p)) ([IO.Path]::GetDirectoryName($p)) $mots
        if ($n -ge 3) { Ajouter-Resultat $p 'disque' $n 'index du disque' }
    }
    foreach ($r in @($resultats | Where-Object { $_.type -eq 'disque' })) {
        $r.type = if (Test-Path -LiteralPath $r.chemin -PathType Container) { 'dossier' } elseif (Test-Path -LiteralPath $r.chemin) { 'fichier' } else { 'disparu' }
        if ($r.type -eq 'dossier' -and $veutDossier) { $r.note += 1 } elseif ($r.type -eq 'fichier' -and $veutFichier) { $r.note += 0.5 } elseif ($r.type -eq 'disparu') { $r.note = 0 }
    }
    $cherche += "index du disque ($($cand.Count) candidats en $([int]$chrono.Elapsed.TotalSeconds) s)"
}

# 4. carte du PC : programmes, raccourcis, pages de Paramètres
if ($mots.Count) {
    try {
        # 02/12/2026 (nuit, en vrai) : « ouvre le dossier Factures Plombier 2019 » (qui n'existe pas) -> le dossier Temp ouvert, appelé
        # « le programme » : la phrase entière partait à la carte, et le mot « dossier » (le GENRE de la chose, pas son nom) collait à
        # toutes ses entrées « DOSSIER ». La carte reçoit seulement les mots du nom (sans dossier, fichier, mon…), et le type vient de la ligne.
        $sortie = @(& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'trouver-sur-pc.ps1') -Quoi ($motsBruts -join ' ') -Max 3 2>$null)
        foreach ($l in $sortie) {
            if ($l -match '^\[([\d.,]+)\] - (\S+) (.+)$') {
                $n = [double]($Matches[1] -replace ',', '.'); $genre = $Matches[2]; $ligne = $Matches[3]
                $cible = if ($ligne -match 'lancer : Start-Process (?:explorer\.exe )?"([^"]+)"') { $Matches[1] } else { $null }
                $typeC = if ($genre -match '(?i)^DOSSIER') { 'dossier' } elseif ($genre -match '(?i)^PARAM') { 'réglage' } else { 'programme' }
                if ($cible -and $n -ge 2) { Ajouter-Resultat $cible $typeC ([math]::Min(9, $n * 2)) 'carte du PC' }
            }
        }
        $cherche += 'carte du PC'
    } catch {}
}

# 5. Internet : si on parle d'un site / lien, ou si rien de bon n'a été trouvé sur le PC
$meilleurLocal = ($resultats | Measure-Object note -Maximum).Maximum
# 02/12/2026 (vitesse, g46) : « ouvre le dossier Factures Plombier 2019 » (introuvable) allait aussi sur Internet (~5 s) et en
# rapportait des modèles de factures : un DOSSIER ou un FICHIER nommé comme tel est sur le PC ; Internet ne peut pas le contenir.
$seulementPC = -not $veutWeb -and (Simple $Quoi) -match '\b(dossiers?|repertoires?|fichiers?)\b'
if (-not $carnetSur -and -not $seulementPC -and ($veutWeb -or -not $meilleurLocal -or $meilleurLocal -lt 4)) {
    try {
        $req = if ($veutWeb) { ($Quoi -replace '(?i)\b(va|aller|ouvre|trouve|cherche|donne[- ]moi|le lien( de| du| vers)?|l.adresse( de| du)?)\b', ' ').Trim() } else { $Quoi }
        $w = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rech -Requete $req -Max 5 2>$null | Out-String)
        $rang = 0
        foreach ($m in [regex]::Matches($w, '(?m)^\[\d+\]\s*(.+)\r?\n\s*(https?://\S+)')) {
            $rang++
            $titre = $m.Groups[1].Value.Trim(); $url = $m.Groups[2].Value.Trim()
            $n = Note "$titre $(([uri]$url).Host)" '' $mots
            if (-not $mots.Count) { $n = 6 }
            # sans « site / lien » dans la demande, un résultat Internet passe APRÈS ce qui est sur le PC (la chose est sans doute chez l'utilisateur)
            $n = if ($veutWeb) { $n - ($rang - 1) * 0.5 + 1 } else { [math]::Min($n - ($rang - 1) * 0.5, 3) }
            if ($n -gt 0) { Ajouter-Resultat $url 'site' $n "Internet : $titre" }
        }
        $cherche += 'Internet'
    } catch { $cherche += 'Internet (échec)' }
}

# à qui ? (« ton jeu » / « le jeu que tu as fait » = à oOTA ; « mon jeu » / « que j'ai fait moi-même » = à l'utilisateur)
$veutA = Proprietaire-Texte $Quoi
foreach ($r in $resultats) {
    $p = if ($r.type -eq 'site') { '' } else { Proprietaire-De $r.chemin $carnet }
    $r | Add-Member -NotePropertyName proprietaire -NotePropertyValue $p -Force
    # 22/11/2026 : « mon ancien pc » -> D:\<ancien-PC>\programation (marqué « à l'utilisateur ») passait devant D:\<ancien-PC> (sans
    # propriétaire noté). Ce qui est sur le PC et n'est pas à oOTA est à l'utilisateur : même bonus pour les deux.
    $pBonus = if (-not $p -and $r.type -ne 'site' -and $veutA -eq 'utilisateur' -and -not $r.chemin.StartsWith($projet, [StringComparison]::OrdinalIgnoreCase)) { 'utilisateur' } else { $p }
    if ($veutA -and $pBonus) { if ($pBonus -eq $veutA) { $r.note += 1.5 } else { $r.note -= 5 } }
}
# à note égale, le dossier qui CONTIENT l'autre passe devant (« l'ancien PC » plutôt qu'un de ses sous-dossiers qui reprend ces mots)
foreach ($r in $resultats) {
    if (@($resultats | Where-Object { $_ -ne $r -and $_.type -eq 'dossier' -and $_.note -ge $r.note -and $r.chemin.StartsWith($_.chemin.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) }).Count) { $r.note -= 0.01 }
}
function Qui($r) { if ($r.proprietaire -eq 'utilisateur') { ", à l'utilisateur" } elseif ($r.proprietaire -eq 'oota') { ', fait par oOTA' } else { '' } }
# à note égale : la version la plus RÉCENTE d'abord (13/11 : « ton jeu » ouvrait la version du 12/11, nom plus court, au lieu de la dernière)
function Date-De($r) { if ($r.type -eq 'site') { return [datetime]::MinValue }; try { (Get-Item -LiteralPath $r.chemin -ErrorAction Stop).LastWriteTime } catch { [datetime]::MinValue } }
$top = @($resultats | Where-Object { $_.note -gt 0 } | Sort-Object @{ e = 'note'; Descending = $true }, @{ e = { Date-De $_ }; Descending = $true }, @{ e = { $_.chemin.Length } } | Select-Object -First $Max)
Write-Output "Recherche de « $Quoi » (mots : $($mots -join ', ')) dans : $($cherche -join ' ; ')"
if (-not $top.Count) {
    Write-Output "RIEN TROUVÉ. NE DEMANDE PAS le chemin à l'utilisateur : relance localiser.ps1 avec un autre mot (synonyme, mot anglais, nom plus court, une partie du nom), ou avec -Web si c'est en ligne."
    exit 1
}
Write-Output "MEILLEUR RÉSULTAT : $($top[0].chemin)   ($($top[0].type), trouvé par : $($top[0].source)$(Qui $top[0]))"
Write-Output "Autres possibilités :"
$top | Select-Object -Skip 1 | ForEach-Object { Write-Output ("  [{0}] {1}  ({2}, {3}{4})" -f $_.note, $_.chemin, $_.type, $_.source, (Qui $_)) }
# Retenir : le meilleur résultat (s'il est net) entre dans le carnet, avec les mots de la demande -> la prochaine fois, trouvé en 0 s
# (seulement un gagnant NET : au moins 2 mots cherchés, ou une longueur d'avance sur le 2e)
# (13/11 : un site demandé = le 1er résultat Internet est retenu. Le résultat dit TOUJOURS clairement retenu ou non :
#  oOTA avait affirmé « j'ai retenu ces liens » alors que rien n'était enregistré.)
$net = $mots.Count -ge 2 -or $top.Count -eq 1 -or ($top[0].note - $top[1].note) -ge 1.5 -or ($veutWeb -and $top[0].type -eq 'site')
# 28/11/2026 : retenir ne renforce plus une erreur. (1) Un mot qui est le NOM exact d'un autre résultat n'est pas appris par celui-ci
# (« heretic » ne s'attache plus à « Assistant oOTA » quand un dossier « heretic » existe). (2) Quand le gagnant s'appelle exactement
# comme un mot demandé, les autres lieux du carnet qui avaient seulement APPRIS ce mot (pas dans leur nom) le perdent : oOTA désapprend.
$nomsAutres = @($resultats | Where-Object { $_.chemin -ne $top[0].chemin -and $_.type -ne 'site' } | ForEach-Object { Ecrase ([IO.Path]::GetFileNameWithoutExtension((Split-Path $_.chemin -Leaf))) })
$motsSurs = @($mots | Where-Object { $nomsAutres -notcontains $_ })
$motsExacts = @($motsDemandes | Where-Object { $top[0].type -ne 'site' -and $_ -eq (Ecrase ([IO.Path]::GetFileNameWithoutExtension((Split-Path $top[0].chemin -Leaf)))) })
if ($motsExacts.Count -and -not $SansRetenir -and -not $env:OOTA_CARNET_LECTURE_SEULE) {
    $lieuxC = @(Lire-Carnet); $corriges = @()
    foreach ($l in $lieuxC) {
        if ($l.chemin -eq $top[0].chemin) { continue }
        $nomL = Ecrase "$($l.nom) $(Split-Path ([string]$l.chemin) -Leaf)"
        $garde = @(@($l.mots) | Where-Object { $motsExacts -notcontains $_ -or (Contient $nomL $_) })
        if ($garde.Count -ne @($l.mots).Count) { $l.mots = $garde; $corriges += [string]$l.chemin }
    }
    if ($corriges.Count) { Ecrire-Carnet $lieuxC; Write-Output "(carnet corrigé : « $($motsExacts -join ', ') » retiré de $($corriges.Count) lieu(x) qui ne s'appellent pas comme ça)" }
}
if ($top[0].source -eq 'carnet') { if (-not $SansRetenir -and $motsSurs.Count) { [void](Ajouter-Lieu $top[0].chemin '' 'carnet' $motsSurs) }; Write-Output "(déjà dans le carnet des lieux)" }
elseif (-not $SansRetenir -and $net -and $top[0].note -ge 7) {
    $r = Ajouter-Lieu $top[0].chemin '' "trouvé par localiser ($($top[0].source))" $motsSurs
    if ($r) { Write-Output "(RETENU dans le carnet des lieux : $($top[0].chemin))" } else { Write-Output "(PAS retenu dans le carnet. Ne dis pas que tu l'as retenu.)" }
} else { Write-Output "(PAS retenu dans le carnet : résultat pas assez sûr. Ne dis pas que tu l'as retenu.)" }
# -Ouvrir : dossier -> Explorateur, site -> navigateur, document -> son programme. Jamais un exécutable ou un script.
if ($Ouvrir) {
    $b = $top[0]
    # 02/12/2026 (nuit, en vrai) : « ouvre le dossier Factures Plombier 2019 » (qui n'existe pas) ouvrait le meilleur résultat, même
    # faible (le dossier Temp, puis un PDF « facture_2667198 ») : ouvrir, c'est affirmer « c'est lui ». On n'ouvre que ce qui porte la
    # plupart des mots du nom (note 6 ou plus) et qui est du genre demandé ; sinon c'est un constat : introuvable, avec la piste.
    $genreOk = -not (($veutDossier -and $b.type -notin 'dossier', 'site') -or ($veutFichier -and -not $veutDossier -and $b.type -eq 'dossier'))
    if ($b.type -ne 'site' -and ($b.note -lt 6 -or -not $genreOk)) {
        $genre = if ($veutDossier) { 'dossier' } elseif ($veutFichier) { 'fichier' } else { 'chemin' }
        $nomQ = ($Quoi -replace '(?i)^\s*(le |la |les |l''|mon |ma |mes )?(dossiers?|fichiers?|r[eé]pertoires?)\s+', '').Trim()
        Write-Output "ÉCHEC : $genre « $nomQ » introuvable (rien ne porte ce nom ; piste la plus proche, PAS ouverte : $($b.chemin))"
        exit 1
    }
    try {
        if ($b.type -eq 'site') { Start-Process $b.chemin }
        elseif ($b.type -eq 'dossier') { Start-Process explorer.exe -ArgumentList "`"$($b.chemin)`"" }
        elseif ($b.chemin -match '(?i)\.(exe|bat|cmd|ps1|vbs|vbe|js|jse|wsf|msi|scr|com|lnk|reg|hta)$') { Write-Output "Pas ouvert automatiquement (programme ou script) : $($b.chemin)"; exit 0 }
        else { Invoke-Item -LiteralPath $b.chemin }
        Write-Output "OUVERT : $($b.chemin)"
    } catch { Write-Output "ÉCHEC à l'ouverture : $($_.Exception.Message)"; exit 1 }
}
exit 0
