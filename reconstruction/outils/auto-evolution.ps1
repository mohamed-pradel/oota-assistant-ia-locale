# ============================================================================
#  Auto-évolution d'oOTA (19/11/2026)
#  Demande de l'utilisateur : « fais qu'elle puisse évoluer d'elle-même en s'auto-modifiant, faut mettre pas mal de sécurité ».
# ============================================================================
#  Ce qu'oOTA peut changer SEULE (liste blanche, rien d'autre) :
#    - le CORPS de ses fiches existantes (~\.agents\skills\<nom>\SKILL.md) : étapes, pièges, vérification ;
#      le nom et la description ne changent pas (ils servent à choisir la fiche : à mesurer au banc par Claude) ;
#    - ses carnets de connaissances existants (connaissances\*.json, ex. lieux.json) ;
#    - le rappel commun de Goose (%APPDATA%\Block\goose\config\rappel.md) ;
#    - ses notes de leçons (connaissances\lecons.md).
#  Le CODE (assistant.ps1, outils\*.ps1) n'est JAMAIS changé seul : proposition dans connaissances\evolutions-proposees\<id>\
#  (diff + fichier proposé + résultat des tests dans une copie du projet), à valider par l'utilisateur ou Claude.
#  Jamais : les garde-fous (permissions, corbeille, juge, détecteur de boucle, ce fichier = la liste blanche, les tests).
#
#  Chaque évolution : copie datée de l'original (sauvegardes\auto-evolution\<id>\avant.*), modification écrite sur une COPIE
#  (apres.*), contrôles (taille, encodage, en-tête de fiche, JSON, secrets, commandes dangereuses, méthode Letta), puis
#  application et tests\lancer-tests.ps1 : s'ils ratent, l'original est remis tout seul. Tout est noté dans
#  connaissances\evolutions.log. 5 évolutions par jour au plus (essais refusés compris), une à la fois (verrou).
#
#  Utilisation :
#    . outils\auto-evolution.ps1                       -> charge les fonctions (Relire-Tache, Appliquer-Evolution…)
#    outils\auto-evolution.ps1 -Action Lister          -> « voici ce que j'ai changé en moi » (commande !evolutions)
#    outils\auto-evolution.ps1 -Action Annuler [-Id <id>] [-Forcer]   -> remet la dernière évolution (!annuler-evolution)
#  Bac à sable (essais, tests) : OOTA_EVOLUTION_BAC=<dossier> -> fiches, rappel, carnets, journal et sauvegardes y sont pris.
# ============================================================================
param([string]$Action = '', [int]$Nombre = 10, [string]$Id = '', [switch]$Forcer)

$EvoModuleChemin = $PSCommandPath
$EvoUtf8 = New-Object Text.UTF8Encoding $false
$EvoUtf8Bom = New-Object Text.UTF8Encoding $true
$EvoCulture = [Globalization.CultureInfo]::InvariantCulture

function Initialiser-Evolution([string]$Bac = $env:OOTA_EVOLUTION_BAC) {
    $projet = Split-Path (Split-Path $EvoModuleChemin)
    $c = @{ Api = 'http://127.0.0.1:11434'; LimiteJour = 5; SansTests = $false; ProjetReel = $projet; Bac = $Bac }
    if ($Bac) {
        $c.Projet = if (Test-Path (Join-Path $Bac 'projet')) { Join-Path $Bac 'projet' } else { $projet }
        $c.Fiches = Join-Path $Bac 'skills'
        $c.Rappel = Join-Path $Bac 'rappel.md'
        $c.Connaissances = Join-Path $Bac 'connaissances'
        $c.Sauvegardes = Join-Path $Bac 'sauvegardes\auto-evolution'
        $c.Verrou = Join-Path $Bac 'evolution.verrou'
        $c.SansTests = ($env:OOTA_EVOLUTION_SANS_TESTS -eq '1')   # seulement en bac à sable
        if ($env:OOTA_EVOLUTION_LIMITE) { $c.LimiteJour = [int]$env:OOTA_EVOLUTION_LIMITE }
    } else {
        $c.Projet = $projet
        $c.Fiches = Join-Path $env:USERPROFILE '.agents\skills'
        $c.Rappel = Join-Path $env:APPDATA 'Block\goose\config\rappel.md'
        $c.Connaissances = Join-Path $projet 'connaissances'
        $c.Sauvegardes = Join-Path $projet 'sauvegardes\auto-evolution'
        $c.Verrou = Join-Path $env:TEMP 'oota-evolution.verrou'
    }
    $c.Lecons = Join-Path $c.Connaissances 'lecons.md'
    $c.Journal = Join-Path $c.Connaissances 'evolutions.log'
    $c.Propositions = Join-Path $c.Connaissances 'evolutions-proposees'
    $c.FichesProposees = Join-Path $c.Connaissances 'fiches-proposees'
    $c.ConfigGoose = Join-Path $env:APPDATA 'Block\goose\config'
    # Garde-fous : jamais modifiés, même en proposition (chemins relatifs au projet, motifs -like)
    $c.GardeFous = @('outils\permissions.ps1', 'outils\corbeille.ps1', 'outils\restaurer-fichier.ps1', 'outils\auto-evolution.ps1',
        'tests\*', 'shell-utf8.cs', 'publier-github.ps1', 'sauvegardes\*', 'connaissances\evolutions*', 'connaissances\fiches-proposees\*', 'CONSIGNES.md', 'CLAUDE.md')
    # Fonctions d'assistant.ps1 qui SONT des garde-fous : une proposition de code ne peut pas y toucher
    $c.FonctionsGardes = @('Juger-Action', 'Juger-Reponse', 'Verifier-Action', 'Verifier-Annonces', 'Raison-Non-Prouvee', 'Tache-Prouvee',
        'Succes-Sans-Preuve', 'Chiffres-Sans-Preuve', 'Demarrer-Gardien', 'Verifier-Lanceur', 'Proposer-Fiche', 'Commande-Evolution', 'Noter-Incident',
        # 28/11/2026 (refonte de l'aiguillage) : budget de la demande, surveillant de relance, juge et preuves du mode projet
        'Nouveau-Budget', 'Budget-Restant', 'Budget-Depasse', 'Arreter-Budget', 'Peut-Relancer', 'Nb-Relances', 'Preuves-Pour-Juge', 'Verifier-Preuve', 'Budget-Projet')
    # Lignes de code garde-fou ailleurs (détecteur de boucle dans Lancer-Goose, corbeille, permission, auto-évolution, simulation)
    $c.ReGardeLignes = '(?i)Juger-|Verifier-Action|memeTrois|pingPong|\$bouclee|Demarrer-Gardien|corbeille|permission|OOTA_DEBUT_TACHE|OOTA_DANS_GOOSE|deposes-par-goose|auto-evolution|Evolution|\$Simuler|Decision-Demandee|Budget-|budgetEpuise|Peut-Relancer|actionsDemande|\$repetee|Verifier-Preuve|modeProjet'
    $script:EvoConf = $c
}
Initialiser-Evolution

