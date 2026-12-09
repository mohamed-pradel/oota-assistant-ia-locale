# Rappels et tâches régulières d'oOTA (idée n°24, 17/11/2026).
#
#   rappels.ps1 -Action ajouter -Texte "appeler le garage" -Quand "demain à 9h"            -> rappel (fenêtre à l'heure dite)
#   rappels.ps1 -Action ajouter -Texte "quel temps fait-il à Lyon ?" -Quand "tous les jours à 8h" -Type demande
#                                                                     -> oOTA répond à la demande à l'heure dite, réponse affichée
#   rappels.ps1 -Action liste | supprimer -Id <n> | analyser -Quand "..." (comprendre la date, sans rien créer)
#   -Simuler : dit ce qui serait créé, sans rien créer.
#
# Pourquoi une tâche planifiée Windows : le rappel sonne même si oOTA est fermée, et rattrape l'heure si le PC était éteint
# (StartWhenAvailable). Une tâche « à ton nom, sans droits élevés » ne demande pas les droits administrateur (comme le bilan du soir).
# La date est comprise par CE script (règles fixes), jamais devinée par le modèle : le 4B recopie seulement l'expression.
# Données : %LOCALAPPDATA%\oOTA\rappels.json ; réponses des tâches régulières : %LOCALAPPDATA%\oOTA\rappels\.
# Arguments aussi par position (outil d'oOTA : action texte quand type ; pour supprimer : action numéro), car oOTA enlève un
# paramètre vide, ce qui casserait un « -Texte » sans valeur.
param([Parameter(Position = 0)][ValidateSet('ajouter', 'liste', 'supprimer', 'analyser', 'sonner')][string]$Action = 'liste',
      [Parameter(Position = 1)][string]$Texte = '', [Parameter(Position = 2)][string]$Quand = '', [Parameter(Position = 3)][string]$Type = 'rappel',
      [string]$Id = '', [switch]$Simuler, [string]$Maintenant = '')
if ($Type -notin 'rappel', 'demande') { $Type = 'rappel' }
if ($Action -eq 'supprimer' -and -not $Id -and $Texte -match '^\D*(\d+)\D*$') { $Id = $Matches[1] }   # un numéro ; sinon des mots ou « dernier » (n°224, plus bas)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$dossierDonnees = Join-Path $env:LOCALAPPDATA 'oOTA'
$fichier = if ($env:OOTA_RAPPELS) { $env:OOTA_RAPPELS } else { Join-Path $dossierDonnees 'rappels.json' }
$prefixe = if ($env:OOTA_RAPPELS_PREFIXE) { $env:OOTA_RAPPELS_PREFIXE } else { 'oOTA - rappel ' }   # tests : un autre nom, pour ne jamais toucher un vrai rappel
$maintenantD = if ($Maintenant) { [datetime]::Parse($Maintenant, [Globalization.CultureInfo]::InvariantCulture) } else { Get-Date }

