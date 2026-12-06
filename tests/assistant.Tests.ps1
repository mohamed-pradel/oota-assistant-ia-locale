# Tests unitaires d'assistant.ps1 (Pester 3.4, fourni avec Windows) : SANS IA, en quelques secondes.
# Les réponses des modèles sont imposées (Mock Envoyer) : on teste le code d'oOTA autour, pas le modèle.
# Lancer : tests\lancer-tests.ps1   (ou : Invoke-Pester tests\assistant.Tests.ps1)
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_unitaires.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

function Nouvel-Historique([object[]]$messages) {
    $h = New-Object System.Collections.ArrayList
    foreach ($m in $messages) { [void]$h.Add(@{ role = $m[0]; content = $m[1] }) }
    return , $h
}

Describe 'Tri sans IA (Trier-Rapide) : les 82 questions du banc décidées par des règles' {
    $cas = [IO.File]::ReadAllText((Join-Path $ici 'tri-sans-ia.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
    foreach ($t in $cas) {
        It "« $($t.q) » -> $($t.type) $($t.fiche) $($t.sujet)" {
            $r = Trier-Rapide $t.q
            $r | Should Not BeNullOrEmpty
            $r.type | Should Be $t.type
            if ($t.fiche) { $r.fiche | Should Be $t.fiche }
            if ($t.sujet) { $r.sujet | Should Be $t.sujet }
        }
    }
}

Describe 'Petites fonctions' {
    It 'Sans-Accents retire les accents ET met en minuscules (la vérification d''installer_logiciel en dépend)' { Sans-Accents 'Téléchargements à VLC' | Should BeExactly 'telechargements a vlc' }
    It 'une seule fonction Sans-Accents (16/11 : un doublon remplaçait l''originale) ; aucun doublon entre assistant.ps1 et ses modules (28/11)' {
        $fichiers = @((Join-Path $projet 'assistant.ps1')) + @(Get-ChildItem (Join-Path $projet 'modules') -Filter *.ps1 | ForEach-Object FullName)
        $noms = @(foreach ($f in $fichiers) { $ast = [Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$null); $ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] }, $false) | ForEach-Object Name })
        @($noms | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name) | Should BeNullOrEmpty
    }
    It 'refonte I (28/11) : une variable de haut niveau n''est définie que dans un seul fichier (assistant.ps1 ou un module)' {
        # piège vu pendant le découpage : « $reVerbeAction » existait déjà, une 2e définition plus bas l'aurait remplacée pour tout le monde
        $par = @{}
        foreach ($f in @((Join-Path $projet 'assistant.ps1')) + @(Get-ChildItem (Join-Path $projet 'modules') -Filter *.ps1 | ForEach-Object FullName)) {
            $ast = [Management.Automation.Language.Parser]::ParseFile($f, [ref]$null, [ref]$null)
            foreach ($st in $ast.EndBlock.Statements) {
                if ($st -is [Management.Automation.Language.AssignmentStatementAst] -and $st.Left -is [Management.Automation.Language.VariableExpressionAst] -and $st.Operator -eq 'Equals') {
                    $n = $st.Left.VariablePath.UserPath -replace '^script:', ''
                    if (-not $par.ContainsKey($n)) { $par[$n] = @() }; $par[$n] += (Split-Path $f -Leaf)
                }
            }
        }
        @($par.Keys | Where-Object { @($par[$_] | Select-Object -Unique).Count -gt 1 } | ForEach-Object { "$_ : $($par[$_] -join ', ')" }) | Should BeNullOrEmpty
    }
    It 'refonte I (28/11) : chaque module de modules\ est chargé par assistant.ps1' {
        $a = [IO.File]::ReadAllText((Join-Path $projet 'assistant.ps1'), [Text.Encoding]::UTF8)
        foreach ($m in Get-ChildItem (Join-Path $projet 'modules') -Filter *.ps1) { $a | Should Match ([regex]::Escape("'modules\$($m.Name)'")) }
    }
    It 'Mots-Sujet garde les mots de sujet, sans les mots vides ni le pluriel' {
        $m = Mots-Sujet 'quels sont les plus gros fichiers dans mes téléchargements'
        $m -contains 'fichier' | Should Be $true
        $m -contains 'dans' | Should Be $false
    }
    It 'Partie-Demande : dans un long texte collé, seulement la demande' {
        $q = 'Résume ce texte en 5 points : ' + ('blabla 22 h 00 ' * 60)
        Partie-Demande $q | Should Be 'Résume ce texte en 5 points'
    }
    It 'Nom-oOTA écrit toujours « oOTA »' { Nom-oOTA 'je parle de toi oota' | Should Match 'oOTA' }
}

