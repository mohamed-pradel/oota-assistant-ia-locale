# Tester oOTA EXACTEMENT comme l'utilisateur (20/11/2026, sa demande : « quand tu testes oOTA, tu ouvres la même que moi ? J'ai l'impression
# qu'on n'a pas souvent les mêmes résultats »). Le mode -Question des bancs part d'une conversation vide et saute des étapes ; ici :
#   - même lancement que son raccourci oOTA.lnk : Windows Terminal + assistant.ps1 en conversation (pas -Question) ;
#   - la mémoire de SA conversation (copie de memoire_conversation.json : la sienne n'est jamais modifiée) ;
#   - les demandes sont tapées dans la fenêtre (écrites dans son clavier, sans lui voler la souris ni le clavier) ;
#   - à la fin : capture de la fenêtre (PNG, avec les couleurs et les icônes) et texte de tout ce qui s'est affiché.
# Usage 1, liste fixée d'avance :
#   outils\essai-comme-utilisateur.ps1 -Demandes 'salut ça va ?', 'ouvre le bloc-notes' [-Attente 240] [-Vide] [-Garder]
#   -Vide    : conversation vide (au lieu de la copie de la sienne)
#   -Garder  : laisse la fenêtre ouverte à la fin
# Usage 2, tour par tour (21/11/2026 : pour une vraie conversation où l'on lit chaque réponse avant de choisir la phrase suivante) :
#   outils\essai-comme-utilisateur.ps1 -Ouvrir [-Vide]        lance la fenêtre, la laisse ouverte, note l'état dans %TEMP%\oota-essai-etat.json
#   outils\essai-comme-utilisateur.ps1 -Dire 'phrase' [-Attente 300]
#        tape la phrase, attend que l'invite « Toi » revienne, affiche seulement le NOUVEAU texte et la durée (+ capture-<n>.png).
#        Une fenêtre « oOTA demande ta permission » qui s'ouvre pendant le tour est signalée et refusée (bouton Non).
#   outils\essai-comme-utilisateur.ps1 -Echap                 appuie sur Échap dans la fenêtre (arrête le travail en cours)
#   outils\essai-comme-utilisateur.ps1 -Capture               une capture de la fenêtre, sans rien taper (pendant qu'oOTA travaille)
#   outils\essai-comme-utilisateur.ps1 -Fermer                tape « quitter », ferme la fenêtre, donne le dossier des captures et du texte
#   ($env:OOTA_ESSAI_ETAT change l'emplacement du fichier d'état : sert aux tests)
# Résultat : dossier %TEMP%\oota-essai-<heure>\ (capture-1.png…, sortie.txt) ; le chemin est affiché à la fin.
[CmdletBinding(DefaultParameterSetName = 'Liste')]
param(
    [Parameter(ParameterSetName = 'Liste')][string[]]$Demandes,
    [Parameter(ParameterSetName = 'Liste')][Parameter(ParameterSetName = 'Dire')][int]$Attente = 0,
    [Parameter(ParameterSetName = 'Liste')][Parameter(ParameterSetName = 'Ouvrir')][switch]$Vide,
    [Parameter(ParameterSetName = 'Liste')][switch]$Garder,
    [Parameter(ParameterSetName = 'Ouvrir', Mandatory = $true)][switch]$Ouvrir,
    [Parameter(ParameterSetName = 'Dire', Mandatory = $true)][string]$Dire,
    [Parameter(ParameterSetName = 'Echap', Mandatory = $true)][switch]$Echap,
    [Parameter(ParameterSetName = 'Touches', Mandatory = $true)][string]$Touches,   # 21/11 : taper SANS Entrée ({TAB} {HAUT} {BAS} {ENTREE} {ECHAP} {F1}), puis capture
    [Parameter(ParameterSetName = 'Fermer', Mandatory = $true)][switch]$Fermer,
    [Parameter(ParameterSetName = 'Capture', Mandatory = $true)][switch]$Capture   # 02/12 : une capture sans rien taper (pendant qu'oOTA travaille)
)
$ErrorActionPreference = 'Stop'
$racine = Split-Path -Parent $PSScriptRoot
$fichierEtat = if ($env:OOTA_ESSAI_ETAT) { $env:OOTA_ESSAI_ETAT } else { Join-Path $env:TEMP 'oota-essai-etat.json' }
# l'invite s'écrit en morceaux : « Toi », l'aide (F3, F2, F4), puis « : » (chaque Write-Host = une ligne du journal)
$reInvite = '(?s)\bToi\b[^\n]*\r?\n([^\n]*\r?\n)?\s*:\s*$|Toi\s*:\s*$'

