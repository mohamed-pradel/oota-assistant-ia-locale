# modules\affichage.ps1 : le confort de la fenêtre d'oOTA (02/12/2026, demande de l'utilisateur : « je veux que ce soit un terminal, mais
# agréable à utiliser » ; les 10 points proposés, tous acceptés). Tout passe par le Write-Host d'oOTA (assistant.ps1), donc aucun des
# centaines d'appels n'a été changé. Seulement dans une vraie fenêtre (pas en test, pas en -Question, pas par SSH).
#  1. retour à la ligne ENTRE deux mots, selon la largeur de la fenêtre (avant : « un t / ournevis », « récupé / rer ») ;
#  2. listes : « 3.Salade » -> « 3. Salade », la suite d'un point alignée sous son texte ;
#  3. ta question en couleur, une fine ligne entre deux échanges, la réponse décalée d'une marge ;
#  4. pendant le travail, UNE ligne d'état qui se met à jour sur place (au lieu des lignes grises empilées) ; le détail : !details ;
#     l'onglet de la fenêtre tourne avec le temps écoulé ;
#  5. une barre d'infos (modèle chargé, voix, micro, dernière réponse, mode) : la ligne juste au-dessus de « Toi » (voir plus bas) ;
#  6. raccourcis : Ctrl+C sur une ligne vide copie la dernière réponse (deux fois = fermer, comme avant), Ctrl+L efface l'écran,
#     Tab complète un nom de fichier ou de dossier ;
#  7. les chemins de fichiers des réponses s'ouvrent d'un Ctrl+clic (liens de Windows Terminal) ;
#  8. ↑ retrouve aussi les demandes des jours d'avant (fichier %LOCALAPPDATA%\oOTA\saisies.txt) ;
#  9. une très longue réponse s'arrête à chaque écran : Entrée = la suite, Échap = tout le reste d'un coup ;
# 10. un thème de couleurs au choix : !theme sombre | doux | contraste (retenu d'une fois sur l'autre).

# ($script:eA, le caractère Échap des séquences, vient d'assistant.ps1)
$script:fichierInterface = Join-Path $env:LOCALAPPDATA 'oOTA\interface.json'
$script:fichierSaisies = Join-Path $env:LOCALAPPDATA 'oOTA\saisies.txt'
$script:affichageActif = $null
# une vraie fenêtre interactive ? (sinon tout s'écrit comme avant, sans rien changer)
function Affichage-Actif {
    if ($null -eq $script:affichageActif) {
        $script:affichageActif = (-not $env:OOTA_CHARGER_FONCTIONS) -and (-not $env:OOTA_AFFICHAGE_SIMPLE) -and (-not $env:SSH_CONNECTION) -and (-not $Question) -and (-not $Test) -and
            $(try { [void][Console]::CursorLeft; [Console]::WindowWidth -gt 20 } catch { $false })
    }
    return $script:affichageActif
}
function Largeur-Fenetre { try { [math]::Max(30, [Console]::WindowWidth) } catch { 100 } }

# --- longueur à l'écran (sans les séquences de couleur, de lien, ni les images) ------------------------------------------
function Longueur-Visible([string]$s) {
    if (-not $s) { return 0 }
    $e = $script:eA
    $n = 0
    foreach ($m in [regex]::Matches($s, "$e\[(\d*)C")) { $n += $(if ($m.Groups[1].Value) { [int]$m.Groups[1].Value } else { 1 }) }   # « avance de N colonnes » (après une icône)
    $t = [regex]::Replace($s, "${e}P.*?$e\\", '')                       # image Sixel
    $t = [regex]::Replace($t, "$e\][^\a$e]*(\a|$e\\)", '')               # lien (OSC 8), titre
    $t = [regex]::Replace($t, "$e\[[0-9;?]*[ -/]*[@-~]", '')            # couleurs, déplacements
    $t = [regex]::Replace($t, "$e[78]", '')                              # garder / reprendre la position
    return $n + $t.Length
}

