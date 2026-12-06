# Tests : une liste qui recopie ses propres éléments (03/12/2026, bilan du soir). « donne-moi 35 noms d'animaux, un par ligne, avec
# leur continent » -> 35 lignes, mais les 9 mêmes animaux 4 fois, affichés comme une bonne réponse. Le code compte les éléments
# différents (Liste-En-Boucle) et fait refaire la liste une fois (Reprendre-Liste-En-Boucle), réponse du modèle imposée (Mock Repondre).
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_liste_boucle.json'
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

$script:animaux9 = @('Léopard - Afrique', 'Loutre - Europe', 'Phoque - Antarctique', 'Lémure - Afrique', 'Buffle - Afrique', 'Caiman - Amérique', 'Kangourou - Australie', 'Orang-outan - Asie', 'Hippopotame - Afrique')
function Liste-Numerotee($elements) { $k = 0; "Mon capitaine, voici la liste :`n`n" + ((@($elements) | ForEach-Object { $k++; "$k. $_  " }) -join "`n") }

Describe 'Liste en boucle : repérée par le code' {
    It 'la réponse du 02/12 (35 lignes, 9 animaux différents) est en boucle ; les 9 différents sont rendus dans l''ordre' {
        $boucle = @(); for ($i = 0; $i -lt 35; $i++) { $boucle += $script:animaux9[$i % 9] }
        $d = Liste-En-Boucle (Liste-Numerotee $boucle)
        $d | Should Not BeNullOrEmpty
        @($d).Count | Should Be 9
        @($d)[0] | Should Be 'Léopard - Afrique'
    }
    It 'une liste saine, une liste courte ou un seul doublon : pas en boucle' {
        Liste-En-Boucle (Liste-Numerotee @('Lion', 'Tigre', 'Ours', 'Loup', 'Renard', 'Aigle', 'Requin', 'Koala')) | Should BeNullOrEmpty
        Liste-En-Boucle (Liste-Numerotee @('Lion', 'Lion', 'Lion')) | Should BeNullOrEmpty
        Liste-En-Boucle (Liste-Numerotee @('Lion', 'Tigre', 'Ours', 'Loup', 'Renard', 'Lion', 'Requin', 'Koala')) | Should BeNullOrEmpty
        Liste-En-Boucle 'Mon capitaine, il fait beau aujourd''hui.' | Should BeNullOrEmpty
    }
    It 'les puces et le gras comptent aussi (« - **Léopard** » = « 1. Léopard »)' {
        $t = "- **Chat**`n- Chien`n- **Chat**`n- Chien`n- Chat`n- Chien`n- Lapin`n- chien"
        @(Liste-En-Boucle $t).Count | Should Be 3
    }
}

Describe 'Liste en boucle : refaite une fois, sans doublon (modèle simulé)' {
    $boucle = @(); for ($i = 0; $i -lt 35; $i++) { $boucle += $script:animaux9[$i % 9] }
    $repBoucle = Liste-Numerotee $boucle
    $msgs = @(@{ role = 'system'; content = 'Tu es oOTA.' }, @{ role = 'user'; content = 'donne-moi 35 noms d''animaux, un par ligne, avec leur continent' })
    It 'la reprise demande le nombre voulu, tous différents, et sa réponse saine est gardée' {
        $saine = Liste-Numerotee (1..35 | ForEach-Object { "Animal$_ - Afrique" })
        Mock Noter { }
        Mock Repondre { $script:consigneVue = [string]$messages[-1].content; $saine }
        $r = Reprendre-Liste-En-Boucle $msgs[-1].content $msgs 'qwen3:8b' $repBoucle $true
        $r | Should Be $saine
        $script:consigneVue | Should Match 'exactement 35 éléments'
        $script:consigneVue | Should Match 'TOUS DIFFÉRENTS'
        $script:consigneVue | Should Match 'Hippopotame - Afrique'
        Assert-MockCalled Repondre -Times 1 -Exactly -Scope It
    }
    It 'si la reprise boucle encore : seulement les éléments différents, et oOTA le dit' {
        Mock Noter { }
        Mock Repondre { $repBoucle }
        $r = Reprendre-Liste-En-Boucle $msgs[-1].content $msgs 'qwen3:8b' $repBoucle $true
        $r | Should Match 'les 9 éléments différents'
        $r | Should Match 'je n.ai pas gardé les doublons'
        ([regex]::Matches($r, 'Léopard')).Count | Should Be 1
    }
    It 'une liste saine n''appelle pas le modèle une 2e fois' {
        Mock Repondre { 'ne doit pas servir' }
        $ok = Liste-Numerotee @('Lion', 'Tigre', 'Ours', 'Loup', 'Renard', 'Aigle', 'Requin', 'Koala')
        Reprendre-Liste-En-Boucle 'donne 8 animaux' $msgs 'qwen3:8b' $ok $true | Should Be $ok
        Assert-MockCalled Repondre -Times 0 -Exactly -Scope It
    }
}