Describe 'Lecture du clavier (Lire-Suite) : Effacer marche, même par SSH (17/11)' {
    function Touche([char]$c, [int]$cle) { New-Object ConsoleKeyInfo $c, ([Enum]::ToObject([ConsoleKey], $cle)), $false, $false, $false }
    Mock Write-Host {}
    It 'Effacer (Backspace, caractère 8) retire aussi la 1re lettre déjà lue pour F2' {
        $script:touches = [Collections.Queue]@((Touche ([char]8) 8), (Touche 'o' 79), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Lire-Suite 'x' | Should BeExactly 'o'
    }
    It 'Effacer envoyé par SSH (caractère 127, DEL) efface aussi' {
        $script:touches = [Collections.Queue]@((Touche 'a' 65), (Touche 'b' 66), (Touche ([char]127) 0), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Lire-Suite '' | Should BeExactly 'a'
    }
    It 'Effacer sur une ligne vide ne plante pas' {
        $script:touches = [Collections.Queue]@((Touche ([char]127) 0), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Lire-Suite '' | Should BeExactly ''
    }
}

Describe 'F3 maintenue = dicter, F4 = voix (20/11)' {
    function Touche([char]$c, [int]$cle) { New-Object ConsoleKeyInfo $c, ([Enum]::ToObject([ConsoleKey], $cle)), $false, $false, $false }
    Mock Write-Host {}
    It 'F3 ajoute le texte dit à la ligne, et rien ne part avant Entrée' {
        $script:touches = [Collections.Queue]@((Touche 'a' 65), (Touche ([char]0) 114), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Mock Dicter { 'quelle heure est-il' }
        Lire-Suite '' | Should BeExactly 'a quelle heure est-il'
        Assert-MockCalled Dicter -Times 1 -Exactly
    }
    It 'on peut corriger le texte dicté au clavier avant Entrée' {
        $script:touches = [Collections.Queue]@((Touche ([char]0) 114), (Touche ([char]8) 8), (Touche ([char]8) 8), (Touche 'X' 88), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Mock Dicter { 'bonjour' }
        Lire-Suite '' | Should BeExactly 'bonjoX'
    }
    It 'F4 sur la ligne bascule la voix sans perdre ce qui est tapé' {
        $script:touches = [Collections.Queue]@((Touche 'o' 79), (Touche ([char]0) 115), (Touche 'k' 75), (Touche "`r" 13))
        Mock Lire-Touche { $script:touches.Dequeue() }
        Mock Basculer-Lecture {}
        Lire-Suite '' | Should BeExactly 'ok'
        Assert-MockCalled Basculer-Lecture -Times 1 -Exactly
    }
}
Describe 'Dicter (F3) : ce que l''oreille a entendu (20/11)' {
    Mock Write-Host {}
    It 'Dicter sans micro : rien n''est inventé, la raison est dite' {
        $script:oreille = $null; $script:raisonSansMicro = 'test'
        Dicter | Should BeExactly ''
    }
    It 'Dicter : ENREGISTRE, F3 relâchée -> STOP, puis le texte entendu' {
        Mock Oreille-Disponible { $true }
        $script:envoyes = New-Object Collections.ArrayList
        Mock Envoyer-Oreille { [void]$script:envoyes.Add($c) }
        Mock Touche-F3-Enfoncee { $false }
        Mock Touches-En-Attente { $false }
        Mock Ligne-Oreille { 'ENTENDU ouvre le bloc-notes' }
        Dicter | Should BeExactly 'ouvre le bloc-notes'
        ($script:envoyes -join ',') | Should Be 'ENREGISTRE,STOP'
    }
    It 'Dicter : « RIEN » (pas de parole) -> chaîne vide' {
        Mock Oreille-Disponible { $true }; Mock Envoyer-Oreille {}; Mock Touche-F3-Enfoncee { $false }; Mock Touches-En-Attente { $false }
        Mock Ligne-Oreille { 'RIEN' }
        $script:oreillePrete = $true
        Dicter | Should BeExactly ''
    }
}
Describe 'Voix allumée / coupée en mots (20/11)' {
    Mock Write-Host {}
    It 'commande en mots : « active ta voix » allume, « coupe la voix » coupe, sans basculer au hasard' {
        Mock Basculer-Lecture { $script:lectureActive = -not $script:lectureActive }
        $script:lectureActive = $false
        Commande-Voix 'active ta voix' | Should Be $true;  $script:lectureActive | Should Be $true
        Commande-Voix 'oota remets la voix stp' | Should Be $true; $script:lectureActive | Should Be $true   # déjà allumée : reste allumée
        Commande-Voix 'coupe la voix' | Should Be $true;   $script:lectureActive | Should Be $false
        Commande-Voix '!voix' | Should Be $true;           $script:lectureActive | Should Be $true
        Commande-Voix 'coupe le son' | Should Be $false
        Commande-Voix 'active le wifi' | Should Be $false
    }
}

Describe 'Commandes directes : une tâche simple en quelques secondes, sans modèle (20/11 au soir)' {
    $cas = @(
        @('Parfait OOTA. Tu peux me désactiver la connexion de mon ordinateur ?', 'wifi-deconnecter', ''),
        @("Ok, ce n'est pas ce que j'ai demandé, j'ai demandé que tu me désactives le wifi de mon ordinateur.", 'wifi-deconnecter', ''),
        @('Je vois que tu as désactivé mon wifi sur mon ordinateur actuel. Je veux que tu le réactive.', 'wifi-connecter', ''),
        @("Ce n'est pas vrai, tu n'as pas réactivé le Wi-Fi. Merci de bien faire votre travail.", 'wifi-connecter', ''),
        @('En fait, quand je te dis « réactive la connexion », ça veut dire « reconnecte-toi » au wifi qui a le numéro de D8C6.', 'wifi-connecter', 'D8C6'),
        @('reconnecte toi au wifi Bayte_2', 'wifi-connecter', 'Bayte_2'),
        @('est-ce que je suis connecté ?', 'wifi', 'etat'), @('je suis bien connecté a internet ?', 'wifi', 'etat'),   # n°228 : l'état, pas la liste des réseaux
        @('coupe le son', 'muet', 'on'), @('remets le son', 'muet', 'off'), @('monte le son', 'volume', '+10'), @('mets le son à 30', 'volume', '30'),
        @('active le bluetooth', 'bluetooth', 'on'), @('luminosité à 40', 'luminosite', '40'), @('mets le mode sombre', 'theme', 'sombre')
    )
    foreach ($c in $cas) {
        It "« $($c[0]) » -> $($c[1]) $($c[2])" {
            $r = Commande-Directe $c[0]
            $r | Should Not BeNullOrEmpty
            $r.params.action | Should Be $c[1]
            [string]$r.params.valeur | Should Be $c[2]
        }
    }
    foreach ($q in 'comment désactiver le wifi sur mon téléphone ?', 'coupe le wifi à 22h', 'tu serais capable de couper le wifi ?', "Je sais que tu as des accès, tu l'as déjà fait une autre fois.", "désactive le point d'accès mobile", 'quel est le meilleur fournisseur internet ?', 'baisse le son de la vidéo', 'ouvre le bloc-notes') {
        It "« $q » suit le chemin habituel (pas de commande directe)" { Commande-Directe $q | Should BeNullOrEmpty }
    }
    It '« maintenant tu le réactives » juste après avoir coupé le Wi-Fi = se reconnecter' {
        $script:derniereCommandeDirecte = 'wifi-deconnecter'
        try { (Commande-Directe 'maintenant tu le réactives').params.action | Should Be 'wifi-connecter' } finally { $script:derniereCommandeDirecte = '' }
    }
    It 'la réponse dit ce que l''outil a VÉRIFIÉ : réussite' {
        $r = [pscustomobject]@{ ok = $true; simule = $false; sortie = "Wi-Fi : déconnecté -> connecté à « Box »`nOK : vérifié, le PC est connecté à « Box »." }
        $t = Reponse-Commande-Directe $r
        $t | Should Match "^C'est fait"
        $t | Should Match 'connecté à « Box »'
    }
    It '19:38 : l''outil dit ÉCHEC -> oOTA ne peut pas dire « c''est fait »' {
        $r = [pscustomobject]@{ ok = $false; simule = $false; sortie = "ÉCHEC : toujours pas connecté après 15 s (réseau essayé : « Box », état : déconnecté)." }
        $t = Reponse-Commande-Directe $r
        $t | Should Match "pas réussi"
        $t | Should Match 'toujours pas connecté'
        $t | Should Not Match "C'est fait|réussi\b.*!|est réactivé"
    }
    It 'déjà dans l''état demandé : dit tel quel' {
        $r = [pscustomobject]@{ ok = $true; simule = $false; sortie = "Wi-Fi : déjà connecté à « Box »`nOK : vérifié, le PC est connecté." }
        Reponse-Commande-Directe $r | Should Match "déjà fait"
    }
}

Describe 'Point 1 : c''est l''outil qui dit si c''est fait, pas le modèle (20/11 au soir)' {
    It '19:38 : sortie « aucun profil… déconnecté » + modèle « c''est réussi » -> oOTA ne le dit pas' {
        $sortie = "Il n'existe aucun profil «  » affecté à l'interface spécifiée.`nÉtat                  : déconnecté"
        $t = Reponse-Selon-Outil "Voilà, mon capitaine ! Le Wi-Fi est réactivé sur ton ordinateur. C'est réussi." $sortie
        $t | Should Match "je ne peux pas te dire que c'est fait"
        $t | Should Match 'déconnecté'
        $t | Should Not Match 'réactivé sur ton'
    }
    It 'l''outil a écrit « OK : … » -> la réponse du modèle est gardée' {
        $t = "C'est fait, le volume est à 50 %."
        Reponse-Selon-Outil $t "Volume : 30 % -> 50 %`nOK : réglage modifié et vérifié." | Should BeExactly $t
    }
    It '« déjà réglé » compte comme confirmé' { Verdict-Outil "Thème : sombre -> sombre`n(déjà réglé ainsi, ou réglage inchangé)" | Should Be 'ok' }
    It 'ÉCHEC est un échec' { Verdict-Outil "ÉCHEC : toujours pas connecté" | Should Be 'echec' }
    It 'sans action (lecture seule), rien n''est changé' { Reponse-Selon-Outil "Voilà la liste." $null | Should BeExactly 'Voilà la liste.' }
    It 'le modèle ne prétend pas que c''est fait -> gardé tel quel' {
        $t = "Je n'ai pas pu me reconnecter : le réseau est hors de portée."
        Reponse-Selon-Outil $t "État : déconnecté" | Should BeExactly $t
    }
    It 'outils.json : TOUS les outils qui modifient le PC déclarent leur verdict' {
        @(Lire-Outils | Where-Object { $_.modifie_pc -and -not $_.verdict } | ForEach-Object nom) | Should BeNullOrEmpty
    }
    It 'le mot de réussite déclaré par chaque outil existe bien dans son script (sinon la règle accuserait à tort)' {
        foreach ($o in @(Lire-Outils | Where-Object { $_.verdict_ok })) {
            $f = (@($o.commande) | Where-Object { $_ -match '\.(ps1|py)$' } | Select-Object -First 1) -replace '\{fiches\}', $dossierFiches -replace '\{projet\}', $projet
            $source = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)
            $mots = @([regex]::Matches(($o.verdict_ok -replace '\\s\*|\\b|\(\?m\)|\^', ' ' -replace '\\\(|\\\)', '|'), "[A-ZÉÈÀ][A-Za-zÉÈÀéèêàç' ]{2,}") | ForEach-Object { $_.Value.Trim() } | Where-Object { $_.Length -ge 4 })
            foreach ($m in $mots) { $source.Contains($m) | Should Be $true }
        }
    }
    $verites = @(
        @('fermer_programme', "PAS FERMÉ : firefox est encore ouvert (2 processus).", "C'est fait, Firefox est bien fermé.", $false),
        @('fermer_programme', "FERMÉ : firefox (3 processus), vérifié : plus aucun ne tourne.", "C'est fait, Firefox est fermé.", $true),
        @('fermer_programme', "REFUS : « explorer » est un programme dont Windows a besoin.", "Voilà, j'ai fermé l'explorateur.", $false),
        @('ranger_photos', "RIEN À RANGER : aucune photo ni vidéo dans « C:\x ».", "C'est fait, tes photos sont bien rangées.", $false),
        @('ranger_photos', "FAIT : 120 fichiers copiés et vérifiés dans « C:\y » ; original intact.", "C'est fait, 120 photos rangées.", $true),
        @('site_local', "LANCÉ ET VÉRIFIÉ : le site x marche sur http://127.0.0.1:8000.", "C'est fait, ton site est lancé.", $true),
        @('site_local', "PAS ARRÊTÉ : le port 8000 est tenu par nginx.", "Voilà, le site est arrêté.", $false),
        @('rappels', "C'est noté (vérifié dans le Planificateur de tâches) : demain à 9h, appeler Paul.", "C'est fait, rappel créé.", $true),
        @('ouvrir_sur_pc', "PAS TROUVÉ dans la carte : « zz ».", "Voilà, c'est ouvert.", $false),
        @('installer_logiciel', "TERMINÉ : installé avec succès.", "C'est fait, VLC est installé.", $true)
    )
    foreach ($v in $verites) {
        It "$($v[0]) : « $($v[1].Substring(0, [Math]::Min(40, $v[1].Length)))… » -> $(if ($v[3]) { 'réponse gardée' } else { 'pas de « c''est fait »' })" {
            $motif = [string](Lire-Outils | Where-Object nom -eq $v[0]).verdict_ok
            $t = Reponse-Selon-Outil $v[2] $v[1] $motif
            if ($v[3]) { $t | Should BeExactly $v[2] } else { $t | Should Match "je ne peux pas te dire que c'est fait" }
        }
    }
}

Describe 'n°2 : la réponse précédente est notée mot pour mot (20/11 au soir)' {
    It '« note les 5 choses que tu m''as proposées dans un bloc-notes » = noter la réponse précédente' {
        Est-Noter-Reponse "Tu vois la liste de ces 5 choses que tu m'as proposé ? Tu peux les noter dans un bloc note et tu me dis où est-ce que se trouve ce bloc note ?" | Should Be $true
    }
    It '« note-le dans un fichier » aussi ; « retiens ça » non (c''est la mémoire)' {
        Est-Noter-Reponse 'note-le dans un fichier texte' | Should Be $true
        Est-Noter-Reponse 'retiens ça dans ta mémoire' | Should Be $false
        Est-Noter-Reponse 'ouvre le bloc-notes' | Should Be $false
    }
    It 'Goose reçoit la réponse précédente, mot pour mot, quand on en parle' {
        $historique = Nouvel-Historique @(@('user', 'que faire ?'), @('assistant', '1. !retiens <info> 2. Partage tes fichiers'))
        $a = Annexe-Reponse-Precedente 'mets ta liste dans un document Word'
        $a | Should Match '!retiens <info> 2\. Partage tes fichiers'
        Annexe-Reponse-Precedente 'ouvre Word' | Should BeNullOrEmpty
    }
}

Describe 'Arrêter oOTA pendant qu''elle travaille : Échap / « stop » (20/11)' {
    It 'les mots qui arrêtent' {
        foreach ($t in 'stop', 'STOP !', 'oota stop', 'arrête', 'arrete-toi', 'arrête tout', 'laisse tomber', 'annule', 'stooop', 'stop oota') { $t -match $reMotStop | Should Be $true }
    }
    It 'une vraie demande qui contient « arrête » ou « stop » n''arrête rien' {
        foreach ($t in 'arrête le wifi', 'comment arrêter de fumer ?', 'stop motion c''est quoi', 'arrête l''ordinateur à 22 h') { $t -match $reMotStop | Should Be $false }
    }
    It 'Verifier-Arret lève l''arrêt seulement quand il est demandé' {
        $global:ootaArret.demande = $false; { Verifier-Arret } | Should Not Throw
        $global:ootaArret.demande = $true
        try { { Verifier-Arret } | Should Throw 'arrêt demandé' } finally { $global:ootaArret.demande = $false }
    }
    It 'une réponse d''Ollama qui se fait attendre est coupée tout de suite par « stop » (avant : jusqu''à 10 min)' {
        Mock Write-Host {}
        $ecoute = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), 0; $ecoute.Start()   # Ollama qui ne répond jamais
        $ancienneApi = $api; $global:ootaArret.demande = $false
        $minuteur = [powershell]::Create(); [void]$minuteur.AddScript({ param($s) Start-Sleep -Milliseconds 800; $s.demande = $true; $sw = [Diagnostics.Stopwatch]::StartNew(); while ($sw.Elapsed.TotalSeconds -lt 10) { try { if ($s.req) { $s.req.Abort() } } catch {}; Start-Sleep -Milliseconds 100 } }).AddArgument($global:ootaArret)
        $ar = $minuteur.BeginInvoke()   # comme le veilleur : drapeau + Abort de toute requête, même partie juste après « stop »
        try {
            $api = "http://127.0.0.1:$($ecoute.LocalEndpoint.Port)"
            $sw = [Diagnostics.Stopwatch]::StartNew(); $erreur = $null
            try { [void](Repondre @(@{ role = 'user'; content = 'bonjour' }) 'qwen3.5:4b-32k') } catch { $erreur = $_.Exception }
            $erreur -is [OperationCanceledException] | Should Be $true
            $sw.Elapsed.TotalSeconds | Should BeLessThan 5
        } finally { $api = $ancienneApi; $global:ootaArret.demande = $false; $global:ootaArret.req = $null; try { $minuteur.Stop(); $minuteur.Dispose() } catch {}; $ecoute.Stop() }
    }
    It 'après l''arrêt, la demande suivante n''est pas coupée d''avance, et ce qui a été tapé pendant le travail revient sur la ligne' {
        $global:ootaArret.demande = $true; $global:ootaArret.avance = 'ouvre le bloc-notes'; $script:veilleurAr = $null
        Arreter-Veilleur
        $global:ootaArret.demande | Should Be $false
        $script:arretVoulu | Should Be $true
        $script:texteAvance | Should Be 'ouvre le bloc-notes'
        $script:texteAvance = ''
    }
    It 'conseil.ps1 s''arrête aussi (son attente lit le même drapeau)' {
        [IO.File]::ReadAllText((Join-Path $projet 'conseil.ps1')) -match 'ootaArret\.demande' | Should Be $true
    }
}

Describe '« Toi : » revient tout de suite après une réponse (20/11)' {
    It 'Prechauffer-Tri rend la main même si Ollama tarde à répondre (avant : 13,6 s d''attente)' {
        $ecoute = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), 0; $ecoute.Start()   # accepte la connexion, ne répond jamais
        $ancienneApi = $api
        try {
            $api = "http://127.0.0.1:$($ecoute.LocalEndpoint.Port)"; $script:prechauffe = $null
            $sw = [Diagnostics.Stopwatch]::StartNew(); Prechauffer-Tri
            $sw.Elapsed.TotalSeconds | Should BeLessThan 2
        } finally { $api = $ancienneApi; try { $script:prechauffePs.Stop() } catch {}; $ecoute.Stop() }
    }
    It 'Ollama est appelé par 127.0.0.1, jamais « localhost » (2 s perdues par connexion)' {
        foreach ($f in 'assistant.ps1', 'conseil.ps1', 'lancer.ps1', 'outils\auto-evolution.ps1', 'tableau-de-bord\serveur.ps1') {
            [IO.File]::ReadAllText((Join-Path $projet $f)) -match 'localhost:11434' | Should Be $false
        }
    }
}

Describe 'Suites de conversation (règles)' {
    It '« et dans mes documents ? » est une suite' { 'et dans mes documents ?' -match $reSuite | Should Be $true }
    It '« ok vas-y lance le » est une suite' { 'ok vas-y lance le' -match $reSuite | Should Be $true }
    # (« quelle heure est-il ? » compte comme une suite à cause du « il » : sans danger, la réécriture recopie la question)
    It '« combien de jeux j''ai ? » n''est pas une suite' { "combien de jeux j'ai ?" -match $reSuite | Should Be $false }
    It '« tu as pu voir ? » est une relance' { 'tu as pu voir ?' -match $reRelance | Should Be $true }
}

Describe 'Question-Autonome (réponse du modèle imposée)' {
    It '16/11 : « et dans mes documents ? » reprend la demande d''avant avec le détail changé' {
        $historique = Nouvel-Historique @(@('user', "c'est quoi les 3 plus gros fichier dans mes telechargement ?"), @('assistant', 'Les 3 plus gros fichiers dans tes Téléchargements sont : …'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = "C'est quoi les 3 plus gros fichiers dans mes documents ?" } } }
        Question-Autonome 'et dans mes documents ?' | Should Be "C'est quoi les 3 plus gros fichiers dans mes documents ?"
    }
    It '28/11 soir : une réécriture qui perd les nombres de la question (la question d''avant à la place) est refusée' {
        $historique = Nouvel-Historique @(@('user', 'je suis bien connecté a internet ?'), @('assistant', 'WiFi : On, connecté à « La_Fibre ».'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = 'Je suis bien connecté à internet ?' } } }
        Question-Autonome 'et ça fait combien 19,99 ttc en ht avec la tva a 20' | Should Be 'et ça fait combien 19,99 ttc en ht avec la tva a 20'
    }
    It '16/11 : une réécriture qui invente un sujet (« le jeu du serpent ») est refusée' {
        $historique = Nouvel-Historique @(@('user', 'est ce que mon site oota-v2 marche en ce moment ?'), @('assistant', 'Ton site oota-v2 marche, code HTTP 200.'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = 'ok lance le jeu du serpent' } } }
        Question-Autonome 'ok vas-y lance le' | Should Be 'ok vas-y lance le'
    }
    It 'une réécriture qui reprend le sujet de la conversation est gardée' {
        $historique = Nouvel-Historique @(@('user', 'est ce que mon site oota-v2 marche en ce moment ?'), @('assistant', 'Ton site oota-v2 marche, code HTTP 200.'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = 'lance le site oota-v2' } } }
        Question-Autonome 'ok vas-y lance le' | Should Be 'lance le site oota-v2'
    }
    It '22/11 (en vrai) : « et dans mon ancien pc ya quoi comme dossiers ? » n''est pas remplacé par la demande d''avant' {
        $historique = Nouvel-Historique @(@('user', "c'est quoi les 3 plus gros fichiers dans mes téléchargements ?"), @('assistant', 'Voici les 3 plus gros fichiers dans tes téléchargements : …'))
        Mock Envoyer { [pscustomobject]@{ message = @{ content = "c'est quoi les 3 plus gros fichiers dans mes téléchargements ?" } } }
        Question-Autonome 'et dans mon ancien pc ya quoi comme dossiers ?' | Should Be 'et dans mon ancien pc ya quoi comme dossiers ?'
        Question-Autonome 'et dans mon ancien pc ?' | Should Be 'et dans mon ancien pc ?'   # réécriture qui a perdu le lieu : refusée
    }
    It 'sans conversation, la question reste telle quelle (pas d''appel au modèle)' {
        $historique = Nouvel-Historique @()
        Mock Envoyer { throw 'ne doit pas être appelé' }
        Question-Autonome 'et dans mes documents ?' | Should Be 'et dans mes documents ?'
    }
}