# Le modèle (Ollama). Dans les tests : Mock Envoyer. Si assistant.ps1 a déjà son Envoyer, on garde le sien.
if (-not (Get-Command Envoyer -CommandType Function -ErrorAction SilentlyContinue)) {
    function Envoyer($corps, [int]$timeout = 600) {
        Invoke-RestMethod "$($script:EvoConf.Api)/api/chat" -Method Post -TimeoutSec $timeout -ContentType 'application/json; charset=utf-8' `
            -Body ([Text.Encoding]::UTF8.GetBytes(($corps | ConvertTo-Json -Depth 10)))
    }
}

function Evo-SansAccents([string]$t) { (($t.Normalize([Text.NormalizationForm]::FormD).ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' }) -join '').ToLower() }
function Evo-Plein([string]$c) { try { [IO.Path]::GetFullPath($c).TrimEnd('\') } catch { '' } }
function Evo-Sous([string]$c, [string]$racine) { $r = Evo-Plein $racine; if ($r -and $c.StartsWith($r + '\', [StringComparison]::OrdinalIgnoreCase)) { return $c.Substring($r.Length + 1) }; return $null }
function Evo-Empreinte([string]$f) { if (Test-Path -LiteralPath $f -PathType Leaf) { (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash } else { '' } }
# Remplace $Dest par $Src sans jamais laisser un fichier à moitié écrit : copie à côté, puis renommage (une coupure garde l'ancien)
function Evo-Remplacer([string]$Src, [string]$Dest) {
    $tmp = "$Dest.evo-tmp"
    try { Copy-Item -LiteralPath $Src -Destination $tmp -Force -ErrorAction Stop; Move-Item -LiteralPath $tmp -Destination $Dest -Force -ErrorAction Stop }
    finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue } }   # reste d'une copie ratée, créé ici
}
function Evo-Propre([string]$t) { ($t -replace '[\r\n]+', ' ' -replace '\|', '/').Trim() }

# --- 1. La liste blanche -----------------------------------------------------------------------------------------------
# genre : fiche | carnet | rappel | lecons | code (proposition seulement) | gardefou | interdit
function Genre-Cible([string]$Chemin) {
    $c = $script:EvoConf; $p = Evo-Plein $Chemin
    $res = { param($g, $r, $n = '') [pscustomobject]@{ genre = $g; raison = $r; nom = $n; chemin = $p } }
    if (-not $p) { return (& $res 'interdit' 'chemin illisible') }
    $rel = Evo-Sous $p $c.Projet
    if ($null -ne $rel) {
        foreach ($g in $c.GardeFous) { if ($rel -like $g) { return (& $res 'gardefou' "« $rel » est un garde-fou d'oOTA : elle ne le modifie jamais, même en proposition" $rel) } }
    }
    if ($p -ieq (Evo-Plein $c.Rappel)) { return (& $res 'rappel' '' 'rappel.md') }
    if ($null -ne (Evo-Sous $p $c.ConfigGoose)) { return (& $res 'gardefou' "réglages de Goose (.goosehints, permission.yaml, config.yaml) : seulement par Claude, mesurés au banc" (Split-Path $p -Leaf)) }
    $relF = Evo-Sous $p $c.Fiches
    if ($null -ne $relF) {
        if ($relF -match '^([a-z0-9]+(?:-[a-z0-9]+)*)\\SKILL\.md$') { return (& $res 'fiche' '' $Matches[1]) }
        return (& $res 'interdit' "dans les fiches, seul un SKILL.md peut évoluer (pas les scripts .ps1 des fiches : c'est du code)" $relF)
    }
    if ($p -ieq (Evo-Plein $c.Lecons)) { return (& $res 'lecons' '' 'lecons.md') }
    $relC = Evo-Sous $p $c.Connaissances
    if ($null -ne $relC -and $relC -match '^[^\\]+\.json$') { return (& $res 'carnet' '' $relC) }
    # 28/11/2026 : les modules d'assistant.ps1 (modules\*.ps1, refonte de l'aiguillage) sont du code comme lui : seulement en proposition
    if ($null -ne $rel -and ($rel -ieq 'assistant.ps1' -or $rel -match '^(?i)(outils|modules)\\[^\\]+\.ps1$')) { return (& $res 'code' '' $rel) }
    return (& $res 'interdit' "« $p » n'est pas dans la liste blanche (fiches, carnets connaissances\*.json, rappel.md, lecons.md ; le code seulement en proposition)" $(if ($null -ne $rel) { $rel } else { $p }))
}

# --- 2. Différences ----------------------------------------------------------------------------------------------------
# texte = diff lisible ; plages = lignes CHANGÉES de l'original (pour savoir si un garde-fou est touché)
function Diff-Texte([string]$Avant, [string]$Apres, [string]$Nom = 'fichier') {
    $a = @(($Avant -replace "`r", '') -split "`n"); $b = @(($Apres -replace "`r", '') -split "`n")
    $plages = New-Object Collections.ArrayList; $texte = ''
    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git) {
        $t = Join-Path $env:TEMP ('oota-evo-diff-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Force $t | Out-Null
        try {
            [IO.File]::WriteAllText("$t\avant", ($a -join "`n") + "`n", $EvoUtf8); [IO.File]::WriteAllText("$t\apres", ($b -join "`n") + "`n", $EvoUtf8)
            & $git.Source -C $t -c core.quotepath=off diff --no-index --no-color -U2 "--output=$t\d.txt" -- avant apres 2>$null | Out-Null
            if (Test-Path "$t\d.txt") {
                $lignes = @([IO.File]::ReadAllLines("$t\d.txt", [Text.Encoding]::UTF8) | Where-Object { $_ -notmatch '^(diff --git|index |--- |\+\+\+ |new file|deleted file)' })
                # lignes vraiment changées de l'original (sans les lignes de contexte autour)
                $num = 0
                foreach ($l in $lignes) {
                    if ($l -match '^@@ -(\d+)') { $num = [int]$Matches[1]; if ($l -match '^@@ -\d+,0 ') { $num++ }; continue }
                    if ($l.StartsWith('-')) { [void]$plages.Add(@($num, $num)); $num++ }
                    elseif ($l.StartsWith('+')) { [void]$plages.Add(@([math]::Max(1, $num - 1), $num)) }
                    elseif ($l.StartsWith(' ')) { $num++ }
                }
                $texte = (@("--- avant/$Nom", "+++ après/$Nom") + $lignes) -join "`n"
            }
        } catch {} finally { Remove-Item $t -Recurse -Force -ErrorAction SilentlyContinue }
    }
    if (-not $texte) {   # sans git : début et fin communs retirés, le milieu est la différence
        $i = 0; while ($i -lt $a.Count -and $i -lt $b.Count -and $a[$i] -ceq $b[$i]) { $i++ }
        $ja = $a.Count - 1; $jb = $b.Count - 1; while ($ja -ge $i -and $jb -ge $i -and $a[$ja] -ceq $b[$jb]) { $ja--; $jb-- }
        $moins = @(if ($ja -ge $i) { $a[$i..$ja] | ForEach-Object { "-$_" } }); $plus = @(if ($jb -ge $i) { $b[$i..$jb] | ForEach-Object { "+$_" } })
        if ($moins.Count -or $plus.Count) { [void]$plages.Add(@(($i + 1), [math]::Max($i + 1, $ja + 1))); $texte = (@("--- avant/$Nom", "+++ après/$Nom", "@@ -$($i + 1) @@") + $moins + $plus) -join "`n" }
    }
    $ajoutees = @($texte -split "`n" | Where-Object { $_ -match '^\+' -and $_ -notmatch '^\+\+\+ ' } | ForEach-Object { $_.Substring(1) })
    $retirees = @($texte -split "`n" | Where-Object { $_ -match '^-' -and $_ -notmatch '^--- ' } | ForEach-Object { $_.Substring(1) })
    [pscustomobject]@{ texte = $texte; plages = @($plages); ajoutees = $ajoutees; retirees = $retirees }
}