# --- 1 et 2 : plier un morceau de texte entre deux mots ------------------------------------------------------------------
# $etat : colonne où l'on est, retrait des lignes suivantes (liste), marge, début de ligne. Rend le texte à écrire (avec ses
# retours à la ligne et ses retraits). Pur : sans console, pour les tests.
$reDebutListe = '^(\s*)((?:[•\-\*◦]|\d{1,3}[.)])\s+)'
function Nouvel-Etat-Pliage([int]$colonne = 0) { @{ col = $colonne; retrait = 0; debut = ($colonne -eq 0) } }
function Plier-Morceau([string]$s, [int]$larg, $etat) {
    $sb = New-Object Text.StringBuilder
    $morceaux = [regex]::Split($s, '(\r?\n)')
    foreach ($p in $morceaux) {
        if ($p -match '^\r?\n$') { [void]$sb.Append("`n"); $etat.col = 0; $etat.retrait = 0; $etat.debut = $true; continue }
        if (-not $p) { continue }
        if ($etat.debut) {
            $etat.debut = $false
            # « 3.Salade » : l'espace manquante après le numéro d'une liste (seulement en début de ligne, pas « 3.5 » ni « 2.0 »)
            $p = [regex]::Replace($p, '^(\s*)(\d{1,3})\.(?=[^\d\s.])', '$1$2. ')
            $marge = if ($p -match '^\s') { '' } else { '  ' }   # 3 : la réponse décalée d'une marge (ce qui a déjà un retrait le garde)
            $nu = [regex]::Replace($p, "$($script:eA)\[[0-9;?]*[ -/]*[@-~]", '')
            $m = [regex]::Match($nu, $reDebutListe)
            $etat.retrait = $marge.Length + $(if ($m.Success) { $m.Groups[1].Length + $m.Groups[2].Length } else { ([regex]::Match($nu, '^\s*')).Length })
            if ($etat.retrait -gt $larg / 2) { $etat.retrait = 2 }
            if ($marge) { [void]$sb.Append($marge); $etat.col += $marge.Length }
        }
        foreach ($tok in [regex]::Matches($p, '\s+|\S+')) {
            $t = $tok.Value; $v = Longueur-Visible $t
            if ($t -match '^\s+$') {
                if ($etat.col + $v -ge $larg - 1) { [void]$sb.Append("`n" + (' ' * $etat.retrait)); $etat.col = $etat.retrait; continue }   # une espace en fin de ligne : la ligne suivante
                [void]$sb.Append($t); $etat.col += $v; continue
            }
            if ($etat.col + $v -gt $larg - 1 -and $etat.col -gt $etat.retrait -and $v -le $larg - 1 - $etat.retrait) {
                $sb.Length = [math]::Max(0, $sb.Length - ([regex]::Match($sb.ToString(), ' +$')).Length)   # pas d'espaces au bout de la ligne
                [void]$sb.Append("`n" + (' ' * $etat.retrait)); $etat.col = $etat.retrait
            }
            [void]$sb.Append($t); $etat.col += $v
            if ($etat.col -ge $larg) { $etat.col = $etat.col % $larg }   # un mot plus long que la ligne : la console le coupe elle-même
        }
    }
    return $sb.ToString()
}

# --- 7 : les chemins de fichiers qui existent deviennent des liens (Ctrl+clic dans Windows Terminal) -----------------------
function Liens-Fichiers([string]$s) {
    if (-not $s -or $s -notmatch '[A-Za-z]:\\') { return $s }
    $e = $script:eA
    return [regex]::Replace($s, '[A-Za-z]:\\[^\r\n"«»<>|*?\e]+', {
        param($m)
        $c = $m.Value.TrimEnd(' ', '.', ',', ';', ':', ')')
        while ($c -and -not (Test-Path -LiteralPath $c)) { $i = $c.LastIndexOfAny(' ,;('.ToCharArray()); if ($i -lt 3) { $c = $null; break }; $c = $c.Substring(0, $i).TrimEnd(' ', '.', ',', ';', ':') }
        if (-not $c) { return $m.Value }
        $uri = 'file:///' + (($c -replace '\\', '/') -replace ' ', '%20')
        "$e]8;;$uri$e\$c$e]8;;$e\" + $m.Value.Substring($c.Length)
    })
}

