# Suites de tâche (ex-banc-suites.ps1, 16/11/2026) : la conversation « installe oOTA-v2 » rejouée phrase par phrase, SANS IA.
# La décision « suite de la tâche / état réel / autre chose » est prise par des règles (Suite-De-Tache) : pas besoin du modèle.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_suites.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

function Preparer([object[]]$messages, [switch]$SansTache) {
    $h = New-Object System.Collections.ArrayList
    foreach ($m in $messages) { [void]$h.Add($m) }
    $script:historique = $h
    $script:tache = if ($SansTache) { $null } else {
        [ordered]@{ objectif = "tu peux débuter le téléchargement et l'installation du projet oota-v2 qui se trouve sur un de mes projets github"
                    fiche = 'installer-un-projet'; debut = (Get-Date).AddMinutes(-40).ToString('o'); maj = (Get-Date).AddMinutes(-2).ToString('o')
                    feuVert = $true; derniere = "MariaDB est installé. Je continue en installant les certificats ?"; dossier = 'C:\Projets\oOTA-v2'
                    etapes = 4; fini = $false; indexHisto = [math]::Max(0, $h.Count - 2) }   # comme Charger-Conversation
    }
}
$histoTache = @(
    @{ role = 'user'; content = "tu peut tebuter le telechargment et l'instalation du projet oota-v2 qui ce trouve sur un de mes projet github" },
    @{ role = 'assistant'; content = "Mon capitaine, MariaDB est installé, mais la base ne répond pas encore. Je continue en installant les certificats ?"; source = 'pc' })
$histoErreur = $histoTache + @(@{ role = 'assistant'; content = "(Erreur technique : ta demande « ok continu ton travaille » n'a pas abouti : Impossible de se connecter au serveur distant)" })
$histoAutre = @(@{ role = 'user'; content = 'Quelle est la capitale du Canada ?' }, @{ role = 'assistant'; content = "Mon capitaine, c'est Ottawa." })
$histoDessert = $histoTache + @(@{ role = 'user'; content = 'tu me donnes une idée de dessert ?' }, @{ role = 'assistant'; content = "Mon capitaine, une tarte aux pommes ! Tu veux la recette ?" })

Describe 'Une phrase de suite reprend la tâche en cours (phrases réelles, avec leurs fautes)' {
    $cas = @(
        @('ok go', $histoTache, 'continuer'), @('oui fai ça', $histoTache, 'continuer'), @('ok fait ça', $histoTache, 'continuer'),
        @('ok fait comme ça', $histoTache, 'continuer'), @('Vasy, as-tu le feu vert pour tout ?', $histoTache, 'continuer'),
        @('oui fait ce que tu a a faire pour lancer projet, tu a mon feu vert', $histoTache, 'continuer'),
        @('ok continu ton travaille', $histoTache, 'continuer'),
        @("ok, juste une qestion tu est bien entrian de faire l'instalation du projet oota-v2 ?", $histoTache, 'etat'),
        @('alore ça a donner quoi ?', $histoTache, 'etat'),
        @('ressaye faut trouver une solution', $histoErreur, 'continuer'), @('retest', $histoErreur, 'continuer'),
        @("continue l'instlation du projet oota-v2", $histoErreur, 'continuer'),
        @("Qu'est-ce qui te bloque dans le projet oota-v2 ?", $histoErreur, 'etat'),
        @('comment je peut te debloquer', $histoErreur, 'etat'))
    foreach ($c in $cas) {
        It "« $($c[0]) » -> $($c[2])" { Preparer $c[1]; Suite-De-Tache $c[0] | Should Be $c[2] }
    }
}

