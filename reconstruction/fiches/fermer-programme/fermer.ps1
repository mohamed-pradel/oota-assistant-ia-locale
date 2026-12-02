# Fermer un programme proprement, ou lister ceux qui sont ouverts (17/11/2026).
# Pourquoi : le 17/11, « ferme le navigateur ferfox » -> Goose a tapé « Stop-Process -Id 35640 -Force » sans regarder quel programme
# c'était. Ici le programme est retrouvé par son NOM (fautes tolérées : « ferfox » -> firefox), les programmes vitaux sont refusés,
# la fermeture est d'abord douce (comme cliquer sur la croix : le programme peut demander d'enregistrer) et le résultat est VÉRIFIÉ.
#   fermer.ps1 liste
#   fermer.ps1 fermer firefox            (douce ; s'il reste ouvert, le dit)
#   fermer.ps1 fermer firefox -Forcer    (de force : seulement si l'utilisateur l'a demandé, le travail non enregistré est perdu)
#   fermer.ps1 fermer firefox -Simuler   (dit ce qu'il fermerait, sans rien fermer)
param([string]$Action = 'liste', [string]$Nom = '', [switch]$Forcer, [switch]$Simuler, [int]$Attente = 8)

$vitaux = '^(system|idle|registry|svchost|csrss|wininit|winlogon|services|lsass|smss|dwm|explorer|fontdrvhost|sihost|ctfmon|searchhost|startmenuexperiencehost|shellexperiencehost|textinputhost|runtimebroker|securityhealth.*|msmpeng|ollama.*|goose|claude|node|powershell|pwsh|windowsterminal|openconsole|conhost|cmd|python\d*|sshd|tailscale.*)$'
# mots courants -> noms de programmes (le nom affiché n'est pas toujours celui du processus)
$familles = @{
    'navigateur' = 'firefox|chrome|msedge|brave|opera|vivaldi'; 'internet' = 'firefox|chrome|msedge|brave|opera|vivaldi'
    'edge' = 'msedge'; 'word' = 'winword'; 'excel' = 'excel'; 'powerpoint' = 'powerpnt'; 'outlook' = 'outlook|olk'
    'bloc' = 'notepad'; 'notes' = 'notepad'; 'calculatrice' = 'calculatorapp|calc'; 'calculette' = 'calculatorapp|calc'; 'teams' = 'ms-teams|teams'
    'musique' = 'spotify|vlc|music'; 'video' = 'vlc|mpc-hc.*|movies'; 'jeu' = 'steam|epicgameslauncher'
}

$synonymesTitre = @{ 'calculette' = 'calculatrice'; 'reglages' = 'paramètres'; 'parametres' = 'paramètres'; 'photo' = 'photos' }
# 29/11/2026 (soir, cas g48) : les applis du Microsoft Store (Calculatrice, Paramètres, Photos…) ont leur fenêtre dans
# ApplicationFrameHost, un seul processus qui les héberge TOUTES : « ferme la calculatrice » l'aurait arrêté, et toutes ces applis
# avec. Pour un hôte de fenêtres, on ferme seulement la fenêtre dont le titre porte le nom (comme un clic sur sa croix), vérifié.
$hotesFenetres = '^(applicationframehost)$'