# --- 10 : thèmes -------------------------------------------------------------------------------------------------------
$script:themes = [ordered]@{
    sombre    = @{ nom = 'sombre (celui d''origine)'; carte = @{}; accent = '0;255;231'; ligne = '70;78;96' }
    doux      = @{ nom = 'doux (couleurs moins vives)'; carte = @{ Cyan = 'DarkCyan'; Green = 'DarkGreen'; Yellow = 'DarkYellow'; Magenta = 'DarkMagenta'; White = 'Gray' }; accent = '110;190;185'; ligne = '58;64;78' }
    contraste = @{ nom = 'contraste fort (gris plus clairs)'; carte = @{ DarkGray = 'Gray'; DarkCyan = 'Cyan'; DarkYellow = 'Yellow'; DarkGreen = 'Green'; Gray = 'White' }; accent = '120;255;255'; ligne = '135;145;165' }
}
$script:themeActuel = 'sombre'
function Lire-Interface { try { if (Test-Path $script:fichierInterface) { return ([IO.File]::ReadAllText($script:fichierInterface, [Text.Encoding]::UTF8) | ConvertFrom-Json) } } catch {}; return $null }
function Ecrire-Interface($o) { try { New-Item -ItemType Directory -Force (Split-Path $script:fichierInterface) | Out-Null; [IO.File]::WriteAllText($script:fichierInterface, ($o | ConvertTo-Json), (New-Object Text.UTF8Encoding $false)) } catch {} }
function Charger-Theme { $i = Lire-Interface; if ($i -and $i.theme -and $script:themes.Contains([string]$i.theme)) { $script:themeActuel = [string]$i.theme } }
function Couleur-Theme($c) {
    if ($null -eq $c -or '' -eq "$c") { return $c }
    $carte = $script:themes[$script:themeActuel].carte
    $n = [string]$c
    if ($carte.ContainsKey($n)) { return [ConsoleColor]$carte[$n] }
    return $c
}
# la couleur d'accent (gras, titres) est écrite en RVB dans les textes : elle suit aussi le thème
function Accent-Theme([string]$s) {
    if ($script:themeActuel -eq 'sombre' -or -not $s) { return $s }
    return $s.Replace('38;2;0;255;231', '38;2;' + $script:themes[$script:themeActuel].accent)
}
function Commande-Theme([string]$q) {
    if ($q -notmatch '(?i)^\s*!th[eè]me\s*(\S*)\s*$') { return $false }
    $choix = $Matches[1].ToLower()
    if (-not $choix -or -not $script:themes.Contains($choix)) {
        Write-Host "  Thèmes : $(($script:themes.Keys | ForEach-Object { "$_ ($($script:themes[$_].nom -replace '^\w+ ', ''))" }) -join ' · ')" -ForegroundColor DarkCyan
        Write-Host "  Thème actuel : $script:themeActuel. Exemple : !theme doux" -ForegroundColor DarkCyan
        return $true
    }
    $script:themeActuel = $choix
    $i = Lire-Interface; $o = [ordered]@{ theme = $choix }; if ($i) { foreach ($p in $i.PSObject.Properties) { if ($p.Name -ne 'theme') { $o[$p.Name] = $p.Value } } }
    Ecrire-Interface $o
    Write-Host "  Thème « $choix » : $($script:themes[$choix].nom). Il reste choisi la prochaine fois." -ForegroundColor Cyan
    return $true
}