Describe 'Ce qui ne doit PAS reprendre la tâche' {
    It 'une nouvelle question pendant une tâche' { Preparer $histoTache; Suite-De-Tache 'Quelle est la capitale du Canada ?' | Should BeNullOrEmpty }
    It '« ok » sans tâche en cours' { Preparer $histoAutre -SansTache; Suite-De-Tache 'ok' | Should BeNullOrEmpty }
    It '« ok » qui répond à une autre question (le dessert)' { Preparer $histoDessert; Suite-De-Tache 'ok' | Should BeNullOrEmpty }
    # 22/11/2026, test en vrai : « je le désinstalle ? » puis « oui » -> reprenait une vieille tâche (GTA 6)
    It '« oui » à « je le désinstalle ? » (question d''un outil, sans rapport avec la tâche)' {
        Preparer ($histoTache + @(@{ role = 'user'; content = 'désinstalle sumatrapdf' }, @{ role = 'assistant'; content = "Mon capitaine, je vais désinstaller SumatraPDF : je le désinstalle ?"; source = 'pc' }))
        Suite-De-Tache 'oui' | Should BeNullOrEmpty
        $script:accordAttendu = $true; Preparer $histoTache
        try { Suite-De-Tache 'oui' | Should BeNullOrEmpty } finally { $script:accordAttendu = $false }
    }
    # 29/11/2026 (mesure finale) : oOTA relancée entre les deux messages (accordAttendu perdu), question d'accord qui partage des mots avec la tâche
    It '« vas-y » à la question d''accord écrite par le code, même sans accordAttendu et avec des mots communs à la tâche' {
        $script:accordAttendu = $false
        Preparer ($histoTache + @(@{ role = 'user'; content = 'renomme les fichiers du projet' }, @{ role = 'assistant'; content = "Mon capitaine, je vais renommer les fichiers du projet. Ça ne se défait pas facilement : je le fais ?"; source = 'pc' }))
        Suite-De-Tache 'vas-y' | Should BeNullOrEmpty
        Preparer ($histoTache + @(@{ role = 'assistant'; content = "Mon capitaine, voici exactement ce que je vais faire (rien n'est encore fait) : compresser 7 fichier(s) du projet. Je lance ?"; source = 'pc' }))
        Suite-De-Tache 'oui vas y' | Should BeNullOrEmpty
    }
    It 'une tâche de plus de 12 h ne revient pas' {
        Preparer $histoTache; $script:tache.maj = (Get-Date).AddHours(-13).ToString('o')
        Suite-De-Tache 'continue' | Should BeNullOrEmpty
    }
}

Describe 'Tâche marquée finie à tort (16/11)' {
    It '« ça ne marche toujours pas » rouvre la tâche' {
        Preparer $histoTache; $script:tache.fini = $true
        Suite-De-Tache 'ça marche toujours pas' | Out-Null
        $script:tache.fini | Should Be $false
        $script:tache.derniere | Should Match "ce n'est pas fini"
    }
}

Describe 'Sans tâche : le tri envoie au bon endroit' {
    It 'point 24 : installer oota-v2 depuis GitHub -> fiche installer-un-projet (pas github-mes-depots)' {
        Preparer @() -SansTache
        (Trier-Rapide "tu peut tebuter le telechargment et l'instalation du projet oota-v2 qui ce trouve sur un de mes projet github").fiche | Should Be 'installer-un-projet'
    }
    # (« continue l'instlation du projet oota-v2 » sans tâche est trié par l'IA : reste dans banc-suites.ps1)
    It 'point 40 : « oota-v2 » n''est pas réécrit en « oOTA » (pris pour oOTA elle-même)' {
        Nom-oOTA "continue l'instlation du projet oota-v2" | Should Match 'oota-v2'
        Nom-oOTA 'installe OOTA-V2' | Should Match 'OOTA-V2'
    }
}

Describe 'Point 13 : une relance part de ce qui est déjà fait, au lieu de tout refaire' {
    $longue = "Mon capitaine, j'ai cloné le dépôt dans C:\Projets\oOTA-v2, installé PHP 8.3 et composer, lancé composer install sans erreur. " + ('Détail. ' * 40) + "Il reste à créer la base MariaDB."
    $histo = @(@{ role = 'user'; content = 'installe le projet oota-v2' }, @{ role = 'assistant'; content = $longue; source = 'pc' })
    It 'la relance donne à Goose la réponse d''avant (même longue, sa fin comprise) et demande de partir de là' {
        Preparer $histo -SansTache
        $c = Contexte-Goose "installe le projet oota-v2 (relance : l'utilisateur attend toujours la réponse ; vérifie d'abord ce qui est déjà fait, puis termine)"
        $c | Should Match 'déjà été fait'
        $c | Should Match 'Il reste à créer la base MariaDB'
        $c | Should Match 'ne refais pas ce qui est déjà fait'
        $c | Should Not Match "n'en parle pas"
    }
    It 'un message d''erreur technique n''est pas pris pour ce qui a été fait' {
        Preparer ($histo + @(@{ role = 'assistant'; content = '(Erreur technique : ta demande n''a pas abouti)' })) -SansTache
        Contexte-Goose "installe le projet oota-v2 (relance : l'utilisateur attend toujours la réponse ; vérifie d'abord ce qui est déjà fait, puis termine)" | Should Match 'Il reste à créer la base MariaDB'
    }
    It 'une demande normale garde le fil « déjà traité » habituel' {
        Preparer $histo -SansTache
        Contexte-Goose 'quelle heure est-il ?' | Should Match 'DÉJÀ traités'
    }
    It 'Question-Autonome transforme bien « alors ? » en relance reconnue par Contexte-Goose' {
        Preparer $histo -SansTache
        Contexte-Goose (Question-Autonome 'alors ?') | Should Match 'déjà été fait'
    }
}