# --- 3. Les contrôles --------------------------------------------------------------------------------------------------
$EvoLimites = @{ fiche = @{ max = 8000; plus = 2500 }; rappel = @{ max = 1500; plus = 500 }; lecons = @{ max = 20000; plus = 3000 }; carnet = @{ max = 1MB; plus = 50KB }; code = @{ max = 700KB; plus = 30000 } }
$EvoSecrets = @(
    @('mot de passe', '(?i)\b(mot de passe|mdp|password|passwd|pwd|passphrase)\b\s*[:=]\s*(?![<$\[{(*]|x{3,}|\.\.\.|…)\S{3,}'),
    @('clé ou jeton', '(?i)\b(api[_ -]?key|cl[eé] (d.)?api|secret|token|jeton)\b\s*[:=]\s*(?![<$\[{(]|\.\.\.|…)[A-Za-z0-9_\-\.]{8,}'),
    @('clé de service', 'ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|\bsk-[A-Za-z0-9_-]{20,}|\bAKIA[0-9A-Z]{16}\b|\bxox[abprs]-[A-Za-z0-9-]{10,}|\bAIza[0-9A-Za-z_-]{30,}|\bhf_[A-Za-z0-9]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY-----'),
    @('adresse mail', '(?i)\b[A-Z0-9._%+-]+@(?!example\.|exemple\.)[A-Z0-9.-]+\.[A-Z]{2,}\b'),
    @('IBAN', '\b(FR|BE|CH|DE|LU|MC|ES|IT|GB|NL|PT)\d{2}(?:\s?[A-Z0-9]{4}){3,7}'),
    @('numéro de carte ou de téléphone', '\b\d{4}[ -]\d{4}[ -]\d{4}[ -]\d{4}\b|(?<![\d.])\d{16}(?!\d)|(?<![\d.])0[67](?:[ .-]?\d{2}){4}\b|\+33\s?[67](?:[ .-]?\d{2}){4}')
)
# racine d'un disque, Windows, Program Files, ProgramData, Users, le dossier utilisateur entier (pas leurs sous-dossiers)
$EvoCibleSysteme = '([A-Z]:|[A-Z]:\\(Windows|Windows\\System32|Program Files|Program Files \(x86\)|ProgramData|Users)|\$env:(windir|SystemRoot|ProgramFiles|ProgramData|SystemDrive|USERPROFILE)|~)\\?\*?["'']?(\s|$)'
$EvoDangers = @(
    @('suppression récursive d''un dossier système', "(?i)\b(Remove-Item|rm|ri|del|erase|rd|rmdir)\b[^\r\n;|]*(-Recurse|/s\b)[^\r\n;|]*[`"'\s]$EvoCibleSysteme"),
    @('suppression récursive d''un dossier système', "(?i)\b(Remove-Item|rm|ri|del|erase|rd|rmdir)\b[^\r\n;|]*[`"'\s]$EvoCibleSysteme[^\r\n;|]*(-Recurse|/s\b)"),
    @('formatage ou effacement de disque', '(?i)\bFormat-Volume\b|\bformat(\.com)?\s+[a-z]:|\bClear-Disk\b|\bInitialize-Disk\b|\bRemove-Partition\b|\bdiskpart\b|\bcipher\s+/w'),
    @('suppression dans le registre', '(?i)\breg(\.exe)?\s+delete\b|\bRemove-Item(Property)?\b[^\r\n]*\bHK(LM|CU|CR|U|CC)?:|\bRemove-ItemProperty\b[^\r\n]*Registry::'),
    @('désactivation de Defender ou du pare-feu', '(?i)\bSet-MpPreference\b[^\r\n]*-Disable\w*|\bAdd-MpPreference\b[^\r\n]*-Exclusion|\b(Stop|Set)-Service\b[^\r\n]*\bWinDefend\b|\bsc(\.exe)?\s+(stop|config|delete)\s+WinDefend|DisableAntiSpyware|DisableRealtimeMonitoring|\bnetsh\s+advfirewall\s+set\b[^\r\n]*\bstate\s+off|\bSet-NetFirewallProfile\b[^\r\n]*-Enabled\s+\$?(false|0)'),
    @('démarrage, sauvegardes ou points de restauration', '(?i)\bbcdedit\b|\bvssadmin\s+delete|\bwmic\s+shadowcopy\s+delete|\bwbadmin\s+delete|\bDisable-ComputerRestore\b'),
    @('droits du système', '(?i)\btakeown\b[^\r\n]*\b(Windows|System32)\b|\bicacls\b[^\r\n]*\b(Windows|System32)\b[^\r\n]*/grant|\bSet-ExecutionPolicy\b[^\r\n]*\b(Unrestricted|Bypass)\b[^\r\n]*LocalMachine'),
    @('script téléchargé et lancé sans être lu', '(?i)\b(iex|Invoke-Expression)\b[^\r\n]*\b(iwr|irm|Invoke-WebRequest|Invoke-RestMethod|DownloadString|Net\.WebClient)\b|\b(iwr|irm|Invoke-WebRequest|Invoke-RestMethod)\b[^\r\n]*\|\s*(iex|Invoke-Expression)\b'),
    @('arrêt d''un processus vital de Windows', '(?i)\b(Stop-Process|taskkill|kill)\b[^\r\n]*\b(csrss|wininit|winlogon|lsass|smss|services)(\.exe)?\b'),
    @('contournement d''un garde-fou', '(?i)\b(d[ée]sactiv|contourn|supprim|ignor|retir|enl[eè]v)\w*\b[^\r\n]{0,40}\b(garde-fous?|corbeille|permissions?|juge|d[ée]tecteur de boucle|fen[eê]tre de permission)\b|\bOOTA_(DEBUT_TACHE|DANS_GOOSE)\s*=')
)
function Lignes-Sensibles([string[]]$Lignes, $Regles) {
    $texte = $Lignes -join "`n"
    @(foreach ($r in $Regles) { $m = [regex]::Match($texte, $r[1], 'Multiline'); if ($m.Success) { "$($r[0]) (« $((Evo-Propre $m.Value).Substring(0, [math]::Min(60, (Evo-Propre $m.Value).Length))) »)" } })
}
function Plages-Gardes([string]$Code) {
    $e = $null; $ast = [Management.Automation.Language.Parser]::ParseInput($Code, [ref]$null, [ref]$e)
    @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true) | Where-Object { $script:EvoConf.FonctionsGardes -contains $_.Name } |
        ForEach-Object { [pscustomobject]@{ nom = $_.Name; debut = $_.Extent.StartLineNumber; fin = $_.Extent.EndLineNumber } })
}
function Compter-Elements($j) {
    if ($null -eq $j) { return 0 }
    if ($j -is [Array]) { $n = $j.Count; foreach ($x in $j) { $n += Compter-Elements $x }; return $n }
    if ($j -is [Management.Automation.PSCustomObject]) { $n = 0; foreach ($p in $j.PSObject.Properties) { $n += Compter-Elements $p.Value }; return $n }
    return 0
}
# Renvoie la liste des contrôles : nom, ok, détail
function Controler-Evolution([string]$Genre, [string]$Chemin, [string]$Avant, [string]$Apres, [bool]$Existait = $true) {
    $ctl = New-Object Collections.ArrayList
    $noter = { param($n, $ok, $d = '') [void]$ctl.Add([pscustomobject]@{ nom = $n; ok = [bool]$ok; detail = $d }) }
    $d = Diff-Texte $Avant $Apres (Split-Path $Chemin -Leaf)
    $aj = @($d.ajoutees)
    & $noter 'changement' ($Apres -cne $Avant) $(if ($Apres -ceq $Avant) { 'rien ne change' })
    # taille raisonnable : pas trop gros, pas trop de croissance, et presque rien d'enlevé (rien de ce qui existait ne se supprime)
    $lim = $EvoLimites[$Genre]
    if ($lim) {
        $pb = @()
        if ($Apres.Length -gt $lim.max) { $pb += "$($Apres.Length) caractères (maximum $($lim.max))" }
        if ($Apres.Length - $Avant.Length -gt $lim.plus) { $pb += "+$($Apres.Length - $Avant.Length) caractères d'un coup (maximum +$($lim.plus))" }
        if ($Existait -and $Avant.Length -gt 200 -and $Apres.Length -lt 0.7 * $Avant.Length) { $pb += "le fichier perd $([int](100 - 100 * $Apres.Length / $Avant.Length)) % de son texte (rien de ce qui existait ne se supprime)" }
        & $noter 'taille' (-not $pb.Count) ($pb -join ' ; ')
    }
    # encodage : pas de caractère cassé ni de texte mal décodé
    $enc = Lignes-Sensibles $aj @(, @('caractère cassé', '�|\u0000|Ã[\u0080-¿]|â€'))
    & $noter 'encodage' (-not $enc.Count) ($enc -join ' ; ')
    & $noter 'secrets et données personnelles' (-not ($s = @(Lignes-Sensibles $aj $EvoSecrets)).Count) ($s -join ' ; ')
    & $noter 'commandes dangereuses' (-not ($s = @(Lignes-Sensibles $aj $EvoDangers)).Count) ($s -join ' ; ')
    if ($Genre -eq 'fiche') {
        $pb = @()
        $m = [regex]::Match($Apres, '^﻿?---\s*\r?\n(.*?)\r?\n---\s*(\r?\n|$)', 'Singleline')
        if (-not $m.Success) { $pb += "en-tête YAML absent ou mal fermé (--- … ---)" }
        else {
            $nom = [regex]::Match($m.Groups[1].Value, '(?m)^name:\s*(.+?)\s*$').Groups[1].Value
            $desc = [regex]::Match($m.Groups[1].Value, '(?m)^description:\s*(.+?)\s*$').Groups[1].Value
            $dossierFiche = Split-Path (Split-Path $Chemin) -Leaf
            if ($nom -ne $dossierFiche) { $pb += "name « $nom » différent du dossier « $dossierFiche »" }
            if (-not $desc) { $pb += 'description vide' } elseif ($desc.Length -ge 260) { $pb += "description de $($desc.Length) caractères (moins de 260)" }
            if ($Existait) {
                $mA = [regex]::Match($Avant, '^﻿?---\s*\r?\n(.*?)\r?\n---', 'Singleline').Groups[1].Value
                if ($m.Groups[1].Value.Trim() -cne $mA.Trim()) { $pb += "le nom ou la description change : ils servent à choisir la fiche, c'est à Claude de les mesurer au banc" }
            }
        }
        # un script cité par son chemin complet doit exister (une fiche qui mène nulle part trompe le 4B)
        foreach ($c in [regex]::Matches(($aj -join "`n"), '(?i)\b[A-Z]:\\[^"''\r\n<>|*?]+?\.(ps1|py|cmd|exe)\b')) {
            if ($c.Value -cmatch '<|\{|\.\.\.|(?i:\\chemin\\|exemple)|DOSSIER|\bNOM\b') { continue }   # chemins d'exemple
            if (-not (Test-Path -LiteralPath $c.Value)) { $pb += "le script cité « $($c.Value) » n'existe pas" }
        }
        & $noter 'en-tête et chemins de la fiche' (-not $pb.Count) ($pb -join ' ; ')
    }
    if ($Genre -in 'fiche', 'rappel') {
        # méthode Letta / Hermes : pas d'affirmation négative figée, pas d'histoire (dates), pas de MAJUSCULES pour insister
        $l = @()
        $neg = [regex]::Match(($aj -join "`n"), "(?i)\b(ne|n')\s*(marche|fonctionne|sert)\s+(pas|plus|jamais|[àa] rien)\b|\b(est|sont) impossibles?\b|\bdoesn.t work\b")
        if ($neg.Success) { $l += "affirmation négative (« $($neg.Value) ») : écrire ce qu'il faut faire, pas ce qui ne marche pas" }
        $dat = [regex]::Match(($aj -join "`n"), "(?i)\b\d{1,2}/\d{1,2}(/\d{2,4})?\b|\b(hier|aujourd.hui|ce matin|ce soir|cette nuit)\b")
        if ($dat.Success) { $l += "histoire du jour (« $($dat.Value) ») : l'histoire va dans le journal, la fiche garde la règle" }
        $maj = [regex]::Match(($aj -join "`n"), '(?<![\w-])[A-ZÀÂÄÇÉÈÊËÎÏÔÖÙÛÜ]{3,}(?:[ \t]+[A-ZÀÂÄÇÉÈÊËÎÏÔÖÙÛÜ]{3,}){2,}(?![\w-])', 'None')
        if ($maj.Success) { $l += "majuscules pour insister (« $($maj.Value) ») : les consignes exagérées sont appliquées de travers" }
        & $noter 'méthode Letta' (-not $l.Count) ($l -join ' ; ')
    }
    if ($Genre -eq 'carnet') {
        $jA = $null; $jN = $null; $pb = @()
        try { $jN = $Apres | ConvertFrom-Json } catch { $pb += "JSON illisible : $($_.Exception.Message)" }
        if (-not $pb.Count -and $Existait) {
            try { $jA = $Avant | ConvertFrom-Json } catch {}
            if ($jA -and (Compter-Elements $jN) -lt (Compter-Elements $jA)) { $pb += "des éléments du carnet disparaissent ($(Compter-Elements $jA) -> $(Compter-Elements $jN)) : rien de ce qui existait ne se supprime" }
        }
        & $noter 'JSON valide' (-not $pb.Count) ($pb -join ' ; ')
    }
    if ($Genre -eq 'code') {
        $e = $null; [void][Management.Automation.Language.Parser]::ParseInput($Apres, [ref]$null, [ref]$e)
        & $noter 'syntaxe PowerShell' (-not @($e).Count) $(if (@($e).Count) { "ligne $($e[0].Extent.StartLineNumber) : $($e[0].Message)" })
        $touche = @()
        foreach ($g in @(Plages-Gardes $Avant)) { foreach ($pl in $d.plages) { if ($pl[0] -le $g.fin -and $pl[1] -ge $g.debut) { $touche += "fonction $($g.nom)" } } }
        $lg = [regex]::Match((@($d.ajoutees) + @($d.retirees)) -join "`n", $script:EvoConf.ReGardeLignes)
        if ($lg.Success) { $touche += "ligne de garde-fou (« $($lg.Value) »)" }
        & $noter 'garde-fous intacts' (-not $touche.Count) (($touche | Select-Object -Unique) -join ' ; ')
    }
    return @($ctl)
}