# --- 4 : la ligne d'état pendant le travail ----------------------------------------------------------------------------
$script:statutActif = $false; $script:statutAffiche = $false; $script:contenuVu = $false
$script:detailsDemande = New-Object Collections.ArrayList; $script:detailsDerniere = @()
$script:toupie = @([char]0x280B, [char]0x2819, [char]0x2839, [char]0x2838, [char]0x283C, [char]0x2834, [char]0x2826, [char]0x2827, [char]0x2807, [char]0x280F)
$script:iToupie = 0
# le texte de la ligne d'état (pur) : signe qui tourne, message sans parenthèses, temps écoulé ; coupé à la largeur
function Texte-Statut([string]$msg, [double]$secondes, [int]$i, [int]$larg) {
    $m = ($msg.Trim() -replace '^\((.*)\)$', '$1' -replace '\s+', ' ').Trim()
    $fin = " · $([int]$secondes) s"
    $place = $larg - 6 - $fin.Length
    if ($m.Length -gt $place) { $m = $m.Substring(0, [math]::Max(0, $place - 1)) + [char]0x2026 }
    "  $($script:toupie[$i % $script:toupie.Count]) $m$fin"
}
function Statut-Debut {
    $script:detailsDemande = New-Object Collections.ArrayList
    $script:contenuVu = $false; $script:statutAffiche = $false; $script:lignesReponse = 0; $script:sansPause = $false; $script:pausePrete = $false
    $script:chronoStatut = [Diagnostics.Stopwatch]::StartNew()
    $script:statutActif = [bool](Affichage-Actif)
    $global:ootaArret.statut = ''; $global:ootaArret.debutStatut = Get-Date
}
function Statut-Effacer { if ($script:statutAffiche) { try { [Console]::Write("`r$($script:eA)[2K") } catch {}; $script:statutAffiche = $false } }
function Statut-Message([string]$msg) {
    [void]$script:detailsDemande.Add($msg.Trim())
    $global:ootaArret.statut = ($msg.Trim() -replace '^\((.*)\)$', '$1')
    try {
        if (-not $script:statutAffiche -and [Console]::CursorLeft -ne 0) { [Console]::Write("`n") }
        $script:iToupie++
        $t = Texte-Statut $msg $script:chronoStatut.Elapsed.TotalSeconds $script:iToupie (Largeur-Fenetre)
        $c = Couleur-Theme ([ConsoleColor]::DarkGray)
        [Console]::Write("`r$($script:eA)[2K"); $ancien = [Console]::ForegroundColor; [Console]::ForegroundColor = $c; [Console]::Write($t); [Console]::ForegroundColor = $ancien
        $script:statutAffiche = $true
    } catch {}
}
function Statut-Fin {
    Statut-Effacer
    $script:detailsDerniere = @($script:detailsDemande); $script:statutActif = $false
    $global:ootaArret.statut = ''; $global:ootaArret.debutStatut = $null
    if (Affichage-Actif) { Titre-Fenetre ([string]$script:titreFin) }   # le veilleur a pu réécrire l'onglet après la fin
}
# un message gris d'avancement (« (je lis la page…) ») pendant le travail, avant que la réponse commence
function Est-Message-Avancement($objet, $p) {
    $script:statutActif -and -not $script:contenuVu -and $objet -is [string] -and -not $p.NoNewline -and
        $p.ContainsKey('ForegroundColor') -and $p.ForegroundColor -in [ConsoleColor]::DarkGray, [ConsoleColor]::DarkYellow -and $objet -match '^\s+\S'
}

# --- 9 : une longue réponse s'arrête à chaque écran ---------------------------------------------------------------------
$script:lignesReponse = 0; $script:sansPause = $false; $script:pausePrete = $false   # pause due, jouée seulement si une ligne suit (pas après la dernière)
function Doit-Faire-Pause([int]$lignes, [int]$hauteur) { $hauteur -ge 12 -and $lignes -ge $hauteur - 4 }
function Pause-Page {
    $e = $script:eA
    $global:ootaArret.pause = $true   # le veilleur (Échap = stop) laisse le clavier à la pause
    try {
        Start-Sleep -Milliseconds 120
        [Console]::Write("$e[38;2;110;120;140m  ── Entrée : la suite · Échap : tout le reste ──$e[0m")
        while ($true) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'Escape') { $script:sansPause = $true; break }
            if ($k.Key -in 'Enter', 'Spacebar', 'PageDown', 'DownArrow') { break }
        }
        [Console]::Write("`r$e[2K")
    } catch {} finally { $global:ootaArret.pause = $false }
    $script:lignesReponse = 0; $script:pausePrete = $false
}

