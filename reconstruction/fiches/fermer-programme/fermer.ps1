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
    'bloc' = 'notepad'; 'notes' = 'notepad'; 'calculatrice' = 'calculatorapp|calc'; 'teams' = 'ms-teams|teams'
    'musique' = 'spotify|vlc|music'; 'video' = 'vlc|mpc-hc.*|movies'; 'jeu' = 'steam|epicgameslauncher'
}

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
if (-not $trouves.Count) { "RIEN À FERMER : aucun programme ouvert ne correspond à « $Nom ». Pour voir ce qui est ouvert : fermer.ps1 liste"; exit 0 }
$refuses = @($trouves.Keys | Where-Object { $_ -match $vitaux })
foreach ($r in $refuses) { "REFUS : « $r » est un programme dont Windows ou oOTA ont besoin : je ne le ferme pas." ; $trouves.Remove($r) }
if (-not $trouves.Count) { exit 0 }   # refus = réponse, pas un échec (sinon Goose essaierait autrement)
# 17/11 (essai de Claude) : « le navigateur » a fermé Chrome (ouvert) ET Edge (qui tournait en fond, sans fenêtre). Règles :
# - si des programmes trouvés ont une fenêtre, on ne touche qu'à eux (ceux en fond ne sont pas ce que l'utilisateur voit) ;
# - plusieurs programmes différents avec une fenêtre : on demande lequel, on n'en ferme aucun.
$trouves = Garder-Visibles $trouves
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