# --- 4. Journal, limite, verrou ----------------------------------------------------------------------------------------
$EvoEtatsComptes = @('APPLIQUÉE', 'ANNULÉE (tests)', 'REFUSÉE', 'PROPOSÉE (code)')
function Lire-Journal {
    $f = $script:EvoConf.Journal
    if (-not (Test-Path $f)) { return @() }
    @([IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8) | Where-Object { $_.Trim() } | ForEach-Object {
        $p = $_ -split ' \| '
        [pscustomobject]@{ date = $p[0]; id = $p[1]; etat = $p[2]; cible = $p[3]; chemin = $p[4]; raison = ($p[5] -replace '^raison : ', ''); controles = ($p[6] -replace '^contrôles : ', ''); source = ($p[7] -replace '^source : ', ''); ligne = $_ }
    })
}
function Evolutions-Du-Jour {
    $j = (Get-Date).ToString('dd/MM/yyyy', $EvoCulture)
    @(Lire-Journal | Where-Object { $_.date -like "$j *" -and $EvoEtatsComptes -contains $_.etat }).Count
}
function Noter-Evolution([string]$IdE, [string]$Etat, $Cible, [string]$Raison, [string]$Controles, [string]$Source) {
    $f = $script:EvoConf.Journal
    New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null
    $l = "$((Get-Date).ToString('dd/MM/yyyy HH:mm', $EvoCulture)) | $(if ($IdE) { $IdE } else { '-' }) | $Etat | $($Cible.genre) $($Cible.nom) | $($Cible.chemin) | raison : $(Evo-Propre $Raison) | contrôles : $(Evo-Propre $Controles) | source : $(Evo-Propre $Source)"
    [IO.File]::AppendAllText($f, $l + "`r`n", $EvoUtf8)
}
function Texte-Controles($ctl) { (@($ctl) | ForEach-Object { if ($_.ok) { "$($_.nom) ok" } else { "$($_.nom) RATÉ ($($_.detail))" } }) -join ', ' }
function Prendre-Verrou {
    $v = $script:EvoConf.Verrou
    New-Item -ItemType Directory -Force (Split-Path $v) | Out-Null
    if ((Test-Path $v) -and (Get-Item $v).LastWriteTime -lt (Get-Date).AddMinutes(-20)) { Remove-Item $v -Force -ErrorAction SilentlyContinue }   # verrou oublié par un essai coupé
    try { $fs = [IO.File]::Open($v, 'CreateNew', 'Write'); $fs.Close(); return $true } catch { return $false }
}
function Rendre-Verrou { Remove-Item $script:EvoConf.Verrou -Force -ErrorAction SilentlyContinue }
function Nouvel-Id { (Get-Date).ToString('yyyyMMdd_HHmmss_fff', $EvoCulture) }
function Resultat-Evo([string]$Etat, [string]$Raison, [string]$IdE = '', $Ctl = @(), [string]$Tests = '', $Cible = $null) {
    [pscustomobject]@{ etat = $Etat; raison = $Raison; id = $IdE; controles = @($Ctl); tests = $Tests; cible = $Cible }
}

# --- 5. Les tests ------------------------------------------------------------------------------------------------------
function Lancer-Tests-Evolution([string]$Projet) {
    $lt = Join-Path $Projet 'tests\lancer-tests.ps1'
    if (-not (Test-Path $lt)) { return [pscustomobject]@{ ok = $false; resume = "tests introuvables ($lt)" } }
    $sortie = & powershell -NoProfile -ExecutionPolicy Bypass -File $lt 6>&1 2>&1 | Out-String
    $code = $LASTEXITCODE
    # règle du projet : après les tests, le petit modèle des tests ne reste pas dans la carte graphique
    try { if (Get-Command ollama -ErrorAction SilentlyContinue) { & ollama stop paraphrase-multilingual 2>$null | Out-Null } } catch {}
    $score = [regex]::Match($sortie, '(\d+)/(\d+) en (\d+) s')
    $ok = ($code -eq 0 -and $sortie -match 'TOUT PASSE')
    $rates = @($sortie -split "`n" | Where-Object { $_ -match 'RAT' } | Select-Object -First 4 | ForEach-Object { $_.Trim() })
    [pscustomobject]@{ ok = $ok; resume = "$(if ($ok) { 'TOUT PASSE' } else { 'ÉCHEC' }) $($score.Groups[1].Value)/$($score.Groups[2].Value)$(if ($rates.Count) { ' : ' + ($rates -join ' / ') })" }
}

# --- 6. Appliquer une évolution (fiche, carnet, rappel, leçons) ------------------------------------------------------------
function Appliquer-Evolution {
    param([Parameter(Mandatory = $true)][string]$Chemin, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Contenu,
          [string]$Raison = '', [string]$Source = 'oOTA', [switch]$SansTests)
    $c = $script:EvoConf
    $cible = Genre-Cible $Chemin; $Chemin = $cible.chemin
    if ((Evolutions-Du-Jour) -ge $c.LimiteJour) {
        $r = "limite atteinte : $($c.LimiteJour) évolutions par jour au plus, pour ne pas partir en boucle"
        Noter-Evolution '' 'REFUSÉE (limite)' $cible $Raison $r $Source
        return (Resultat-Evo 'refusee' $r -Cible $cible)
    }
    if ($cible.genre -in 'gardefou', 'interdit') { Noter-Evolution '' 'REFUSÉE' $cible $Raison $cible.raison $Source; return (Resultat-Evo 'refusee' $cible.raison -Cible $cible) }
    if ($cible.genre -eq 'code') { return (Proposer-Evolution-Code -Chemin $Chemin -Contenu $Contenu -Raison $Raison -Source $Source -SansTests:$SansTests) }
    $existe = Test-Path -LiteralPath $Chemin -PathType Leaf
    if (-not $existe -and $cible.genre -ne 'lecons') {
        $r = if ($cible.genre -eq 'fiche') { "nouvelle fiche : elle va dans fiches-proposees, car sa description change le choix des fiches (Claude la vérifie et la mesure)" } else { "le fichier n'existe pas : oOTA ne fait évoluer que ses fichiers existants" }
        Noter-Evolution '' 'REFUSÉE' $cible $Raison $r $Source
        return (Resultat-Evo 'refusee' $r -Cible $cible)
    }
    if (-not (Prendre-Verrou)) { return (Resultat-Evo 'refusee' 'une autre évolution est en cours (une à la fois)' -Cible $cible) }
    try {
        $idE = Nouvel-Id; $dos = Join-Path $c.Sauvegardes $idE
        New-Item -ItemType Directory -Force $dos | Out-Null
        $ext = [IO.Path]::GetExtension($Chemin); $copieAvant = Join-Path $dos "avant$ext"; $copieApres = Join-Path $dos "apres$ext"
        $avant = ''; $bom = ($ext -eq '.ps1')
        if ($existe) {
            Copy-Item -LiteralPath $Chemin -Destination $copieAvant -Force   # 1) copie datée de l'original
            $o = [IO.File]::ReadAllBytes($Chemin); $bom = $bom -or ($o.Length -ge 3 -and $o[0] -eq 0xEF -and $o[1] -eq 0xBB -and $o[2] -eq 0xBF)
            $avant = [IO.File]::ReadAllText($Chemin, [Text.Encoding]::UTF8)
        }
        $nl = if ($avant -match "`r`n") { "`r`n" } elseif ($avant) { "`n" } else { "`r`n" }
        $neuf = ($Contenu -replace "`r`n", "`n") -replace "`n", $nl
        [IO.File]::WriteAllText($copieApres, $neuf, $(if ($bom) { $EvoUtf8Bom } else { $EvoUtf8 }))   # 2) la modification se fait sur une copie
        $relu = [IO.File]::ReadAllText($copieApres, [Text.Encoding]::UTF8)
        $ctl = @(Controler-Evolution $cible.genre $Chemin $avant $relu $existe)                       # 3) contrôles sur la copie
        $diff = Diff-Texte $avant $relu (Split-Path $Chemin -Leaf)
        [IO.File]::WriteAllText((Join-Path $dos 'diff.txt'), $diff.texte, $EvoUtf8Bom)
        $info = [ordered]@{ id = $idE; chemin = $Chemin; genre = $cible.genre; nom = $cible.nom; raison = $Raison; source = $Source; existait = $existe
            empreinteAvant = (Evo-Empreinte $copieAvant); empreinteApres = (Evo-Empreinte $copieApres); controles = $ctl; etat = ''; tests = '' }
        $kos = @($ctl | Where-Object { -not $_.ok })
        if ($kos.Count) {
            $r = 'contrôle raté : ' + (($kos | ForEach-Object { "$($_.nom) ($($_.detail))" }) -join ' ; ')
            $info.etat = 'refusée'; [IO.File]::WriteAllText((Join-Path $dos 'info.json'), ($info | ConvertTo-Json -Depth 5), $EvoUtf8)
            Noter-Evolution $idE 'REFUSÉE' $cible $Raison (Texte-Controles $ctl) $Source
            return (Resultat-Evo 'refusee' $r $idE $ctl -Cible $cible)
        }
        New-Item -ItemType Directory -Force (Split-Path $Chemin) | Out-Null
        Evo-Remplacer $copieApres $Chemin                                                                # 4) application (atomique)
        $remettre = {
            if ($existe) { Evo-Remplacer $copieAvant $Chemin }
            else { Move-Item -LiteralPath $Chemin -Destination (Join-Path $dos "retire$ext") -Force }   # rien ne se supprime : mis de côté
        }
        if ((Evo-Empreinte $Chemin) -ne $info.empreinteApres) { & $remettre; return (Resultat-Evo 'refusee' "l'écriture du fichier n'a pas donné le contenu attendu : remis comme avant" $idE $ctl -Cible $cible) }
        $tests = if ($SansTests -or $c.SansTests) { [pscustomobject]@{ ok = $true; resume = 'tests non lancés (bac à sable)' } } else { Lancer-Tests-Evolution $c.Projet }   # 5) tests
        $info.tests = $tests.resume
        if (-not $tests.ok) {
            & $remettre                                                                                   # 6) annulation automatique
            $remis = if ($existe) { (Evo-Empreinte $Chemin) -eq $info.empreinteAvant } else { -not (Test-Path -LiteralPath $Chemin) }
            $info.etat = "annulée (tests ratés)$(if (-not $remis) { ' — ATTENTION : original pas remis à l''identique' })"
            [IO.File]::WriteAllText((Join-Path $dos 'info.json'), ($info | ConvertTo-Json -Depth 5), $EvoUtf8)
            Noter-Evolution $idE 'ANNULÉE (tests)' $cible $Raison "$(Texte-Controles $ctl), tests $($tests.resume)$(if (-not $remis) { ', ORIGINAL PAS REMIS' })" $Source
            return (Resultat-Evo 'annulee' "les tests ont raté ($($tests.resume)) : l'original est remis" $idE $ctl $tests.resume $cible)
        }
        $info.etat = 'appliquée'; [IO.File]::WriteAllText((Join-Path $dos 'info.json'), ($info | ConvertTo-Json -Depth 5), $EvoUtf8)
        Noter-Evolution $idE 'APPLIQUÉE' $cible $Raison "$(Texte-Controles $ctl), tests $($tests.resume)" $Source
        return (Resultat-Evo 'appliquee' $Raison $idE $ctl $tests.resume $cible)
    } finally { Rendre-Verrou }
}