function Est-Proche([string]$a, [string]$b) {
    # $a = mot de la demande, $b = nom du programme. Même mot, ou $a début/partie de $b (« fire » -> firefox), ou fautes de frappe :
    # 2 fautes à partir de 6 lettres (« ferfox » / « firefox »), 1 faute à 5 lettres, aucune en dessous (« ping » n'est pas « pong »).
    # Jamais l'inverse ($b dans $a) : « zzqxprogramme » contenait « program » (description de wpscloudsvr) et l'a fermé (essai du 17/11).
    # Seulement au DÉBUT de $b, jamais au milieu : « ping » est au milieu de « snippingtool », et le test « fermer ping » a fermé
    # l'Outil Capture d'écran de l'utilisateur (17/11 au soir ; il avait une fenêtre, ping non, donc lui seul a été gardé).
    $a = $a.ToLower(); $b = $b.ToLower()
    if (-not $a -or -not $b) { return $false }
    if ($a -eq $b -or ($a.Length -ge 4 -and $b.StartsWith($a))) { return $true }
    $permis = if ($a.Length -ge 6) { 2 } elseif ($a.Length -eq 5) { 1 } else { 0 }
    if (-not $permis -or $a[0] -ne $b[0] -or [math]::Abs($a.Length - $b.Length) -gt $permis) { return $false }
    $avant = @(0..$b.Length)
    for ($i = 1; $i -le $a.Length; $i++) {
        $ligne = @($i) + @(1..$b.Length | ForEach-Object { 0 })
        for ($j = 1; $j -le $b.Length; $j++) {
            $cout = if ($a[$i - 1] -eq $b[$j - 1]) { 0 } else { 1 }
            $ligne[$j] = [math]::Min([math]::Min($avant[$j] + 1, $ligne[$j - 1] + 1), $avant[$j - 1] + $cout)
        }
        $avant = $ligne
    }
    return ($avant[$b.Length] -le $permis)
}

function Description-Processus($p) { try { [string]$p.MainModule.FileVersionInfo.FileDescription } catch { '' } }

function Trouver-Programmes([string]$nom) {
    # rend les noms de processus qui correspondent à la demande (par nom, description ou titre de fenêtre)
    $mots = @([regex]::Matches($nom.ToLower(), '[a-z0-9à-ÿ\-]{3,}') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^(le|la|les|mon|programme|logiciel|application|appli|fenetre|fenêtre|ouvert|ouverte)$' })
    # le mot dit n'est pas toujours celui du titre de la fenêtre (« calculette » -> fenêtre « Calculatrice »)
    $mots = @($mots + @($mots | ForEach-Object { if ($synonymesTitre.ContainsKey($_)) { $synonymesTitre[$_] } }) | Select-Object -Unique)
    $motifs = @($mots | ForEach-Object { if ($familles.ContainsKey($_)) { $familles[$_] } })
    $trouves = @{}
    foreach ($p in Get-Process -ErrorAction SilentlyContinue) {
        $pn = $p.ProcessName.ToLower()
        $ok = $false
        foreach ($m in $motifs) { if ($pn -match "^($m)$") { $ok = $true } }
        if (-not $ok) {
            $desc = (Description-Processus $p).ToLower()
            foreach ($w in $mots) {
                if ((Est-Proche $w $pn) -or ($desc -and @($desc -split '[^a-z0-9à-ÿ]+' | Where-Object { $_.Length -ge 3 -and (Est-Proche $w $_) }).Count) -or
                    ($p.MainWindowTitle -and $w.Length -ge 4 -and $p.MainWindowTitle.ToLower() -match "(?<![a-z0-9à-ÿ])$([regex]::Escape($w))")) { $ok = $true; break }   # début d'un mot du titre seulement
            }
        }
        if ($ok) { if (-not $trouves.ContainsKey($pn)) { $trouves[$pn] = @() }; $trouves[$pn] += $p }
    }
    return $trouves
}

function Garder-Visibles([hashtable]$trouves) {
    # si des programmes trouvés ont une fenêtre, garder seulement ceux-là
    $avecFenetre = @($trouves.Keys | Where-Object { @($trouves[$_] | Where-Object { $_.MainWindowHandle -ne 0 }).Count })
    if ($avecFenetre.Count) { foreach ($k in @($trouves.Keys)) { if ($avecFenetre -notcontains $k) { $trouves.Remove($k) } } }
    return $trouves
}

function Charger-Fenetres {
    if (-not ('OotaFen.W' -as [type])) {
        Add-Type -Namespace OotaFen -Name W -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
public delegate bool EnumProc(IntPtr h, IntPtr l);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
public static System.Collections.Generic.List<string> Lister() {
  var l = new System.Collections.Generic.List<string>();
  EnumWindows((h, x) => { if (IsWindowVisible(h)) { var s = new System.Text.StringBuilder(512); GetWindowText(h, s, 512); uint p; GetWindowThreadProcessId(h, out p); if (s.Length > 0) l.Add(h.ToInt64() + "|" + p + "|" + s.ToString()); } return true; }, IntPtr.Zero);
  return l; }
'@
    }
}

if ($MyInvocation.InvocationName -eq '.') { return }   # chargé par les tests : fonctions seulement

if ($Action -eq 'liste') {
    $ouverts = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle } | Group-Object ProcessName
    "Programmes ouverts (avec une fenêtre) : $($ouverts.Count)"
    foreach ($g in ($ouverts | Sort-Object Name)) {
        $p = $g.Group[0]; $d = Description-Processus $p
        $mo = [math]::Round((Get-Process -Name $g.Name -ErrorAction SilentlyContinue | Measure-Object WorkingSet64 -Sum).Sum / 1MB)
        "- $($g.Name)$(if ($d -and $d -ne $g.Name) { " ($d)" }) : « $($p.MainWindowTitle) », $mo Mo de mémoire"
    }
    exit 0
}