# --- l'écriture elle-même (appelée par le Write-Host d'oOTA) --------------------------------------------------------------
$script:etatPliage = $null
function Ecrire-Console($objet, $p) {
    # 4 : un message d'avancement va sur la ligne d'état ; tout autre texte l'efface d'abord
    if (Est-Message-Avancement $objet $p) { Statut-Message ([string]$objet); return }
    Statut-Effacer
    $s = if ($null -eq $objet) { '' } elseif ($objet -is [string]) { $objet } else { "$objet" }
    if ($s.Trim() -and -not $p.ContainsKey('ForegroundColor')) { $script:contenuVu = $true }   # la réponse a commencé
    $fg = if ($p.ContainsKey('ForegroundColor')) { Couleur-Theme $p.ForegroundColor } else { $null }
    $larg = Largeur-Fenetre
    # (essai physique, 02/12 : en bas de l'écran, le petit logo (image Sixel) faisait défiler Windows Terminal sans que PowerShell le
    # sache : le logo restait seul sur sa ligne et le texte passait en dessous. On fait d'abord la place, puis on remonte.)
    if ($s.Contains("$($script:eA)P")) { try { if ([Console]::CursorTop -ge [Console]::WindowHeight - 2) { $c0 = [Console]::CursorLeft; Microsoft.PowerShell.Utility\Write-Host "`n"; [Console]::Write("$($script:eA)[2A$($script:eA)[$($c0 + 1)G") } } catch {} }
    $col = try { [Console]::CursorLeft } catch { 0 }
    if (-not $script:etatPliage -or $script:etatPliage.col -ne $col) { $script:etatPliage = Nouvel-Etat-Pliage $col; if ($col -ne 0) { $script:etatPliage.debut = $false } }
    # (essai physique : « 17 × 23 = **391** » : les réponses écrites par le code gardaient les étoiles du gras) : le gras s'affiche
    if (-not $fg -and $s.Contains('**')) { $s = $s -replace '\*\*([^*\r\n]+)\*\*', "$($script:eA)[1;38;2;0;255;231m`$1$($script:eA)[0m" }
    $texte = Plier-Morceau (Accent-Theme (Liens-Fichiers $s)) $larg $script:etatPliage
    if (-not $p.NoNewline) { $texte += "`n"; $script:etatPliage.col = 0; $script:etatPliage.retrait = 0; $script:etatPliage.debut = $true }
    # 9 : une très longue réponse s'arrête à chaque écran (seulement pendant une demande, une fois la réponse commencée)
    $morceaux = [regex]::Split($texte, '(?<=\n)')
    foreach ($m in $morceaux) {
        if (-not $m) { continue }
        if ($script:pausePrete -and -not $script:sansPause) { Pause-Page }
        # (la transcription de PowerShell, que lit outils\essai-comme-utilisateur.ps1, n'enregistre une ligne qu'à un VRAI retour à
        # la ligne : un « \n » dans le texte ne suffit pas. Chaque fin de ligne est donc écrite par Write-Host sans -NoNewline.)
        $fin = $m.EndsWith("`n")
        $w = @{ Object = $(if ($fin) { $m.Substring(0, $m.Length - 1) } else { $m }); NoNewline = (-not $fin) }
        if ($fg) { $w.ForegroundColor = $fg }
        if ($p.ContainsKey('BackgroundColor')) { $w.BackgroundColor = $p.BackgroundColor }
        Microsoft.PowerShell.Utility\Write-Host @w
        if ($m.EndsWith("`n") -and $script:statutActif -and $script:contenuVu -and -not $script:sansPause) {
            $script:lignesReponse++
            $h = try { [Console]::WindowHeight } catch { 0 }
            if (Doit-Faire-Pause $script:lignesReponse $h) { $script:pausePrete = $true }
        }
    }
}