# ---- fonctions sans fenêtre (testées dans tests\outils.Tests.ps1)
# le journal est ouvert en écriture par oOTA : lecture en mode partagé
function Lire-Journal([string]$f) { try { $s = New-Object IO.FileStream $f, 'Open', 'Read', 'ReadWrite'; $r = New-Object IO.StreamReader $s; $t = $r.ReadToEnd(); $r.Close(); $t } catch { '' } }
function Texte-Nouveau([string]$tout, [int]$depuis) { if ($depuis -lt 0) { $depuis = 0 }; if ($tout.Length -le $depuis) { '' } else { $tout.Substring($depuis) } }
# le tour est fini quand, APRÈS ce qui a été tapé (qui s'affiche d'abord), l'invite « Toi … : » revient en dernière ligne
function Tour-Fini([string]$nouveau) { ($nouveau -match "\n") -and ($nouveau -match $reInvite) }
# texte du tour à montrer : sans les icônes Sixel et codes du terminal, sans l'écho de la phrase tapée (une lettre par ligne
# dans le journal : chaque touche est un Write-Host), sans l'invite finale ni les lignes vides répétées
function Nettoyer-Tour([string]$nouveau) {
    $e = [char]27
    $t = $nouveau -replace ("(?s)$e" + 'P.*?' + "$e\\"), '' -replace "$e\[[0-9;?]*[ -/]*[@-~]", '' -replace "$e[78=>]", ''
    $t = $t -replace "(?s)\r?\n\s*Toi\b[^\n]*(\r?\n[^\n]*)?\r?\n?\s*:\s*$", '' -replace "(?s)\r?\n\s*Toi\s*:\s*$", ''
    # 23/11/2026 : « PS>Erreur de terminaison (Invoke-RestMethod) : … » n'est PAS à l'écran de l'utilisateur : Start-Transcript note aussi les
    # erreurs rattrapées par oOTA (try/catch). Elles faisaient croire à un affichage cassé ; elles restent dans sortie.txt.
    # 09/12/2026 : une erreur qui cite un JSON s'étale sur plusieurs lignes (« {», « "faits": … ») : ses lignes de JSON partent avec elle
    $t = $t -replace "(?m)^(PS>|>>\s*)(Erreur de terminaison|TerminatingError)\b[^\n]*\r?\n?(^[ \t]*([{}\[\]]|""[^""\r\n]+""\s*:)[^\n]*\r?\n?)*", ''
    $l = @($t -split "\r?\n"); $i = 0
    while ($i -lt $l.Count -and $l[$i].Trim().Length -le 1) { $i++ }
    $t = if ($i -lt $l.Count) { $l[$i..($l.Count - 1)] -join "`r`n" } else { '' }
    ($t -replace "(\r?\n\s*){3,}", "`r`n`r`n").Trim()
}
function Lire-Etat {
    if (-not (Test-Path $fichierEtat)) { throw "aucune fenêtre d'essai ouverte : lance d'abord  outils\essai-comme-utilisateur.ps1 -Ouvrir" }
    Get-Content $fichierEtat -Raw -Encoding UTF8 | ConvertFrom-Json
}
function Ecrire-Etat($e) { $e | ConvertTo-Json | Set-Content $fichierEtat -Encoding UTF8 }
if ($MyInvocation.InvocationName -eq '.') { return }   # chargé par les tests : seulement les fonctions

# ---- fenêtres et clavier
Add-Type -AssemblyName System.Drawing
if (-not ('OotaEssai.Fenetres2' -as [type])) {
    Add-Type -Namespace OotaEssai -Name Fenetres2 -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr p);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, System.IntPtr p);