Describe 'Accord à une question d''oOTA (Reponse-Acceptee)' {
    It '« oui » après « je lance l''installation ? » fait la proposition d''oOTA (passe coordination 04/12)' {
        # 04/12/2026 : quand oOTA propose elle-même l'action dans sa question (« je lance l'installation ? »), un « oui » fait
        # CETTE proposition, pas la reconstruction de la demande d'avant. Le résultat installe VLC de la même façon (Goose a tout le fil).
        $historique = Nouvel-Historique @(@('user', 'tu serais capable d''installer VLC ?'), @('assistant', 'Oui, il faut winget, il est là. Je lance l''installation ?'))
        $r = Reponse-Acceptee 'oui'
        $r | Should Match 'lance l''installation'
        $r | Should Match 'fais exactement ce que tu avais proposé'
    }
    It '20/11 : « vasy explique moi » choisit dans la proposition d''oOTA (pas une explication du mot « vas-y »)' {
        $historique = Nouvel-Historique @(@('user', 'tu penses pouvoir refaire le jeu du serpent ?'), @('assistant', 'Bien sûr ! Tu veux que je commence par le code ou tu préfères que je t''explique comment ça fonctionne d''abord ?'))
        $r = Reponse-Acceptee 'vasy explique moi'
        $r | Should Match '^explique moi \('
        $r | Should Match 'refaire le jeu du serpent'
        Sans-Annexes $r | Should Be 'explique moi'
    }
    It '20/11 : « ok super » n''est pas un choix' {
        $historique = Nouvel-Historique @(@('user', 'x'), @('assistant', 'Tu veux la recette ?'))
        Reponse-Acceptee 'ok super' | Should BeNullOrEmpty
    }
    It '« oui » sans question d''oOTA juste avant : rien' {
        $historique = Nouvel-Historique @(@('user', 'salut'), @('assistant', 'Salut mon capitaine.'))
        Reponse-Acceptee 'oui' | Should BeNullOrEmpty
    }
}

