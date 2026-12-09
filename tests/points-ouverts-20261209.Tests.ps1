# Points ouverts de A_AMELIORER.md traités le 09/12/2026. Sans IA.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_tests_points_ouverts.json'
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
$ancienDossier = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $ancienDossier

Describe 'Faits stables : réponse directe, ni Internet ni 14B' {
    It 'capitale, différence, à quoi ça sert = stable' {
        Savoir-Stable "c'est quoi la capitale de l'Australie ?" | Should Be $true
        Savoir-Stable "c'est quoi la différence entre un SSD et un disque dur ?" | Should Be $true
        Savoir-Stable "à quoi sert le DNS ?" | Should Be $true
    }
    It 'recherche demandée, fait récent ou question sur soi = pas stable' {
        Savoir-Stable "cherche sur Internet la capitale du Kazakhstan" | Should Be $false
        Savoir-Stable "quelle est la différence de prix aujourd'hui entre deux forfaits ?" | Should Be $false
        Savoir-Stable "à quoi sert mon ordinateur ?" | Should Be $false
    }
}
Describe 'Correcteur : nom + infinitif = participe passé' {
    It 'dérangement occasionner -> occasionné ; accords en genre et en nombre' {
        Corriger-Nom-Infinitif 'Excusez le dérangement occasionner.' | Should Be 'Excusez le dérangement occasionné.'
        Corriger-Nom-Infinitif 'Les perturbations occasionner par la grève.' | Should Be 'Les perturbations occasionnées par la grève.'
        Corriger-Nom-Infinitif 'Une modification apporter à la page.' | Should Be 'Une modification apportée à la page.'
    }
    It 'un nom ou une phrase correcte ne change pas' {
        Corriger-Nom-Infinitif 'Le dernier hiver est long.' | Should Be 'Le dernier hiver est long.'
        Corriger-Nom-Infinitif 'Le changement arrive demain.' | Should Be 'Le changement arrive demain.'
    }
}
Describe 'Consigne des faits : dire quand la liste manque' {
    It 'la consigne de réponse web interdit de compléter de mémoire' {
        (Consigne-Forme-Web 'quels sont les villes du Maroc') | Should Match 'Je n.ai pas trouvé'
    }
}