[DllImport("user32.dll")] public static extern bool EnumChildWindows(System.IntPtr parent, EnumProc f, System.IntPtr p);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindow(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool GetWindowRect(System.IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool PrintWindow(System.IntPtr h, System.IntPtr dc, uint f);
[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool SetWindowPos(System.IntPtr h, System.IntPtr a, int x, int y, int cx, int cy, uint f);
public struct RECT { public int L, T, R, B; }
'@
}
$F = [OotaEssai.Fenetres2]
function Fenetres-Terminal {
    $l = New-Object Collections.ArrayList
    $F::EnumWindows({ param($h, $p) $c = New-Object Text.StringBuilder 64; [void]$F::GetClassName($h, $c, 64); if ($c.ToString() -eq 'CASCADIA_HOSTING_WINDOW_CLASS') { [void]$l.Add([int64]$h) }; $true }, [IntPtr]::Zero) | Out-Null
    , $l
}
function Titre([IntPtr]$h) { $s = New-Object Text.StringBuilder 512; [void]$F::GetWindowText($h, $s, 512); $s.ToString() }
# fenêtres « oOTA demande ta permission » (MessageBox de outils\corbeille.ps1) : texte + bouton Non
function Fenetres-Permission {
    $l = New-Object Collections.ArrayList
    $F::EnumWindows({ param($h, $p) if ($F::IsWindowVisible($h) -and (Titre $h) -like 'oOTA demande ta permission*') { [void]$l.Add([int64]$h) }; $true }, [IntPtr]::Zero) | Out-Null
    , $l
}
function Refuser-Permission([int64]$h) {
    $textes = New-Object Collections.ArrayList; $non = 0
    $F::EnumChildWindows([IntPtr]$h, { param($c, $p) $t = Titre $c; if ($t -match '^&?(Non|No)$') { $script:nonBouton = [int64]$c } elseif ($t) { [void]$textes.Add($t) }; $true }, [IntPtr]::Zero) | Out-Null
    $non = $script:nonBouton; $script:nonBouton = 0
    if ($non) { [void]$F::PostMessage([IntPtr]$non, 0xF5, [IntPtr]::Zero, [IntPtr]::Zero) }   # BM_CLICK
    [pscustomobject]@{ Titre = (Titre ([IntPtr]$h)); Texte = ($textes -join ' | '); Refuse = [bool]$non }
}
# 21/11/2026 : le paramètre s'appelait $f : pour PowerShell c'est la MÊME variable que $F (la classe des fenêtres), cachée dans la
# fonction -> « String ne contient pas GetWindowRect », erreur avalée par try {} en mode tour par tour : aucune capture n'était prise.
function Capturer([int64]$h, [string]$fichierImage) {
    Start-Sleep -Milliseconds 600   # (la fenêtre est hors de l'écran : PrintWindow la dessine quand même)
    $r = New-Object OotaEssai.Fenetres2+RECT; [void][OotaEssai.Fenetres2]::GetWindowRect([IntPtr]$h, [ref]$r)
    $b = New-Object Drawing.Bitmap ([math]::Max(1, $r.R - $r.L)), ([math]::Max(1, $r.B - $r.T)); $g = [Drawing.Graphics]::FromImage($b)
    $dc = $g.GetHdc(); [void][OotaEssai.Fenetres2]::PrintWindow([IntPtr]$h, $dc, 2); $g.ReleaseHdc($dc); $b.Save($fichierImage); $g.Dispose(); $b.Dispose()
}
# écrire dans le clavier de la fenêtre : un petit programme à part s'attache à sa console (code de touche 13 = Entrée, 27 = Échap)
$codeTapeur = @'
param([int]$Proc, [string]$Texte, [switch]$Echap, [switch]$SansEntree)
Add-Type -Namespace OotaEssai -Name Clavier -MemberDefinition @"
[DllImport("kernel32.dll")] public static extern bool FreeConsole();
[DllImport("kernel32.dll")] public static extern bool AttachConsole(int pid);
[DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern System.IntPtr CreateFileW(string n, uint a, uint s, System.IntPtr sec, uint c, uint f, System.IntPtr t);
[DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool WriteConsoleInputW(System.IntPtr h, INPUT_RECORD[] r, uint n, out uint e);
[StructLayout(LayoutKind.Explicit, CharSet=CharSet.Unicode)] public struct INPUT_RECORD { [FieldOffset(0)] public ushort EventType; [FieldOffset(4)] public int bKeyDown; [FieldOffset(8)] public ushort wRepeatCount; [FieldOffset(10)] public ushort wVirtualKeyCode; [FieldOffset(12)] public ushort wVirtualScanCode; [FieldOffset(14)] public char UnicodeChar; [FieldOffset(16)] public uint dwControlKeyState; }
"@
[void][OotaEssai.Clavier]::FreeConsole()
if (-not [OotaEssai.Clavier]::AttachConsole($Proc)) { exit 2 }
$hIn = [OotaEssai.Clavier]::CreateFileW('CONIN$', [uint32]3221225472, 3, [IntPtr]::Zero, 3, 0, [IntPtr]::Zero)
$evts = New-Object System.Collections.ArrayList
# (21/11/2026) -SansEntree : les touches spéciales s'écrivent {TAB} {HAUT} {BAS} {ENTREE} {ECHAP} {F1} {EFFACER} {GAUCHE} {DROITE} {DEBUT} {FIN} {SUPPR} {CTRLEFFACER} {CTRLL} {ALTV} ; rien n'est validé à la fin
$speciales = @{ TAB = @(9, [char]9); HAUT = @(38, [char]0); BAS = @(40, [char]0); ENTREE = @(13, [char]13); ECHAP = @(27, [char]27); F1 = @(112, [char]0); EFFACER = @(8, [char]8); CTRLC = @(67, [char]3); GAUCHE = @(37, [char]0); DROITE = @(39, [char]0); DEBUT = @(36, [char]0); FIN = @(35, [char]0); SUPPR = @(46, [char]0); CTRLEFFACER = @(8, [char]127, 8); CTRLL = @(76, [char]12, 8); ALTV = @(86, [char]'v', 2) }   # 01/12 : flèches, Début, Fin, Suppr, Ctrl+Effacer (3e nombre = touches Ctrl)
$touches = New-Object System.Collections.ArrayList
if ($Echap) { [void]$touches.Add(@(27, [char]27)) }
else {
    foreach ($m in [regex]::Matches($Texte, '\{(TAB|HAUT|BAS|ENTREE|ECHAP|F1|EFFACER|CTRLC|GAUCHE|DROITE|DEBUT|FIN|SUPPR|CTRLEFFACER|CTRLL|ALTV)\}|[\s\S]')) { if ($m.Groups[1].Success) { [void]$touches.Add($speciales[$m.Groups[1].Value]) } else { $c = [char]$m.Value; [void]$touches.Add(@($(if ($c -eq "`r") { 13 } else { 0 }), $c)) } }
    if (-not $SansEntree) { [void]$touches.Add(@(13, [char]13)) }
}
foreach ($t in $touches) {
    foreach ($bas in 1, 0) { $r = New-Object OotaEssai.Clavier+INPUT_RECORD; $r.EventType = 1; $r.bKeyDown = $bas; $r.wRepeatCount = 1; $r.wVirtualKeyCode = [uint16]$t[0]; $r.UnicodeChar = [char]$t[1]; if ([int][char]$t[1] -eq 3) { $r.dwControlKeyState = 8 } elseif ($t.Count -gt 2) { $r.dwControlKeyState = [uint32]$t[2] }; [void]$evts.Add($r) }
}
$n = 0; [void][OotaEssai.Clavier]::WriteConsoleInputW($hIn, $evts.ToArray([OotaEssai.Clavier+INPUT_RECORD]), $evts.Count, [ref]$n)
'@
function Taper([string]$t, [switch]$Echap, [switch]$SansEntree) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$tapeur`"", '-Proc', $proc)
    $a += if ($Echap) { '-Echap' } else { @('-Texte', "`"$($t -replace '"', '\"')`"") }
    if ($SansEntree) { $a += '-SansEntree' }
    $p = Start-Process powershell -ArgumentList $a -WindowStyle Hidden -PassThru -Wait
    if ($p.ExitCode) { throw "impossible d'écrire dans la fenêtre d'oOTA (code $($p.ExitCode))" }
}
function Attendre-Invite([int]$max) {   # mode liste : l'invite « Toi: » en dernière ligne du journal
    $fin = (Get-Date).AddSeconds($max)
    while ((Get-Date) -lt $fin) {
        Start-Sleep 2
        if (Test-Path $journal) { if ((Lire-Journal $journal) -match $reInvite) { return $true } }
        if (-not (Get-Process -Id $proc -ErrorAction SilentlyContinue)) { return $false }
    }
    return $false
}
function Ouvrir-Fenetre {
    $script:dos = Join-Path $env:TEMP ("oota-essai-" + (Get-Date -Format 'yyyyMMdd_HHmmss')); New-Item -ItemType Directory -Force $dos | Out-Null
    $conv = Join-Path $dos 'conversation.json'
    if (-not $Vide -and (Test-Path "$racine\memoire_conversation.json")) { Copy-Item "$racine\memoire_conversation.json" $conv }
    $script:journal = Join-Path $dos 'sortie.txt'
    $script:tapeur = Join-Path $dos 'taper.ps1'; $codeTapeur | Set-Content $tapeur -Encoding UTF8
    # lancement comme le raccourci (variables : copie de la conversation, journal de la sortie)
    $avantF = Fenetres-Terminal
    $lanceur = Join-Path $dos 'lancer.ps1'
    @"
`$env:OOTA_CONVERSATION = '$($conv -replace "'", "''")'
`$env:OOTA_JOURNAL_SORTIE = '$($journal -replace "'", "''")'
`$env:OOTA_ESSAI = '1'
& '$((Join-Path $racine 'assistant.ps1') -replace "'", "''")'
"@ | Set-Content $lanceur -Encoding UTF8
    Start-Process wt.exe -ArgumentList '-w', 'new', 'powershell.exe', '-NoLogo', '-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$lanceur`""
    $script:h = 0; $script:proc = 0
    for ($i = 0; $i -lt 60 -and (-not $h -or -not $proc); $i++) {
        Start-Sleep -Milliseconds 500
        $script:h = @((Fenetres-Terminal) | Where-Object { $avantF -notcontains $_ })[0]
        $script:proc = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match [regex]::Escape($lanceur) } | ForEach-Object ProcessId)[0]
    }
    if (-not $h -or -not $proc) { throw "la fenêtre d'oOTA ne s'est pas ouverte" }
    # hors de l'écran (taille d'une fenêtre normale) : elle ne gêne pas l'utilisateur et personne ne tape dedans par erreur ; -Garder la ramène
    [void]$F::SetWindowPos([IntPtr]$h, [IntPtr]::Zero, -5000, 100, 1130, 640, 0x14)
    "fenêtre d'essai ouverte (processus $proc) ; résultats dans $dos"
}
function Fermer-Fenetre {
    if (Get-Process -Id $proc -ErrorAction SilentlyContinue) { try { Taper 'quitter' } catch {}; Start-Sleep 2 }
    if ($F::IsWindow([IntPtr]$h)) { [void]$F::PostMessage([IntPtr]$h, 0x10, [IntPtr]::Zero, [IntPtr]::Zero) }
}

# ==== mode tour par tour
if ($PSCmdlet.ParameterSetName -eq 'Ouvrir') {
    if (Test-Path $fichierEtat) {
        $e = Lire-Etat
        if (Get-Process -Id $e.proc -ErrorAction SilentlyContinue) { throw "une fenêtre d'essai est déjà ouverte (processus $($e.proc), $($e.dos)) : -Fermer d'abord" }
    }
    Ouvrir-Fenetre
    $pret = Attendre-Invite 90
    $t = Lire-Journal $journal
    Ecrire-Etat ([pscustomobject]@{ dos = $dos; journal = $journal; proc = $proc; h = [int64]$h; tapeur = $tapeur; lu = $t.Length; tour = 0; debut = (Get-Date).ToString('o') })
    if (-not $pret) {
        # 22/11 : diagnostic dit tout de suite (avant : « pas de sortie.txt », sans savoir pourquoi)
        $vivant = [bool](Get-Process -Id $proc -ErrorAction SilentlyContinue)
        $err = if (Test-Path "$journal.erreur") { (Get-Content "$journal.erreur" -Raw -Encoding UTF8).Trim() } else { '' }
        "oOTA n'a pas affiché « Toi » au démarrage (voir $journal) ; processus $proc $(if ($vivant) { 'vivant' } else { 'arrêté' }) ; sortie.txt $(if (Test-Path $journal) { 'présent' } else { 'ABSENT' })$(if ($err) { " ; erreur : $err" })"
    } else { "prête (« Toi » affiché)" }
    return
}
if ($PSCmdlet.ParameterSetName -in 'Dire', 'Echap', 'Fermer', 'Touches', 'Capture') {
    $e = Lire-Etat
    $dos = $e.dos; $journal = $e.journal; $proc = [int]$e.proc; $h = [int64]$e.h; $tapeur = $e.tapeur
    if ($PSCmdlet.ParameterSetName -eq 'Fermer') {
        Fermer-Fenetre; Remove-Item $fichierEtat -Force
        $duree = [int]((Get-Date) - [datetime]$e.debut).TotalMinutes
        "fermée après $($e.tour) tour(s), $duree min ; captures et sortie.txt dans $dos"
        return
    }
    if (-not (Get-Process -Id $proc -ErrorAction SilentlyContinue)) { throw "la fenêtre d'oOTA est fermée (processus $proc) : -Fermer puis -Ouvrir" }
    if ($Echap) { Taper -Echap; "Échap envoyé"; return }
    if ($Capture) { $image = Join-Path $dos "pendant-$(Get-Date -Format 'HHmmss').png"; Capturer $h $image; "capture : $image"; return }   # (rien n'est tapé)
    if ($PSCmdlet.ParameterSetName -eq 'Touches') {   # menu, suggestion : on regarde l'écran sans rien envoyer
        Taper $Touches -SansEntree; Start-Sleep -Milliseconds 900
        $e.tour = [int]$e.tour + 1; Ecrire-Etat $e
        $image = Join-Path $dos "touches-$($e.tour).png"; Capturer $h $image   # (pas $f : PowerShell confond $f et $F, la classe des fenêtres)
        "touches envoyées sans Entrée ; capture : $image"
        return
    }
    if ($Attente -le 0) { $Attente = 300 }
    $depuis = [int]$e.lu
    # 23/11/2026 (session de test) : après un tour « PAS FINI », la phrase suivante était tapée pendant qu'oOTA travaillait encore :
    # l'Entrée se perdait, puis chaque -Dire affichait la réponse du tour d'AVANT. On attend d'abord que l'invite « Toi » revienne,
    # on montre la fin du tour d'avant, et le nouveau tour ne compte que ce qui suit.
    $retard = ''
    if (-not ((Lire-Journal $journal) -match $reInvite)) {
        $tA = Get-Date
        while (((Get-Date) - $tA).TotalSeconds -lt $Attente -and -not ((Lire-Journal $journal) -match $reInvite)) {
            Start-Sleep 2
            if (-not (Get-Process -Id $proc -ErrorAction SilentlyContinue)) { break }
        }
        $avant = Lire-Journal $journal
        if (-not ($avant -match $reInvite)) { "le tour d'avant n'est toujours pas fini après $Attente s : rien n'a été tapé (attends encore, ou -Echap)"; return }
        $retard = "=== fin du tour d'avant (après $([int]((Get-Date) - $tA).TotalSeconds) s d'attente en plus) :`n$(Nettoyer-Tour (Texte-Nouveau $avant $depuis))`n"
        $depuis = $avant.Length
    }
    if ($retard) { $retard }
    $t0 = Get-Date
    Taper $Dire
    $fini = $false; $perms = @()
    while (((Get-Date) - $t0).TotalSeconds -lt $Attente) {
        Start-Sleep 2
        foreach ($p in (Fenetres-Permission)) { $perms += Refuser-Permission $p }
        if (Tour-Fini (Texte-Nouveau (Lire-Journal $journal) $depuis)) { $fini = $true; break }
        if (-not (Get-Process -Id $proc -ErrorAction SilentlyContinue)) { break }
    }
    $sec = [int]((Get-Date) - $t0).TotalSeconds
    $tout = Lire-Journal $journal
    $e.tour = [int]$e.tour + 1; $e.lu = $tout.Length; Ecrire-Etat $e
    try { Capturer $h (Join-Path $dos "capture-$($e.tour).png") } catch {}
    "=== tour $($e.tour) : $sec s$(if (-not $fini) { " (PAS FINI après $Attente s : -Dire continue d'attendre au tour suivant, ou -Echap)" })"
    foreach ($p in $perms) { "!!! FENÊTRE DE PERMISSION : $($p.Titre) : $($p.Texte) -> $(if ($p.Refuse) { 'refusée (Non)' } else { 'bouton Non introuvable : à fermer à la main' })" }
    Nettoyer-Tour (Texte-Nouveau $tout $depuis)
    return
}

# ==== mode liste (usage d'origine)
if (-not $Demandes) { throw "indique -Demandes 'phrase 1', 'phrase 2' (ou -Ouvrir / -Dire / -Fermer pour le tour par tour)" }
if ($Attente -le 0) { $Attente = 240 }
Ouvrir-Fenetre
if (-not (Attendre-Invite 90)) { "oOTA n'a pas affiché « Toi: » au démarrage (voir $journal)" }
$n = 0
foreach ($d in $Demandes) {
    $n++; "[$n] $d"
    Taper $d
    Start-Sleep 3
    $ok = Attendre-Invite $Attente
    Capturer $h (Join-Path $dos "capture-$n.png")
    if (-not $ok) { "    (pas fini après $Attente s : capture prise quand même)" }
}
if (-not $Garder) { Taper 'quitter'; Start-Sleep 2; [void]$F::PostMessage([IntPtr]$h, 0x10, [IntPtr]::Zero, [IntPtr]::Zero) }
else { [void]$F::SetWindowPos([IntPtr]$h, [IntPtr]::Zero, 120, 120, 1130, 640, 0x14) }
"fini : captures et sortie.txt dans $dos"