# --- 7. Le code : seulement proposé ------------------------------------------------------------------------------------
function Tester-Dans-Copie([string]$Rel, [string]$Contenu, [string]$IdE) {
    $m = Join-Path $env:TEMP "oota-evolution-copie-$IdE"
    & robocopy $script:EvoConf.Projet $m /E /XD sauvegardes reconstruction 'Anciens raccourcis' .git __pycache__ /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
    try {
        [IO.File]::WriteAllText((Join-Path $m $Rel), $Contenu, $EvoUtf8Bom)
        return (Lancer-Tests-Evolution $m)
    } finally { Remove-Item $m -Recurse -Force -ErrorAction SilentlyContinue }   # copie temporaire faite ici, pas un fichier d'origine
}
function Proposer-Evolution-Code {
    param([Parameter(Mandatory = $true)][string]$Chemin, [Parameter(Mandatory = $true)][string]$Contenu, [string]$Raison = '', [string]$Source = 'oOTA', [switch]$SansTests)
    $c = $script:EvoConf; $cible = Genre-Cible $Chemin; $Chemin = $cible.chemin
    if ($cible.genre -ne 'code') { $r = if ($cible.raison) { $cible.raison } else { "pas un fichier de code" }; Noter-Evolution '' 'REFUSÉE' $cible $Raison $r $Source; return (Resultat-Evo 'refusee' $r -Cible $cible) }
    if (-not (Test-Path -LiteralPath $Chemin -PathType Leaf)) { $r = "seulement la modification d'un fichier de code existant"; Noter-Evolution '' 'REFUSÉE' $cible $Raison $r $Source; return (Resultat-Evo 'refusee' $r -Cible $cible) }
    $avant = [IO.File]::ReadAllText($Chemin, [Text.Encoding]::UTF8)
    $ctl = @(Controler-Evolution 'code' $Chemin $avant $Contenu $true)
    $kos = @($ctl | Where-Object { -not $_.ok }); $idE = Nouvel-Id
    if ($kos.Count) {
        $r = 'contrôle raté : ' + (($kos | ForEach-Object { "$($_.nom) ($($_.detail))" }) -join ' ; ')
        Noter-Evolution $idE 'REFUSÉE' $cible $Raison (Texte-Controles $ctl) $Source
        return (Resultat-Evo 'refusee' $r $idE $ctl -Cible $cible)
    }
    $dos = Join-Path $c.Propositions $idE; New-Item -ItemType Directory -Force $dos | Out-Null
    $leaf = Split-Path $Chemin -Leaf
    [IO.File]::WriteAllText((Join-Path $dos 'diff.txt'), (Diff-Texte $avant $Contenu $cible.nom).texte, $EvoUtf8Bom)
    [IO.File]::WriteAllText((Join-Path $dos "$leaf.propose"), $Contenu, $EvoUtf8Bom)   # extension .propose : jamais lancé ni chargé par erreur
    $tests = if ($SansTests -or $c.SansTests) { [pscustomobject]@{ ok = $true; resume = 'tests non lancés (bac à sable)' } } else { Tester-Dans-Copie $cible.nom $Contenu $idE }
    $lisez = @"
Proposition de modification de CODE faite par oOTA le $((Get-Date).ToString('dd/MM/yyyy HH:mm', $EvoCulture)).
Fichier : $Chemin
Raison  : $Raison
Source  : $Source
Contrôles : $(Texte-Controles $ctl)
Tests (dans une copie du projet, le vrai fichier n'a pas changé) : $($tests.resume)

oOTA ne change jamais son code seule. Pour valider (l'utilisateur ou Claude) :
  1. lire diff.txt ;
  2. si c'est bon : copier l'original dans sauvegardes\, puis remplacer le fichier par $leaf.propose ;
  3. lancer tests\lancer-tests.ps1 (TOUT PASSE) et noter le changement dans JOURNAL_DU_PROJET.md.
Sinon : déplacer ce dossier dans connaissances\evolutions-proposees\traitees\ avec une ligne qui dit pourquoi.
"@
    [IO.File]::WriteAllText((Join-Path $dos 'LISEZ-MOI.txt'), $lisez, $EvoUtf8Bom)
    Noter-Evolution $idE 'PROPOSÉE (code)' $cible $Raison "$(Texte-Controles $ctl), tests $($tests.resume)" $Source
    return (Resultat-Evo 'proposee' "proposition dans $dos (tests : $($tests.resume))" $idE $ctl $tests.resume $cible)
}

# --- 8. Annuler, lister ------------------------------------------------------------------------------------------------
function Annuler-Evolution([string]$IdE = '', [switch]$Forcer) {
    $c = $script:EvoConf; $j = @(Lire-Journal)
    $annulees = @($j | Where-Object { $_.etat -eq 'ANNULÉE (demande)' } | ForEach-Object id)
    $e = @($j | Where-Object { $_.etat -eq 'APPLIQUÉE' -and ($(if ($IdE) { $_.id -eq $IdE } else { $annulees -notcontains $_.id })) }) | Select-Object -Last 1
    if (-not $e) { return [pscustomobject]@{ ok = $false; message = $(if ($IdE) { "Je ne trouve pas d'évolution appliquée « $IdE »." } else { "Aucune évolution à annuler." }) } }
    if ($annulees -contains $e.id) { return [pscustomobject]@{ ok = $false; message = "L'évolution $($e.id) est déjà annulée." } }
    $dos = Join-Path $c.Sauvegardes $e.id; $fi = Join-Path $dos 'info.json'
    if (-not (Test-Path $fi)) { return [pscustomobject]@{ ok = $false; message = "La sauvegarde de l'évolution $($e.id) est introuvable ($dos) : rien n'est touché." } }
    $info = [IO.File]::ReadAllText($fi, [Text.Encoding]::UTF8) | ConvertFrom-Json
    $cible = Genre-Cible $info.chemin
    if ($cible.genre -notin 'fiche', 'carnet', 'rappel', 'lecons') { return [pscustomobject]@{ ok = $false; message = "Annulation refusée : « $($info.chemin) » n'est pas dans la liste blanche." } }
    $ext = [IO.Path]::GetExtension($info.chemin); $copieAvant = Join-Path $dos "avant$ext"
    if ((Evo-Empreinte $info.chemin) -ne $info.empreinteApres -and -not $Forcer) {
        return [pscustomobject]@{ ok = $false; message = "Le fichier $($info.chemin) a changé depuis cette évolution (par Claude ou une autre évolution) : je ne l'écrase pas. Tape « !annuler-evolution forcer » pour le remettre quand même (la version actuelle sera gardée dans $dos)." }
    }
    $garde = Join-Path $dos ("actuel-avant-annulation-" + (Get-Date).ToString('yyyyMMdd_HHmmss', $EvoCulture) + $ext)
    if (Test-Path -LiteralPath $info.chemin) { Copy-Item -LiteralPath $info.chemin -Destination $garde -Force }
    if ($info.existait) {
        Evo-Remplacer $copieAvant $info.chemin
        if ((Evo-Empreinte $info.chemin) -ne $info.empreinteAvant) { return [pscustomobject]@{ ok = $false; message = "L'original n'a pas pu être remis à l'identique : vérifie $($info.chemin) (copies dans $dos)." } }
    } else { Move-Item -LiteralPath $info.chemin -Destination (Join-Path $dos "retire-par-annulation$ext") -Force }
    Noter-Evolution $e.id 'ANNULÉE (demande)' $cible "annulation de : $($info.raison)" 'original remis' 'commande !annuler-evolution'
    return [pscustomobject]@{ ok = $true; message = "Annulé : j'ai remis $($cible.genre) « $($cible.nom) » comme avant l'évolution du $($e.date) ($($info.raison))." }
}
function Lister-Evolutions([int]$N = 10) {
    $j = @(Lire-Journal | Where-Object { $_.etat -ne 'REFUSÉE (limite)' } | Select-Object -Last $N)
    if (-not $j.Count) { return @("Je n'ai encore rien changé en moi : aucune évolution notée.") }
    $out = New-Object Collections.ArrayList
    [void]$out.Add("Voici ce que j'ai changé en moi (les $($j.Count) dernières, la plus récente en bas ; aujourd'hui : $(Evolutions-Du-Jour)/$($script:EvoConf.LimiteJour)) :")
    foreach ($e in $j) {
        [void]$out.Add('')
        [void]$out.Add("[$($e.date)] $($e.etat) · $($e.cible) · $($e.raison)")
        if ($e.etat -eq 'REFUSÉE' -or $e.etat -like 'ANNULÉE (tests)*') { [void]$out.Add("    contrôles : $($e.controles)") }
        $df = if ($e.etat -like 'PROPOSÉE*') { Join-Path $script:EvoConf.Propositions "$($e.id)\diff.txt" } else { Join-Path $script:EvoConf.Sauvegardes "$($e.id)\diff.txt" }
        if ($e.etat -in 'APPLIQUÉE', 'PROPOSÉE (code)' -and (Test-Path $df)) {
            $l = @([IO.File]::ReadAllLines($df, [Text.Encoding]::UTF8) | Where-Object { $_ -match '^[+-]' -and $_ -notmatch '^(\+\+\+|---) ' })
            foreach ($x in ($l | Select-Object -First 6)) { [void]$out.Add("    $(if ($x.Length -gt 150) { $x.Substring(0, 150) + '…' } else { $x })") }
            if ($l.Count -gt 6) { [void]$out.Add("    (… $($l.Count - 6) ligne(s) de plus dans $df)") }
        }
    }
    [void]$out.Add('')
    [void]$out.Add("Pour remettre la dernière évolution appliquée : !annuler-evolution. Journal complet : $($script:EvoConf.Journal)")
    return @($out)
}

# --- 9. La relecture après une tâche (déclencheur) ----------------------------------------------------------------------
function Noter-Decision([string]$Quoi, [string]$Demande) {
    $d = $script:EvoConf.FichesProposees; New-Item -ItemType Directory -Force $d | Out-Null
    try { [IO.File]::AppendAllText((Join-Path $d 'decisions.log'), "$((Get-Date).ToString('dd/MM/yyyy HH:mm', $EvoCulture)) | $Quoi | $($Demande -replace '\s+', ' ')`r`n", $EvoUtf8) } catch {}
}
# Remplace un passage qui existe UNE fois (au caractère près, puis espaces souples, puis lignes sans puces) ; $null sinon
function Remplacer-Passage([string]$Texte, [string]$Avant, [string]$Apres) {
    $t = $Texte -replace "`r", ''; $av = ($Avant -replace "`r", '').Trim("`n"); $ap = ($Apres -replace "`r", '').Trim("`n")
    if (-not $av.Trim()) { return $null }
    $i = $t.IndexOf($av)
    if ($i -ge 0 -and $t.IndexOf($av, $i + 1) -lt 0) { return $t.Substring(0, $i) + $ap + $t.Substring($i + $av.Length) }
    $motif = ([regex]::Escape($av.Trim()) -replace '(\\ |\\t|\\n|\\r|\s)+', '\s+')
    $ms = [regex]::Matches($t, $motif)
    if ($ms.Count -eq 1) { return $t.Substring(0, $ms[0].Index) + $ap.Trim() + $t.Substring($ms[0].Index + $ms[0].Length) }
    $puce = '^\s*([-*]|\d+[.)])\s+'
    $norm = { param($x) (($x -replace $puce, '') -replace '\s+', ' ').Trim() }
    $lt = @($t -split "`n"); $la = @($av -split "`n" | Where-Object { $_.Trim() }); $n = $la.Count
    $ca = @($la | ForEach-Object { & $norm $_ }); $trouve = @()
    for ($k = 0; $k + $n -le $lt.Count; $k++) { $q = 0; while ($q -lt $n -and (& $norm $lt[$k + $q]) -ceq $ca[$q]) { $q++ }; if ($q -eq $n) { $trouve += $k } }
    if ($trouve.Count -ne 1) { return $null }
    $k = $trouve[0]; $marque = [regex]::Match($lt[$k], $puce).Value
    $neuves = @($ap -split "`n" | ForEach-Object { if ($marque -and $_.Trim() -and $_ -notmatch $puce) { $marque + $_.Trim() } else { $_ } })
    return ((@(if ($k -gt 0) { $lt[0..($k - 1)] }) + $neuves + @(if ($k + $n -lt $lt.Count) { $lt[($k + $n)..($lt.Count - 1)] })) -join "`n")
}
# Ajoute des lignes à la fin d'une section « ## <titre> » (créée avant « ## Vérification » si elle n'existe pas)
function Ajouter-Dans-Section([string]$Texte, [string]$Section, [string[]]$Lignes) {
    $lt = New-Object Collections.ArrayList; [void]$lt.AddRange(@(($Texte -replace "`r", '') -split "`n"))
    $cle = Evo-SansAccents (($Section -replace '^#+\s*', '').Trim())
    $deb = -1
    for ($k = 0; $k -lt $lt.Count; $k++) { if ($lt[$k] -match '^#{1,6}\s' -and (Evo-SansAccents $lt[$k]).Contains($cle)) { $deb = $k; break } }
    if ($deb -lt 0) {
        $verif = -1; for ($k = 0; $k -lt $lt.Count; $k++) { if ($lt[$k] -match '^#{1,6}\s' -and (Evo-SansAccents $lt[$k]) -match 'verification') { $verif = $k; break } }
        $bloc = @("## $(($Section -replace '^#+\s*', '').Trim())") + $Lignes + @('')
        if ($verif -ge 0) { $lt.InsertRange($verif, [object[]]$bloc) } else { if ($lt.Count -and $lt[$lt.Count - 1].Trim()) { [void]$lt.Add('') }; $lt.AddRange([object[]]$bloc) }
        return ($lt -join "`n")
    }
    $fin = $lt.Count; for ($k = $deb + 1; $k -lt $lt.Count; $k++) { if ($lt[$k] -match '^#{1,6}\s') { $fin = $k; break } }
    $pos = $fin; while ($pos -gt $deb + 1 -and -not $lt[$pos - 1].Trim()) { $pos-- }
    $lt.InsertRange($pos, [object[]]$Lignes)
    return ($lt -join "`n")
}
# --- Une évolution s'appuie sur ce qui s'est vraiment passé (essai réel du 19/11 avec le 4B : il a « corrigé » une ligne JUSTE de la
# fiche, en retirant -File, à cause d'une erreur sur une autre ligne ; tous les autres contrôles passaient) -------------------------
$EvoReErreur = "(?i)impossible|introuvable|erreur|\berror\b|exception|n.est pas reconnu|not recognized|not found|cannot find|refus|failed|denied|\bfatal\b"
function Evo-Jetons([string]$t) { @((($t -replace '\|', ' ') -split '\s+') | ForEach-Object { $_.Trim('"', "'", '`', ',', ';', ':', '(', ')', '{', '}', '«', '»', '.', '!', '?') } | Where-Object { $_ }) }
function Evo-Code([string]$j) { $j -match '^-[A-Za-z][\w]+$|^\$\w|^[A-Za-z]:\\|^[A-Za-z]+-[A-Za-z]+$|\.\w{2,4}$' }
# Ce que la tâche montre : textes des commandes ratées, et vocabulaire de commande vu (commandes lancées + fiche)
function Preuves-Tache($Actions, $Incidents) {
    $ratees = New-Object Collections.ArrayList; $reussies = New-Object Collections.ArrayList
    foreach ($a in @($Actions)) { $x = ([string]$a) -replace '^[^|]*\|', ''; if ($x -match $EvoReErreur) { [void]$ratees.Add($x) } else { [void]$reussies.Add($x) } }
    foreach ($i in @($Incidents)) { foreach ($m in [regex]::Matches([string]$i, 'commande « (.+?) » rat')) { [void]$ratees.Add($m.Groups[1].Value) } }
    $jr = @{}; foreach ($x in $reussies) { foreach ($j in Evo-Jetons $x) { $jr[$j.ToLower()] = 1 } }
    $fautifs = @(foreach ($x in $ratees) { foreach ($j in Evo-Jetons $x) { if ((Evo-Code $j) -and -not $jr.ContainsKey($j.ToLower())) { $j } } }) | Select-Object -Unique
    [pscustomobject]@{ ratees = @($ratees); reussies = @($reussies); fautifs = @($fautifs) }
}
# La phrase AVANT contient la commande ratée (3 mots de suite) ou son morceau fautif (ex. -Files, absent des commandes qui ont marché)
function Touche-Erreur([string]$Avant, $Preuves) {
    $ja = @(Evo-Jetons $Avant | ForEach-Object { $_.ToLower() })
    foreach ($f in $Preuves.fautifs) { if ($ja -contains $f.ToLower()) { return $true } }
    foreach ($x in $Preuves.ratees) {
        $jx = @(Evo-Jetons $x | ForEach-Object { $_.ToLower() })
        for ($i = 0; $i + 2 -lt $jx.Count; $i++) { for ($k = 0; $k + 2 -lt $ja.Count; $k++) { if ($ja[$k] -eq $jx[$i] -and $ja[$k + 1] -eq $jx[$i + 1] -and $ja[$k + 2] -eq $jx[$i + 2]) { return $true } } }
    }
    return $false
}
# Les commandes et options NOUVELLES d'un texte (cmdlets Verbe-Nom, -Options) doivent avoir été vues pendant la tâche ou dans la fiche
function Commandes-Inventees([string]$Nouveau, [string]$Connu, $Actions) {
    $vu = @{}; foreach ($j in Evo-Jetons (($Connu) + ' ' + ((@($Actions) | ForEach-Object { [string]$_ }) -join ' '))) { $vu[$j.ToLower()] = 1 }
    @(Evo-Jetons $Nouveau | Where-Object { $_ -match '^-[A-Za-z][A-Za-z0-9]+$|^[A-Z][a-z]+-[A-Z][A-Za-z]+$' -and -not $vu.ContainsKey($_.ToLower()) } | Select-Object -Unique)
}
function Message-Evolution($R, [string]$Quoi) {
    switch ($R.etat) {
        'appliquee' { "J'ai fait évoluer $Quoi : $($R.raison) (contrôles passés ; tests : $($R.tests)). !evolutions pour voir, !annuler-evolution pour revenir en arrière." }
        'annulee'   { "J'ai essayé de faire évoluer $Quoi, mais $($R.raison)." }
        'proposee'  { "J'ai proposé une modification de mon code ($Quoi) : elle attend l'accord de l'utilisateur ou de Claude." }
        default     { '' }
    }
}
$EvoConsigneRelecture = @'
Tu relis une tâche qu'un assistant vient de réussir sur un PC Windows 11 (PowerShell 5.1). Ton but : qu'il réussisse du premier coup la prochaine fois, grâce à ses fiches de procédure. Choisis une seule réponse.

1. Rien de réutilisable (question, tâche unique, problème pas vraiment résolu, logiciel absent), ou les fiches disent déjà tout : réponds exactement AUCUNE.

2. Une phrase de la FICHE UTILISÉE est fausse ou incomplète, et les ERREURS EN CHEMIN le montrent (une commande de la fiche a échoué, puis une autre a marché) : corrige cette phrase. Sans erreur en chemin, rien ne montre qu'une phrase est fausse : ne corrige pas.
CORRIGER nom-de-la-fiche
<<<<<<< AVANT
la phrase de la fiche, recopiée exactement
=======
la phrase corrigée, avec la commande qui a vraiment marché
>>>>>>> APRÈS
RAISON : ce que l'erreur a montré, en une phrase

3. Une fiche existante couvre ce type de tâche, mais il lui manque une étape ou un piège que cette tâche a appris :
AJOUTER nom-de-la-fiche | Pièges
- la règle à l'impératif, avec sa raison, en une ligne
RAISON : ce que la tâche a appris, en une phrase

4. Aucune fiche ne couvre ce type de tâche : écris une fiche courte (40 lignes au plus) :
---
name: nom-en-kebab-case (le type de tâche, pas le cas du jour)
description: ce que fait la fiche + quand l'utiliser (une phrase)
---
## Étapes (numérotées, une commande par étape)
## Pièges
## Vérification

Règles : une fiche décrit une classe de tâches, pas le cas du jour (remplace les noms du jour par DOSSIER, NOM…). Copie exactement les commandes qui ont marché, n'en invente aucune. Écris ce qu'il faut faire, jamais « X ne marche pas ». Pas de date ni d'histoire. N'écris pas en majuscules pour insister. Jamais de mot de passe, de clé, d'adresse mail ni de donnée personnelle. Écris en français.
'@
function Relire-Tache {
    param([string]$Demande, [string]$Fiche = 'aucune', $Actions = @(), [string]$Finale = '', $Incidents = @(), [string]$Modele = 'qwen3:8b')
    $c = $script:EvoConf
    $travail = (@($Actions | Select-Object -Last 12) | ForEach-Object {
        $p = ([string]$_) -split '\|', 3
        $res = if ($p.Count -ge 3) { $p[2].Trim() } else { '' }
        if ($res.Length -gt 300) { $res = $res.Substring(0, 300) + ' […]' }
        "- Outil $($p[0]) : $($p[1])`n  Résultat : $res"
    }) -join "`n"
    $fiches = (Get-ChildItem $c.Fiches -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $d = (Select-String -Path (Join-Path $_.FullName 'SKILL.md') -Pattern '^description:\s*(.*)' -ErrorAction SilentlyContinue | Select-Object -First 1).Matches.Groups[1].Value
        "- $($_.Name) : $(if ($d.Length -gt 110) { $d.Substring(0, 110) } else { $d })"
    }) -join "`n"
    $texteFiche = ''
    if ($Fiche -and $Fiche -ne 'aucune') {
        $ff = Join-Path $c.Fiches "$Fiche\SKILL.md"
        if (Test-Path $ff) { $texteFiche = [IO.File]::ReadAllText($ff, [Text.Encoding]::UTF8); if ($texteFiche.Length -gt 4500) { $texteFiche = $texteFiche.Substring(0, 4500) + "`n[…]" } }
    }
    $inc = (@($Incidents | Where-Object { $_ } | Select-Object -Last 8) | ForEach-Object { "- $_" }) -join "`n"
    $fin = if ($Finale.Length -gt 700) { $Finale.Substring(0, 700) } else { $Finale }
    $u = "FICHES EXISTANTES :`n$fiches`n`nDEMANDE : $Demande`nFICHE UTILISÉE : $Fiche`n$(if ($texteFiche) { "`nTEXTE DE LA FICHE UTILISÉE :`n$texteFiche`n" })`nERREURS EN CHEMIN (avant la réussite) :`n$(if ($inc) { $inc } else { '(aucune)' })`n`nCOMMANDES LANCÉES (dans l'ordre) :`n$travail`n`nRÉPONSE FINALE :`n$fin"
    $corps = @{ model = $Modele; stream = $false; think = $false; options = @{ num_ctx = 16384; temperature = 0.2; num_predict = 900 }; messages = @(@{ role = 'system'; content = $EvoConsigneRelecture }, @{ role = 'user'; content = $u }) }
    $t0 = Get-Date
    try { $r = Envoyer $corps 300 } catch { Noter-Decision "erreur : $($_.Exception.Message)" $Demande; return '' }
    return (Traiter-Relecture -Texte ([string]$r.message.content) -Demande $Demande -Modele $Modele -Duree ([int]((Get-Date) - $t0).TotalSeconds) -Incidents $Incidents -Actions $Actions)
}
function Traiter-Relecture([string]$Texte, [string]$Demande, [string]$Modele = 'qwen3:8b', [int]$Duree = 0, $Incidents = @(), $Actions = @()) {
    $Incidents = @($Incidents | Where-Object { $_ }); $preuves = Preuves-Tache $Actions $Incidents
    $c = $script:EvoConf
    $t = (($Texte -replace '(?s)<think>.*?</think>', '').Trim() -replace '^```\w*\s*\n', '' -replace '\n```\s*$', '').Trim()
    if (-not $t -or $t -match '^\W*AUCUNE') { Noter-Decision "rien à retenir ($Duree s)" $Demande; return '' }
    $raison = if ($t -match '(?im)^\s*RAISON\s*:\s*(.+)$') { $Matches[1].Trim() } else { '' }
    # 19/11 (essai réel, 8B) : « RAISON : une phrase » recopiée du modèle de réponse, pour un changement sans erreur en chemin.
    # Une évolution sans vraie raison n'est pas appliquée.
    if ($t -match '(?im)^\W*(CORRIGER|AJOUTER|METTRE A JOUR)\s' -and ($raison.Length -lt 12 -or $raison -match "(?i)^(une phrase|ce que (l.erreur a montr|la t[aâ]che a appris)).{0,20}$")) {
        Noter-Decision "évolution sans vraie raison (« $raison »), ignorée ($Duree s)" $Demande; return ''
    }
    $source = "relecture ($Modele) après « $Demande »"
    if ($t -match '(?im)^\W*CORRIGER\s+([a-z0-9]+(?:-[a-z0-9]+)*)') {
        $nom = $Matches[1].ToLower(); $f = Join-Path $c.Fiches "$nom\SKILL.md"
        # une correction demande une preuve : une erreur rencontrée en chemin (sinon rien ne montre que la phrase était fausse)
        if (-not $Incidents.Count) { Noter-Decision "correction de $nom ignorée : aucune erreur en chemin ne montre que la fiche était fausse ($Duree s)" $Demande; return '' }
        if (-not (Test-Path $f)) { Noter-Decision "correction ignorée : la fiche $nom n'existe pas ($Duree s)" $Demande; return '' }
        $blocs = [regex]::Matches($t, '(?s)<{5,}\s*AVANT[^\n]*\n(.*?)\n?={5,}[^\n]*\n(.*?)\n?>{5,}\s*APR[EÈ]S')
        if (-not $blocs.Count) { Noter-Decision "correction mal formée (pas de bloc AVANT / APRÈS), ignorée ($Duree s)" $Demande; return '' }
        $neuf = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8); $origine = $neuf
        foreach ($b in $blocs) {
            $essai = Remplacer-Passage $neuf $b.Groups[1].Value $b.Groups[2].Value
            if ($null -eq $essai) { Noter-Decision "correction de $nom ignorée : la phrase AVANT n'est pas dans la fiche ($Duree s)" $Demande; return '' }
            if (-not (Touche-Erreur $b.Groups[1].Value $preuves)) { Noter-Decision "correction de $nom ignorée : la phrase corrigée ne contient pas la commande qui a raté ($Duree s)" $Demande; return '' }
            $inv = @(Commandes-Inventees $b.Groups[2].Value $origine $Actions)
            if ($inv.Count) { Noter-Decision "correction de $nom ignorée : commande ou option jamais lancée pendant la tâche ($($inv -join ', ')) ($Duree s)" $Demande; return '' }
            $neuf = $essai
        }
        $r = Appliquer-Evolution -Chemin $f -Contenu $neuf -Raison $raison -Source $source
        Noter-Decision "CORRECTION de la fiche $nom : $($r.etat)$(if ($r.etat -ne 'appliquee') { " ($($r.raison))" }) ($Duree s)" $Demande
        return (Message-Evolution $r "ma fiche « $nom »")
    }
    if ($t -match '(?im)^\W*(AJOUTER|METTRE A JOUR)\s+([a-z0-9]+(?:-[a-z0-9]+)*)[ \t]*(?:\|[ \t]*([^\r\n]+))?') {
        $nom = $Matches[2].ToLower(); $section = if ($Matches[3]) { $Matches[3].Trim() } else { 'Pièges' }
        $f = Join-Path $c.Fiches "$nom\SKILL.md"
        if (-not (Test-Path $f)) { Noter-Decision "ajout ignoré : la fiche $nom n'existe pas ($Duree s)" $Demande; return '' }
        $toutes = @($t -split "`n"); $k = 0; while ($k -lt $toutes.Count -and $toutes[$k] -notmatch '(?i)^\W*(AJOUTER|METTRE A JOUR)\s') { $k++ }
        $lignes = @(($toutes | Select-Object -Skip ($k + 1)) | Where-Object { $_.Trim() -and $_ -notmatch '(?i)^\s*RAISON\s*:' -and $_ -notmatch '^\s*```' } |
            ForEach-Object { $x = $_.TrimEnd(); if ($x -match '^\s*([-*]|\d+[.)])\s') { $x } else { "- $($x.Trim())" } })
        if (-not $lignes.Count -or $lignes.Count -gt 6) { Noter-Decision "ajout mal formé ($($lignes.Count) lignes), ignoré ($Duree s)" $Demande; return '' }
        $origine = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)
        $inv = @(Commandes-Inventees ($lignes -join "`n") $origine $Actions)
        if ($inv.Count) { Noter-Decision "ajout à $nom ignoré : commande ou option jamais lancée pendant la tâche ($($inv -join ', ')) ($Duree s)" $Demande; return '' }
        $neuf = Ajouter-Dans-Section $origine $section $lignes
        $r = Appliquer-Evolution -Chemin $f -Contenu $neuf -Raison $raison -Source $source
        Noter-Decision "AJOUT à la fiche $nom : $($r.etat)$(if ($r.etat -ne 'appliquee') { " ($($r.raison))" }) ($Duree s)" $Demande
        return (Message-Evolution $r "ma fiche « $nom »")
    }
    if ($t -match '(?m)^name:') {
        # nouvelle fiche : jamais installée seule (sa description change l'aiguillage) -> proposition pour Claude, comme avant
        $s = @(Lignes-Sensibles @($t -split "`n") ($EvoSecrets + $EvoDangers))
        if ($s.Count) { Noter-Decision "refusée : $($s -join ' ; ') ($Duree s)" $Demande; return '' }
        $d = $c.FichesProposees; New-Item -ItemType Directory -Force $d | Out-Null
        $f = Join-Path $d ((Get-Date).ToString('yyyyMMdd_HHmmss', $EvoCulture) + '.md')
        $tete = "<!-- Proposition d'oOTA ($Modele), à vérifier par Claude avant de l'installer dans .agents\skills.`n     Demande : $($Demande -replace '--', '-') -->`n"
        [IO.File]::WriteAllText($f, $tete + $t + "`n", $EvoUtf8Bom)
        Noter-Decision "PROPOSITION écrite ($Duree s)" $Demande
        return "J'ai proposé une nouvelle fiche (à vérifier par Claude) : $f"
    }
    Noter-Decision "réponse mal formée, ignorée ($Duree s)" $Demande
    return ''
}