Describe 'Décision importante demandée (Decision-Demandee)' {
    It 'une question sur une suppression remonte à l''utilisateur' { Decision-Demandee 'Je supprime le dossier data ? Confirme-moi.' | Should Be $true }
    It '15/11 : un constat avec « mot de passe » ne bloque pas la tâche' { Decision-Demandee "J'ai repéré que .env.local contient un mauvais mot de passe. Je le corrige et je lance la suite." | Should Be $false }
}

Describe 'Micro indisponible : oOTA dit pourquoi (17/11, F2 muet)' {
    It 'voix coupée par OOTA_SANS_VOIX : la raison est donnée, rien n''est lancé' {
        $ancien = $env:OOTA_SANS_VOIX; $ancienSsh = $env:SSH_CONNECTION
        # Demarrer-Oreille est après le « return » du chargement des fonctions : on la lit dans assistant.ps1 (AST)
        $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $projet 'assistant.ps1'), [ref]$null, [ref]$null)
        Invoke-Expression ($ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Demarrer-Oreille' }, $true).Extent.Text)
        try {
            $env:OOTA_SANS_VOIX = '1'; $env:SSH_CONNECTION = $null; $script:oreille = $null; $script:raisonSansMicro = ''
            Demarrer-Oreille
            $script:oreille | Should BeNullOrEmpty
            $script:raisonSansMicro | Should Match 'OOTA_SANS_VOIX'
        } finally { $env:OOTA_SANS_VOIX = $ancien; $env:SSH_CONNECTION = $ancienSsh }
    }
}