function Sans-Accents([string]$t) { (($t.Normalize([Text.NormalizationForm]::FormD).ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' }) -join '').ToLower() }

$joursNoms = [ordered]@{ lundi = 'Monday'; mardi = 'Tuesday'; mercredi = 'Wednesday'; jeudi = 'Thursday'; vendredi = 'Friday'; samedi = 'Saturday'; dimanche = 'Sunday' }
$moisNoms = @{ janvier = 1; fevrier = 2; mars = 3; avril = 4; mai = 5; juin = 6; juillet = 7; aout = 8; septembre = 9; octobre = 10; novembre = 11; decembre = 12 }

# Comprendre une expression de temps en français -> début + répétition. Renvoie $null si rien de sûr.
function Analyser-Quand([string]$quand, [datetime]$now) {
    $q = ' ' + ((Sans-Accents $quand) -replace "[’']", ' ' -replace '\s+', ' ') + ' '
    $r = [ordered]@{ debut = $null; repetition = 'une-fois'; jours = @(); minutes = 0; lisible = '' }
    # heure : « 18h », « 18 h 30 », « 18:30 », « 9h05 », midi / minuit ; matin / soir sans heure : 9 h / 20 h
    $h = $null; $mn = 0
    if ($q -match '\b(\d{1,2})\s*(?:h|heures?|:)\s*(\d{2})?\b') { $h = [int]$Matches[1]; if ($Matches[2]) { $mn = [int]$Matches[2] } }
    elseif ($q -match '\bmidi\b') { $h = 12 } elseif ($q -match '\bminuit\b') { $h = 0 }
    if ($null -ne $h -and $q -match '\b(soir|apres-midi|aprem)\b' -and $h -lt 12) { $h += 12 }
    if ($null -eq $h -and $q -match '\bmatin\b') { $h = 9 } elseif ($null -eq $h -and $q -match '\bsoir\b') { $h = 20 } elseif ($null -eq $h -and $q -match '\bapres-midi\b') { $h = 14 }
    if ($null -ne $h -and ($h -gt 23 -or $mn -gt 59)) { return $null }

    # 28/11/2026 (contrôle de généralisation g14) : « dans une demi heure » -> « je ne comprends pas », puis Goose (170 s).
    # Les fractions d'heure courantes : demi-heure, quart d'heure, trois quarts d'heure.
    if ($q -match "\bdans (une |un )?(demi|quart|trois quarts?)[- ]?d?.?heure\b") {
        $mins = switch -regex ($Matches[2]) { '^demi' { 30 } '^trois' { 45 } default { 15 } }
        $r.debut = $now.AddMinutes($mins)
        $r.lisible = "le $($r.debut.ToString('dd/MM/yyyy')) à $($r.debut.ToString('HH')) h $($r.debut.ToString('mm'))"
        return [pscustomobject]$r
    }
    if ($q -match '\b(tous les|toutes les) (\d+|deux|trois|quatre) (jours?|semaines?)\b') { return $null }   # pas géré : mieux vaut le dire que « tous les jours »
    # « dans 20 minutes », « dans 2 h », « dans 1 heure et demie »
    if ($q -match '\bdans (\d+|une?|deux|trois|quatre|cinq|dix|quinze|trente) ?(secondes?|s|minutes?|min|mn|heures?|h|jours?)\b(?: et demie?)?') {
        $nb = switch ($Matches[1]) { { $_ -match '^\d+$' } { [int]$_ } 'un' { 1 } 'une' { 1 } 'deux' { 2 } 'trois' { 3 } 'quatre' { 4 } 'cinq' { 5 } 'dix' { 10 } 'quinze' { 15 } 'trente' { 30 } }
        $u = $Matches[2]
        $r.debut = if ($u -match '^s') { $now.AddSeconds($nb) } elseif ($u -match '^(m)') { $now.AddMinutes($nb) } elseif ($u -match '^j') { $now.AddDays($nb) } else { $now.AddHours($nb) }
        if ($u -match '^j' -and $null -ne $h) { $r.debut = $r.debut.Date.AddHours($h).AddMinutes($mn) }
        if ($q -match 'et demie' -and $u -notmatch '^j') { $r.debut = $r.debut.AddMinutes(30) }
        $r.lisible = "le $($r.debut.ToString('dd/MM/yyyy')) à $($r.debut.ToString('HH')) h $($r.debut.ToString('mm'))"
        return [pscustomobject]$r
    }
    # « toutes les 30 minutes », « toutes les heures », « toutes les 2 heures »
    if ($q -match '\btoutes les (\d+ )?(minutes?|min|heures?|h)\b') {
        $nb = if ($Matches[1]) { [int]$Matches[1].Trim() } else { 1 }
        $r.minutes = if ($Matches[2] -match '^m') { $nb } else { $nb * 60 }
        if ($r.minutes -lt 5) { return $null }   # pas plus souvent que toutes les 5 minutes
        $r.repetition = 'intervalle'; $r.debut = $now.AddMinutes($r.minutes)
        $r.lisible = "toutes les $(if ($r.minutes % 60) { "$($r.minutes) minutes" } elseif ($r.minutes -eq 60) { 'heures' } else { "$($r.minutes / 60) heures" }), à partir de $($r.debut.ToString('HH')) h $($r.debut.ToString('mm'))"
        return [pscustomobject]$r
    }
    $jours = @($joursNoms.Keys | Where-Object { $q -match "\b$($_)s?\b" })
    if ($q -match '\ben semaine\b|du lundi au vendredi|jours ouvr') { $jours = @('lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi') }
    $regulier = $q -match '\b(tous les|toutes les|chaque)\b|\ben semaine\b|du lundi au vendredi|jours ouvr'
    if ($null -eq $h) { if ($regulier -or $jours.Count -or $q -match '\b(demain|apres-demain|le \d)') { $h = 9 } else { return $null } }   # « demain » sans heure = 9 h

    if ($regulier -and $jours.Count) {
        $r.repetition = 'semaine'; $r.jours = $jours
    } elseif ($regulier -and $q -match '\b(jours?|matins?|soirs?|midis?|nuits?)\b') {
        $r.repetition = 'jour'
    } elseif ($regulier -and $q -match '\bsemaines?\b') {
        $r.repetition = 'semaine'; $r.jours = @(($joursNoms.Keys | Where-Object { $joursNoms[$_] -eq $now.DayOfWeek.ToString() }))
    } elseif ($regulier) { return $null }
    $base = $now.Date.AddHours($h).AddMinutes($mn)
    if ($r.repetition -eq 'une-fois') {
        if ($q -match '\bapres-demain\b') { $base = $base.AddDays(2) }
        elseif ($q -match '\bdemain\b') { $base = $base.AddDays(1) }
        elseif ($q -match '\ble (\d{1,2})(?:er)?\b(?:[/.](\d{1,2})(?:[/.](\d{2,4}))?| (janvier|fevrier|mars|avril|mai|juin|juillet|aout|septembre|octobre|novembre|decembre)(?: (\d{4}))?)?') {
            $sansMois = -not $Matches[2] -and -not $Matches[4]
            $jj = [int]$Matches[1]; $mm = if ($Matches[2]) { [int]$Matches[2] } elseif ($Matches[4]) { $moisNoms[$Matches[4]] } else { $now.Month }
            $aa = if ($Matches[3]) { [int]$Matches[3] } elseif ($Matches[5]) { [int]$Matches[5] } else { $now.Year }; if ($aa -lt 100) { $aa += 2000 }
            try { $base = (Get-Date -Year $aa -Month $mm -Day $jj).Date.AddHours($h).AddMinutes($mn) } catch { return $null }
            if ($base -lt $now -and -not $Matches[3] -and -not $Matches[5]) { $base = if ($sansMois) { $base.AddMonths(1) } else { $base.AddYears(1) } }
        }
        elseif ($jours.Count) {
            $cible = [DayOfWeek]$joursNoms[$jours[0]]; $n = 0
            while ($base.DayOfWeek -ne $cible -or $base -le $now) { $base = $base.AddDays(1); $n++; if ($n -gt 8) { break } }
        }
        elseif ($base -le $now) { $base = $base.AddDays(1) }   # « à 9 h » déjà passé aujourd'hui -> demain
        if ($base -le $now) { return $null }
        $r.lisible = "le $($base.ToString('dd/MM/yyyy')) à $($base.ToString('HH')) h $($base.ToString('mm'))"
    } else {
        if ($base -le $now) { $base = $base.AddDays(1) }
        if ($r.repetition -eq 'semaine') {   # premier jour demandé à partir d'aujourd'hui
            $voulus = @($r.jours | ForEach-Object { $joursNoms[$_] })
            for ($n = 0; $n -lt 8 -and $voulus -notcontains $base.DayOfWeek.ToString(); $n++) { $base = $base.AddDays(1) }
        }
        $quandL = if ($r.repetition -eq 'jour') { 'tous les jours' } else { "chaque $($r.jours -join ', ')" }
        $r.lisible = "$quandL à $($base.ToString('HH')) h $($base.ToString('mm'))"
    }
    $r.debut = $base
    return [pscustomobject]$r
}

function Lire-Rappels { if (Test-Path $fichier) { @([IO.File]::ReadAllText($fichier, [Text.Encoding]::UTF8) | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_ -and $_.id }) } else { @() } }
function Ecrire-Rappels($liste) {
    New-Item -ItemType Directory -Force (Split-Path $fichier) | Out-Null
    $l = @($liste | Where-Object { $_ -and $_.id })   # PowerShell 5.1 : une liste vide ne s'écrit pas « [] » toute seule
    [IO.File]::WriteAllText($fichier, $(if ($l.Count) { ConvertTo-Json -InputObject $l -Depth 5 } else { '[]' }), (New-Object Text.UTF8Encoding $false))
}
function Afficher($r) { "[$($r.id)] $(if ($r.type -eq 'demande') { 'demande à oOTA' } else { 'rappel' }) : « $($r.texte) » — $($r.lisible)" }

switch ($Action) {
    'analyser' {
        $a = Analyser-Quand $Quand $maintenantD
        if (-not $a) { "PAS COMPRIS : « $Quand ». Exemples : « dans 20 minutes », « demain à 9h », « lundi à 14h30 », « tous les jours à 8h », « chaque lundi à 9h », « toutes les 2 heures »."; exit 1 }
        $a | ConvertTo-Json -Compress
    }
    'liste' {
        $l = @(Lire-Rappels)
        if (-not $l.Count) { 'Aucun rappel ni tâche régulière.'; break }
        "$($l.Count) rappel(s) / tâche(s) régulière(s) :"; foreach ($r in $l) { Afficher $r }
    }
    'ajouter' {
        if (-not $Texte.Trim()) { 'ÉCHEC : il manque le texte du rappel (ce dont il faut se souvenir).'; exit 1 }
        $a = Analyser-Quand $Quand $maintenantD
        if (-not $a) { "ÉCHEC, rien n'a été créé : je ne comprends pas « $Quand ». Exemples : « dans 20 minutes », « demain à 9h », « lundi à 14h30 », « tous les jours à 8h », « chaque lundi à 9h », « toutes les 2 heures »."; exit 1 }
        $l = @(Lire-Rappels)
        $nouvelId = [string](1 + [int]((@($l | ForEach-Object { [int]$_.id }) + 0 | Measure-Object -Maximum).Maximum))
        $r = [pscustomobject]@{ id = $nouvelId; type = $Type; texte = $Texte.Trim(); quand = $Quand; lisible = $a.lisible; repetition = $a.repetition
                                debut = $a.debut.ToString('s'); cree = $maintenantD.ToString('s') }
        if ($Simuler) { "(simulation) Je créerais : $(Afficher $r)"; break }
        $script = $PSCommandPath
        $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`" -Action sonner -Id $nouvelId"
        $decl = switch ($a.repetition) {
            'jour' { New-ScheduledTaskTrigger -Daily -At $a.debut }
            'semaine' { New-ScheduledTaskTrigger -Weekly -At $a.debut -DaysOfWeek @($a.jours | ForEach-Object { $joursNoms[$_] }) }
            'intervalle' { New-ScheduledTaskTrigger -Once -At $a.debut -RepetitionInterval (New-TimeSpan -Minutes $a.minutes) -RepetitionDuration (New-TimeSpan -Days 3650) }
            default { New-ScheduledTaskTrigger -Once -At $a.debut }
        }
        $reg = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
        $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
        Register-ScheduledTask -TaskName "$prefixe$nouvelId" -Action $act -Trigger $decl -Settings $reg -Principal $principal -Description "oOTA : $($r.texte)" -Force | Out-Null
        if (-not (Get-ScheduledTask -TaskName "$prefixe$nouvelId" -ErrorAction SilentlyContinue)) { "ÉCHEC : la tâche planifiée n'a pas été créée."; exit 1 }
        Ecrire-Rappels (@($l) + $r)
        "C'est noté (vérifié dans le Planificateur de tâches) : $(Afficher $r)."
    }
    'supprimer' {
        $l = @(Lire-Rappels)
        # 23/11/2026 (test en vrai, n°224) : « en fait annule ce rappel » juste après l'avoir créé -> « Quel numéro veux-tu annuler ? »,
        # puis Goose 4 min qui a conclu à tort « il n'a jamais été créé ». Sans numéro : « dernier » (ou « ce rappel ») = le dernier
        # créé ; sinon les mots du rappel (« sortir le linge »). Plusieurs possibles : on le dit, rien n'est supprimé.
        # 29/11/2026 (mesure finale) : « supprime celui pour appeler le proprio » -> « celui » faisait prendre le DERNIER rappel, et
        # « proprio » ne trouvait pas « propriétaire ». Les mots passent d'abord : le rappel qui en partage le plus (mot entier ou mêmes
        # 5 premières lettres) est choisi ; « dernier / ce / celui » ne sert que s'il n'y a aucun mot, ou si aucun rappel ne correspond.
        if (-not $Id -and $l.Count) {
            $t = Sans-Accents $Texte
            $vides = 'rappel', 'rappels', 'les', 'des', 'une', 'pour', 'mon', 'mes', 'celui', 'celle', 'dernier', 'derniere', 'aussi', 'vide', 'supprime', 'supprimer', 'enleve', 'enlever', 'efface', 'effacer', 'annule', 'annuler', 'retire', 'retirer', 'vire', 'virer', 'qui', 'que', 'est', 'aux', 'avec', 'sur', 'dans', 'stp'
            $mots = @([regex]::Matches($t, '[a-z0-9]{3,}') | ForEach-Object { $_.Value } | Where-Object { $_ -notin $vides })
            $deictique = -not $t.Trim() -or $t -match '\b(dernier|derniere|ce|cet|celui|celui-la|ca|vide)\b'
            $c = @()
            if ($mots.Count) {
                $scores = foreach ($r0 in $l) {
                    $motsR = @([regex]::Matches((Sans-Accents "$($r0.texte) $($r0.quand)"), '[a-z0-9]{3,}') | ForEach-Object { $_.Value })
                    $n = @($mots | Where-Object { $m0 = $_; @($motsR | Where-Object { $_ -eq $m0 -or ($m0.Length -ge 5 -and $_.Length -ge 5 -and $_.Substring(0, 5) -eq $m0.Substring(0, 5)) }).Count }).Count
                    [pscustomobject]@{ r = $r0; n = $n }
                }
                $meilleur = ($scores | Measure-Object n -Maximum).Maximum
                if ($meilleur -gt 0) { $c = @($scores | Where-Object { $_.n -eq $meilleur } | ForEach-Object { $_.r }) }
            }
            if ($c.Count -eq 1) { $Id = [string]$c[0].id }
            elseif ($c.Count -gt 1) { "À PRÉCISER : plusieurs rappels correspondent à « $Texte » : $(($c | ForEach-Object { Afficher $_ }) -join ' ; '). Rien n'a été supprimé."; exit 1 }
            elseif ($deictique -and -not $mots.Count) { $Id = [string](@($l | Sort-Object { [int]$_.id }) | Select-Object -Last 1).id }
            elseif ($mots.Count) { "ÉCHEC : aucun rappel ne parle de « $Texte ». Rappels : $(($l | ForEach-Object { Afficher $_ }) -join ' ; '). Rien n'a été supprimé."; exit 1 }
        }
        $r = $l | Where-Object { $_.id -eq $Id }
        if (-not $r) { "ÉCHEC : pas de rappel n° $Id. $(if ($l.Count) { 'Rappels : ' + (($l | ForEach-Object { Afficher $_ }) -join ' ; ') } else { 'Aucun rappel.' })"; exit 1 }
        if ($Simuler) { "(simulation) Je supprimerais : $(Afficher $r)"; break }
        Unregister-ScheduledTask -TaskName "$prefixe$Id" -Confirm:$false -ErrorAction SilentlyContinue
        Ecrire-Rappels @($l | Where-Object { $_.id -ne $Id })
        # 20/11/2026 (point 1 : l'outil dit lui-même si c'est fait) : la tâche planifiée et la liste sont relues
        if ((Get-ScheduledTask -TaskName "$prefixe$Id" -ErrorAction SilentlyContinue) -or @(Lire-Rappels | Where-Object { $_.id -eq $Id }).Count) { "ÉCHEC : le rappel n° $Id existe encore dans le Planificateur de tâches ou dans la liste."; exit 1 }
        "Supprimé (vérifié dans le Planificateur de tâches) : $(Afficher $r)."
    }
    'sonner' {
        $l = @(Lire-Rappels); $r = $l | Where-Object { $_.id -eq $Id }
        if (-not $r) { Unregister-ScheduledTask -TaskName "$prefixe$Id" -Confirm:$false -ErrorAction SilentlyContinue; exit 0 }   # rappel effacé à la main
        $message = "Rappel : $($r.texte)"
        if ($r.type -eq 'demande') {
            # oOTA répond à la demande, comme si l'utilisateur la tapait (les garde-fous restent : permission avant de supprimer…)
            $sortieF = Join-Path $dossierDonnees "rappels\$Id-$(Get-Date -Format 'yyyyMMdd_HHmm').txt"
            New-Item -ItemType Directory -Force (Split-Path $sortieF) | Out-Null
            $assistant = Join-Path (Split-Path $PSScriptRoot) 'assistant.ps1'
            $env:OOTA_SANS_WT = '1'
            $rep = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $assistant -Question $r.texte 2>&1 | ForEach-Object { "$_" }) -join "`n"
            $rep = ($rep -replace '\x1b\[[0-9;]*m', '').Trim()
            [IO.File]::WriteAllText($sortieF, "Demande : $($r.texte)`n`n$rep", (New-Object Text.UTF8Encoding $true))
            $court = ($rep -split "`n" | Where-Object { $_ -notmatch '^\s*\(|^===' } | Select-Object -Last 12) -join "`n"
            if ($court.Length -gt 900) { $court = $court.Substring($court.Length - 900) }
            $message = "Tâche régulière : $($r.texte)`n`n$court`n`n(réponse complète : $sortieF)"
        }
        if ($env:OOTA_RAPPEL_SANS_FENETRE) { "FENÊTRE : $message" } else {   # tests : le message est écrit au lieu d'ouvrir la fenêtre
        try { [Media.SystemSounds]::Exclamation.Play() } catch {}
        if (-not ('OotaNs.Rappel' -as [type])) { Add-Type -Namespace OotaNs -Name Rappel -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int MessageBoxW(IntPtr h, string t, string c, uint type);' }
        # au premier plan, sans délai : reste à l'écran jusqu'au clic (0x40 info, 0x1000 système, 0x10000 premier plan, 0x40000 au-dessus)
        [void][OotaNs.Rappel]::MessageBoxW([IntPtr]::Zero, $message, "oOTA ($(Get-Date -Format 'HH:mm'))", [uint32](0x40 -bor 0x1000 -bor 0x10000 -bor 0x40000))
        }
        if ($r.repetition -eq 'une-fois') {   # rappel unique : fini après avoir sonné
            Unregister-ScheduledTask -TaskName "$prefixe$Id" -Confirm:$false -ErrorAction SilentlyContinue
            Ecrire-Rappels @(Lire-Rappels | Where-Object { $_.id -ne $Id })
        }
    }
}