# --- 3 et 5 : la ligne entre deux échanges, avec les infos d'oOTA ; l'invite « Toi » en couleur -----------------------------
# 02/12/2026 (essai physique) : une barre VRAIMENT fixe en bas (zone de défilement réservée par séquences) a été essayée : la console
# de PowerShell fait défiler l'écran à sa façon, sans respecter la zone : la barre disparaissait dès qu'une réponse faisait défiler,
# et la position de la saisie était faussée (« Toi : » effacé). La barre est donc la fine ligne de séparation elle-même, juste
# au-dessus de « Toi » : quand oOTA attend ta demande, elle est toujours en bas de l'écran, au même endroit.
$script:barreActive = $false; $script:derniereDuree = $null
function Infos-Barre {
    $charge = ''
    try { $ps = @((Invoke-RestMethod "$api/api/ps" -TimeoutSec 1).models | ForEach-Object { $_.name -replace ':latest$', '' } | Where-Object { $_ -notmatch 'embed|paraphrase' }); $charge = if ($ps.Count) { "chargé : $($ps -join ', ')" } else { 'aucun modèle chargé' } } catch { $charge = 'Ollama ne répond pas' }
    $voix = if ($script:lectureActive) { 'voix oui (F4)' } else { 'voix non (F4)' }
    $micro = if (-not $script:oreille -or $script:oreille.HasExited) { $null } elseif ($script:microCoupe) { 'micro coupé (F2)' } else { 'micro ouvert (F2)' }
    $mode = if ($script:modeQualite) { 'mode qualité' } else { $null }
    $der = if ($null -ne $script:derniereDuree) { "dernière réponse $([math]::Round($script:derniereDuree)) s" } else { $null }
    @($charge, $voix, $micro, $mode, $der, 'F1 aide')
}
# la ligne (pure) : « ── chargé : … · voix non (F4) · … ──────── », coupée ou complétée à la largeur
function Texte-Barre($infos, [int]$larg) {
    $tiret = [string][char]0x2500
    $milieu = ' ' + (@($infos | Where-Object { $_ }) -join ' · ') + ' '
    $place = $larg - 1 - 2
    if ($milieu.Length -gt $place) { $milieu = $milieu.Substring(0, [math]::Max(0, $place - 2)) + [char]0x2026 + ' ' }
    return ($tiret * 2) + $milieu + ($tiret * [math]::Max(0, $place - $milieu.Length))
}
function Ligne-Separation {
    if (-not (Affichage-Actif)) { return }
    try {
        $e = $script:eA; $larg = [math]::Min((Largeur-Fenetre), 160)
        $t = if ($script:barreActive) { Texte-Barre (Infos-Barre) $larg } else { [string][char]0x2500 * ($larg - 1) }
        Microsoft.PowerShell.Utility\Write-Host ''
        Microsoft.PowerShell.Utility\Write-Host "$e[38;2;$($script:themes[$script:themeActuel].ligne)m$t$e[0m" -NoNewline
    } catch {}
}
function Dessiner-Barre { }   # (la barre est dans Ligne-Separation)
function Installer-Barre { if ((Affichage-Actif) -and -not $env:OOTA_SANS_BARRE) { $script:barreActive = $true } }
function Retirer-Barre { $script:barreActive = $false }
# (couleurs de console et non séquences : la transcription garde « Toi … : » lisible pour l'outil d'essai)
function Ecrire-Toi([string]$suite = '', [string]$couleurSuite = 'DarkGray') {
    $acc = if ($script:themeActuel -eq 'doux') { 'DarkCyan' } else { 'Cyan' }
    Microsoft.PowerShell.Utility\Write-Host ''
    Microsoft.PowerShell.Utility\Write-Host 'Toi' -NoNewline -ForegroundColor $acc
    if ($suite) { Microsoft.PowerShell.Utility\Write-Host " $suite" -NoNewline -ForegroundColor $couleurSuite }
    Microsoft.PowerShell.Utility\Write-Host ' : ' -NoNewline -ForegroundColor $acc
}
# 6 : Ctrl+L
function Effacer-Ecran { try { [Console]::Clear() } catch {} }
# 6 : Ctrl+C sur une ligne vide copie la dernière réponse (sans les marques du Markdown) ; $true si copiée
function Texte-A-Copier([string]$t) { ($t -replace '\*\*([^*]+)\*\*', '$1' -replace '(?m)^#{1,6}\s+', '' -replace '`', '' -replace '(?m)^(\s*)[-*]\s+', '$1- ').Trim() }
function Copier-Derniere-Reponse {
    $r = @($historique | Where-Object { $_.role -eq 'assistant' }) | Select-Object -Last 1
    if (-not $r -or -not ([string]$r.content).Trim()) { return $false }
    try { Set-Clipboard -Value (Texte-A-Copier ([string]$r.content)); return $true } catch { return $false }
}