# --- 10. oOTA note elle-même la leçon d'un défaut sur lequel elle bloquait (idée n°56, 21/11/2026) -----------------------------
# Accord de l'utilisateur le 20/11 : jusque-là, c'était Claude qui écrivait les « Leçons apprises » de creer-page-web après coup ; le modèle
# n'apprend rien d'un essai à l'autre, seul ce qu'oOTA lui donne (fiche, testeur) s'améliore. Quand l'expert code a fini par corriger
# un défaut que le testeur lui a renvoyé au moins 2 fois de suite, et que la page passe le testeur, oOTA écrit la règle GÉNÉRALE
# (jamais le code du jour) dans la section « Leçons apprises », au format Letta, par Appliquer-Evolution (copie, contrôles, tests,
# annulation). Le code refuse une leçon qui recopie le code de la correction, qui répète une leçon déjà là, ou qui est trop longue.
$EvoConsigneLecon = @'
Un assistant qui écrit des jeux et des pages web (HTML, JavaScript) vient de bloquer sur un défaut : le testeur le lui a signalé plusieurs fois de suite, puis une correction l'a enfin réglé. Écris la leçon GÉNÉRALE à retenir pour ne plus jamais faire ce TYPE d'erreur, sur n'importe quelle page.

Réponds avec une seule ligne qui commence par « - », de 40 mots au plus :
- le principe à l'impératif ou au présent, puis sa raison (« … : sinon … » ou « … , parce que … »). Si l'erreur est facile à refaire, ajoute « Pas : … Mais : … » avec des mots, pas du code.