if ($Action -ne 'fermer' -or -not $Nom.Trim()) { "ÉCHEC : utilisation : fermer.ps1 liste | fermer.ps1 fermer <nom du programme> [-Forcer]"; exit 1 }

$trouves = Trouver-Programmes $Nom
# l'hôte n'a qu'UN titre principal : ses autres fenêtres (Calculatrice derrière Paramètres) sont lues une par une
$hoteP = @(Get-Process -Name ApplicationFrameHost -ErrorAction SilentlyContinue)
if ($hoteP.Count -and -not $trouves.ContainsKey('applicationframehost')) {
    Charger-Fenetres
    $mT = @([regex]::Matches($Nom.ToLower(), '[a-z0-9à-ÿ\-]{4,}') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^(programme|logiciel|application|appli|fenetre|fenêtre|ouvert|ouverte|windows)$' })
    $mT = @($mT + @($mT | ForEach-Object { if ($synonymesTitre.ContainsKey($_)) { $synonymesTitre[$_] } }) | Select-Object -Unique)
    $idsH = @($hoteP | ForEach-Object { [string]$_.Id })
    $vuH = @([OotaFen.W]::Lister() | Where-Object { $x = $_ -split '\|', 3; $idsH -contains $x[1] -and @($mT | Where-Object { $x[2].ToLower() -match "(?<![a-z0-9à-ÿ])$([regex]::Escape($_))" }).Count })
    if ($vuH.Count) { $trouves['applicationframehost'] = $hoteP }
}
# 29/11/2026 (mesure finale) : « lance le tableau de bord » puis « tu peux le fermer » -> TOUT Firefox fermé (avec les autres onglets
# de l'utilisateur). Le nom n'était que dans le TITRE d'une page du navigateur : c'est cette page qu'il veut fermer, pas le navigateur.
# Quand le nom ne désigne pas le navigateur lui-même, seul l'onglet dont le titre porte ce nom est fermé (Ctrl+W), et c'est vérifié.
$reNav = '^(firefox|chrome|msedge|brave|opera|vivaldi)$'
$motsNom = @([regex]::Matches($Nom.ToLower(), '[a-z0-9à-ÿ\-]{3,}') | ForEach-Object { $_.Value } | Where-Object { $_ -notmatch '^(les|mon|programme|logiciel|application|appli|fenetre|fenêtre|ouvert|ouverte|page|onglet|site)$' })
$nomEstNavigateur = $false
foreach ($m0 in $motsNom) { if ($m0 -match '^(navigateur|internet|edge)$' -or @('firefox', 'chrome', 'msedge', 'brave', 'opera', 'vivaldi' | Where-Object { Est-Proche $m0 $_ }).Count) { $nomEstNavigateur = $true } }
$navTrouves = @($trouves.Keys | Where-Object { $_ -match $reNav })
if ($navTrouves.Count -and -not $nomEstNavigateur -and $motsNom.Count) {
    Charger-Fenetres
    $pids = @{}; foreach ($k in $navTrouves) { foreach ($p in @($trouves[$k])) { $pids[[string]$p.Id] = $k } }
    $avecTitre = { @([OotaFen.W]::Lister() | ForEach-Object { $x = $_ -split '\|', 3; [pscustomobject]@{ h = [IntPtr][long]$x[0]; pid = $x[1]; titre = $x[2] } } | Where-Object { $t0 = $_.titre.ToLower(); $pids.ContainsKey($_.pid) -and @($motsNom | Where-Object { -not $t0.Contains($_) }).Count -eq 0 }) }
    $cibles = @(& $avecTitre)
    if ($cibles.Count) {
        if ($Simuler) { foreach ($c in $cibles) { "SIMULATION : je fermerais seulement l'onglet « $($c.titre) » ($($pids[$c.pid])), pas le navigateur. Rien n'a été fermé." }; exit 0 }
        foreach ($c in $cibles) {
            [OotaFen.W]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero); [OotaFen.W]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)   # Alt : Windows laisse alors passer la fenêtre au premier plan
            [void][OotaFen.W]::SetForegroundWindow($c.h); Start-Sleep -Milliseconds 350
            (New-Object -ComObject WScript.Shell).SendKeys('^w'); Start-Sleep -Milliseconds 900
        }
        $restent = @(& $avecTitre)
        if (-not $restent.Count) { "FERMÉ : l'onglet « $(@($cibles)[0].titre) » seulement, vérifié : il n'est plus ouvert ; le navigateur et tes autres onglets restent ouverts."; exit 0 }
        "PAS FERMÉ : l'onglet « $(@($restent)[0].titre) » est encore ouvert (je n'ai pas pu passer sa fenêtre au premier plan). Je n'ai pas fermé le navigateur entier pour ne pas fermer tes autres onglets : ferme cet onglet d'un clic sur sa croix."; exit 0
    }
}
if (-not $trouves.Count) { "RIEN À FERMER : aucun programme ouvert ne correspond à « $Nom ». Pour voir ce qui est ouvert : fermer.ps1 liste"; exit 0 }
$refuses = @($trouves.Keys | Where-Object { $_ -match $vitaux })
foreach ($r in $refuses) { "REFUS : « $r » est un programme dont Windows ou oOTA ont besoin : je ne le ferme pas." ; $trouves.Remove($r) }
if (-not $trouves.Count) { exit 0 }   # refus = réponse, pas un échec (sinon Goose essaierait autrement)
# 17/11 (essai de Claude) : « le navigateur » a fermé Chrome (ouvert) ET Edge (qui tournait en fond, sans fenêtre). Règles :
# - si des programmes trouvés ont une fenêtre, on ne touche qu'à eux (ceux en fond ne sont pas ce que l'utilisateur voit) ;
# - plusieurs programmes différents avec une fenêtre : on demande lequel, on n'en ferme aucun.
$trouves = Garder-Visibles $trouves
$hotes = @($trouves.Keys | Where-Object { $_ -match $hotesFenetres })
if ($hotes.Count) {
    Charger-Fenetres
    $motsTitre = @($motsNom + @($motsNom | ForEach-Object { if ($synonymesTitre.ContainsKey($_)) { $synonymesTitre[$_] } }) | Select-Object -Unique)
    $pidsH = @{}; foreach ($k in $hotes) { foreach ($p in @($trouves[$k])) { $pidsH[[string]$p.Id] = $k }; $trouves.Remove($k) }
    $fenH = { @([OotaFen.W]::Lister() | ForEach-Object { $x = $_ -split '\|', 3; [pscustomobject]@{ h = [IntPtr][long]$x[0]; pid = $x[1]; titre = $x[2] } } | Where-Object { $t0 = $_.titre.ToLower(); $pidsH.ContainsKey($_.pid) -and @($motsTitre | Where-Object { $t0 -match "(?<![a-z0-9à-ÿ])$([regex]::Escape($_))" }).Count }) }
    $ciblesH = @(& $fenH)
    if ($ciblesH.Count -gt 1 -and @($ciblesH.titre | Select-Object -Unique).Count -gt 1) { "À PRÉCISER : « $Nom » correspond à plusieurs fenêtres : $(@($ciblesH.titre | Select-Object -Unique) -join ', '). Je n'ai rien fermé : dis laquelle."; exit 2 }
    if ($ciblesH.Count) {
        if ($Simuler) { "SIMULATION : je fermerais seulement la fenêtre « $(@($ciblesH)[0].titre) » (pas $($hotes -join ', '), qui héberge d'autres applis). Rien n'a été fermé."; exit 0 }
        foreach ($c in $ciblesH) { [void][OotaFen.W]::PostMessage($c.h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) }   # WM_CLOSE : comme la croix
        $fin = (Get-Date).AddSeconds($Attente)
        while ((Get-Date) -lt $fin -and @(& $fenH).Count) { Start-Sleep -Milliseconds 400 }
        if (-not @(& $fenH).Count) { "FERMÉ : la fenêtre « $(@($ciblesH)[0].titre) », vérifié : elle n'est plus ouverte (les autres applis restent ouvertes)." }
        else { "PAS FERMÉ : la fenêtre « $(@($ciblesH)[0].titre) » est encore ouverte. Elle attend peut-être une réponse : ferme-la d'un clic sur sa croix." }
        if (-not $trouves.Count) { exit 0 }
    }
    if (-not $trouves.Count) { "RIEN À FERMER : aucune fenêtre ouverte ne correspond à « $Nom »."; exit 0 }
}
if ($trouves.Count -gt 1) { "À PRÉCISER : « $Nom » correspond à $($trouves.Count) programmes ouverts : $(@($trouves.Keys | Sort-Object) -join ', '). Je n'ai rien fermé : demande lequel fermer, puis relance avec son nom."; exit 2 }