# --- 6 : Tab complète un nom de fichier ou de dossier -----------------------------------------------------------------
# le dernier mot tapé (ou un chemin) : les noms qui commencent pareil, dans le dossier du chemin, sinon Bureau, Documents,
# Téléchargements, Images. Rend le texte complété, ou $null s'il n'y a rien à compléter (Tab garde alors son menu « Qui répond ? »).
function Completer-Fichier([string]$texte, [string[]]$racines = $null) {
    $m = [regex]::Match($texte, '(?:"([^"]*)|([A-Za-z]:\\[^"]*?)|(\S{2,}))$')
    if (-not $m.Success) { return $null }
    $mot = if ($m.Groups[1].Success) { $m.Groups[1].Value } elseif ($m.Groups[2].Success) { $m.Groups[2].Value } else { $m.Groups[3].Value }
    if (-not $mot -or $mot.StartsWith('!')) { return $null }
    $avant = $texte.Substring(0, $texte.Length - $mot.Length)
    if ($mot -match '^[A-Za-z]:\\') {
        $dos = Split-Path $mot; $deb = Split-Path $mot -Leaf
        if ($mot.EndsWith('\')) { $dos = $mot.TrimEnd('\') + '\'; $deb = '' }
        $cands = @(Get-ChildItem -LiteralPath $dos -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "$deb*" } | Sort-Object Name)
        if (-not $cands.Count) { return $null }
        $choix = Prefixe-Commun @($cands | ForEach-Object { $_.Name })
        if ($choix.Length -le $deb.Length -and $cands.Count -gt 1) { return $null }
        $nom = if ($cands.Count -eq 1) { $cands[0].Name + $(if ($cands[0].PSIsContainer) { '\' } else { '' }) } else { $choix }
        return $avant + (Join-Path $dos $nom) -replace '\\\\', '\'
    }
    if ($mot.Length -lt 3) { return $null }
    if (-not $racines) {
        $dl = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
        $racines = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), $dl, [Environment]::GetFolderPath('MyPictures')) | Where-Object { $_ -and (Test-Path $_) }
    }
    $noms = @(@(foreach ($r in $racines) { Get-ChildItem -LiteralPath $r -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "$mot*" -and $_.Name -notlike 'desktop.ini' } | ForEach-Object { $_.Name } }) | Select-Object -Unique)   # (@( ) : un seul nom reste une liste)
    if (-not $noms.Count) { return $null }
    $choix = if ($noms.Count -eq 1) { $noms[0] } else { Prefixe-Commun $noms }
    if ($choix.Length -le $mot.Length) { return $null }
    return $avant + $choix
}
function Prefixe-Commun([string[]]$l) {
    if (-not $l.Count) { return '' }
    $p = $l[0]
    foreach ($x in $l) { while ($p -and -not $x.StartsWith($p, [StringComparison]::OrdinalIgnoreCase)) { $p = $p.Substring(0, $p.Length - 1) } }
    return $p
}

# --- 8 : les demandes tapées, gardées d'un jour à l'autre ----------------------------------------------------------------
$reSaisieSecrete = '(?i)mot de passe|password|passwd|\bpin\b|\bcode\s*(secret|d.acc[eè]s)?\s*[:=]|\biban\b|carte (bancaire|bleue)'
function Charger-Saisies-Fichier([string]$f = $script:fichierSaisies) {
    try { if (Test-Path -LiteralPath $f) { return @([IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8) | Where-Object { $_.Trim() } | Select-Object -Last 200) } } catch {}
    return @()
}
function Ajouter-Saisie-Fichier([string]$t, [string]$f = $script:fichierSaisies) {
    $t = $t.Trim()
    if (-not $t -or $t.Length -gt 500 -or $t -match "`n" -or $t -match $reSaisieSecrete) { return }   # jamais un secret dans le fichier
    if ($t -match '(?i)^(quitter|exit|nouveau|au revoir|bye)$') { return }   # (rien d'utile à rappeler)
    try {
        New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null
        $l = @(Charger-Saisies-Fichier $f)
        if ($l.Count -and $l[$l.Count - 1] -eq $t) { return }
        $l = @($l) + @($t) | Select-Object -Last 200
        [IO.File]::WriteAllLines($f, [string[]]$l, (New-Object Text.UTF8Encoding $false))
    } catch {}
}