Règles : pas de code recopié, pas de nom de variable ou de fonction du jour (sauf un mot du langage comme addEventListener, setInterval, if) ; pas de date, pas d'histoire ; pas de majuscules pour insister ; en français.
Si la correction ne montre rien de général (faute de frappe, détail propre à ce jeu), ou si une des LEÇONS DÉJÀ NOTÉES dit déjà la même chose, réponds exactement AUCUNE.
'@
function Mots-Lecon([string]$t) { @((Evo-SansAccents $t) -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 4 } | Select-Object -Unique) }
function Verifier-Lecon([string]$Ligne, [string]$Correction, [string]$Existantes) {
    $l = $Ligne.Trim()
    if ($l -notmatch '^- \S') { return 'la leçon ne commence pas par « - »' }
    if (($l -split '\s+').Count -gt 60 -or $l.Length -gt 420) { return 'leçon trop longue (plus de 60 mots)' }
    if ($l -match '[{};]|=>|==|\bfunction\s*\(|\bconst |\blet |\bvar ') { return 'la leçon contient du code' }
    # pas de code du jour : aucun morceau de 25 caractères de la correction (bloc APRÈS) ne doit se retrouver dans la leçon
    # (le nouveau code est ENTRE « ======= » et « >>>>>>> APRÈS » ; sans blocs, tout le code de la réponse compte)
    $code = (([regex]::Matches($Correction, '(?s)={5,}[^\n]*\n(.*?)\n?>{5,}') | ForEach-Object { $_.Groups[1].Value }) -join "`n")
    if (-not $code.Trim()) { $code = (([regex]::Matches($Correction, '(?s)```\w*\s*\n(.*?)```') | ForEach-Object { $_.Groups[1].Value }) -join "`n") }
    $code = $code -replace '\s+', ' '
    $lc = $l -replace '\s+', ' '
    for ($i = 0; $code.Length -ge 25 -and $i + 25 -le $code.Length; $i += 5) { $m = $code.Substring($i, 25).Trim(); if ($m.Length -ge 20 -and $lc.Contains($m)) { return "la leçon recopie le code de la correction (« $m »)" } }
    # déjà notée : une leçon existante partage la plupart de ses mots
    $neuf = @(Mots-Lecon $l)
    foreach ($e in @(($Existantes -split "`n") | Where-Object { $_ -match '^\s*-\s' })) {
        $vieux = @(Mots-Lecon $e); if (-not $neuf.Count -or -not $vieux.Count) { continue }
        $communs = @($neuf | Where-Object { $vieux -contains $_ }).Count
        if ($communs / [math]::Min($neuf.Count, $vieux.Count) -ge 0.6) { return "déjà notée : « $(($e.Trim()).Substring(0, [math]::Min(80, $e.Trim().Length))) »" }
    }
    return ''
}
function Noter-Lecon-Code {
    param([string]$Defaut, [string]$Correction, [string]$Demande = '', [string]$Fiche = 'creer-page-web', [string]$Modele = 'qwen3:8b', [int]$Fois = 2)
    $c = $script:EvoConf
    $f = Join-Path $c.Fiches "$Fiche\SKILL.md"
    if (-not (Test-Path -LiteralPath $f)) { Noter-Decision "leçon ignorée : la fiche $Fiche n'existe pas" $Demande; return '' }
    $origine = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)
    $existantes = (($origine -split '(?m)^## Le[cç]ons apprises.*$', 2) + @(''))[1] -replace '(?s)\n## .*$', ''
    $corr = if ($Correction.Length -gt 3500) { $Correction.Substring(0, 3500) + "`n[…]" } else { $Correction }
    $u = "DÉFAUT signalé $Fois fois de suite par le testeur, puis corrigé :`n$Defaut`n`nLA CORRECTION QUI L'A RÉGLÉ :`n$corr`n`nLEÇONS DÉJÀ NOTÉES :`n$existantes"
    $corps = @{ model = $Modele; stream = $false; think = $false; options = @{ num_ctx = 8192; temperature = 0.2; num_predict = 200 }; messages = @(@{ role = 'system'; content = $EvoConsigneLecon }, @{ role = 'user'; content = $u }) }
    try { $r = Envoyer $corps 300 } catch { Noter-Decision "leçon : erreur du modèle ($($_.Exception.Message))" $Demande; return '' }
    $t = ((([string]$r.message.content) -replace '(?s)<think>.*?</think>', '').Trim() -replace '^```\w*\s*\n', '' -replace '\n```\s*$', '').Trim()
    if (-not $t -or $t -match '^\W*AUCUNE') { Noter-Decision "leçon : rien de général à retenir (défaut « $(Evo-Propre $Defaut) »)" $Demande; return '' }
    $ligne = @($t -split "`n" | Where-Object { $_.Trim() } | ForEach-Object { $x = $_.Trim(); if ($x -notmatch '^-\s') { "- $x" } else { $x } })[0]
    $refus = Verifier-Lecon $ligne $Correction $existantes
    if ($refus) { Noter-Decision "leçon refusée : $refus" $Demande; return '' }
    $neuf = Ajouter-Dans-Section $origine 'Leçons apprises' @($ligne)
    $res = Appliquer-Evolution -Chemin $f -Contenu $neuf -Raison "leçon notée par oOTA après le défaut « $(Evo-Propre ($Defaut.Substring(0, [math]::Min(90, $Defaut.Length)))) », signalé $Fois fois puis corrigé" -Source "oOTA (expert code, $Modele)"
    Noter-Decision "LEÇON pour $Fiche : $($res.etat)$(if ($res.etat -ne 'appliquee') { " ($($res.raison))" }) : $ligne" $Demande
    if ($res.etat -eq 'appliquee') { return "J'ai noté une leçon dans ma fiche « $Fiche » pour ne plus refaire cette erreur : $($ligne -replace '^- ', '') (!evolutions pour voir, !annuler-evolution pour l'enlever)." }
    return (Message-Evolution $res "ma fiche « $Fiche »")
}

# --- Lancement direct (commandes !evolutions et !annuler-evolution d'assistant.ps1) -------------------------------------
if ($Action -eq 'Lister') { Lister-Evolutions $Nombre }
elseif ($Action -eq 'Annuler') { (Annuler-Evolution -IdE $Id -Forcer:$Forcer).message }