if ($Simuler) { foreach ($n in @($trouves.Keys)) { "SIMULATION : je fermerais $n ($(@($trouves[$n]).Count) processus). Rien n'a été fermé." }; exit 0 }
foreach ($n in @($trouves.Keys)) {
    $avant = @(Get-Process -Name $n -ErrorAction SilentlyContinue).Count
    if ($Forcer) { Get-Process -Name $n -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
    else {
        $fenetres = @(Get-Process -Name $n -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 })
        if ($fenetres.Count) { foreach ($p in $fenetres) { [void]$p.CloseMainWindow() } }
        else { Get-Process -Name $n -ErrorAction SilentlyContinue | Stop-Process -ErrorAction SilentlyContinue }   # sans fenêtre : rien à enregistrer
    }
    $fin = (Get-Date).AddSeconds($Attente)
    while ((Get-Date) -lt $fin -and @(Get-Process -Name $n -ErrorAction SilentlyContinue).Count) { Start-Sleep -Milliseconds 400 }
    $reste = @(Get-Process -Name $n -ErrorAction SilentlyContinue)
    if (-not $reste.Count) { "FERMÉ : $n ($avant processus), vérifié : plus aucun ne tourne." }
    elseif ($Forcer) { "ÉCHEC : $n tourne encore ($($reste.Count) processus) même après fermeture forcée (il faut peut-être les droits administrateur)." }
    else { "PAS FERMÉ : $n est encore ouvert ($($reste.Count) processus). Il attend peut-être une réponse (« Enregistrer ? ») dans sa fenêtre. Fermer de force fait perdre le travail non enregistré : seulement si l'utilisateur le demande (-Forcer)." }
}
