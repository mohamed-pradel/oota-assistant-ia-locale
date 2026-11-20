# Écrit les consignes de l'aiguilleur (longue et courte) là où entrainer-aiguilleur.py les lit (idée n°50, 19/11/2026).
# À relancer quand une fiche est ajoutée ou que Consigne-Classer change : l'entraînement doit voir EXACTEMENT la consigne d'oOTA.
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_ecrire_consignes.json'
$retour = Get-Location
. (Join-Path (Split-Path $ici) 'assistant.ps1')
Set-Location $retour
$travail = Join-Path $env:LOCALAPPDATA 'oOTA\entrainement'
$enc = New-Object Text.UTF8Encoding $false
$liste = @(Fiches)
foreach ($c in @(@('consigne-classer.txt', (Consigne-Classer $liste)), @('consigne-classer-courte.txt', (Consigne-Classer-Courte $liste)), @('consigne-classer-moyenne.txt', (Consigne-Classer-Moyenne $liste)))) {
    [IO.File]::WriteAllText((Join-Path $travail $c[0]), ($c[1] -replace "`r`n", "`n"), $enc)
    Write-Host ("{0} : {1} caractères" -f $c[0], $c[1].Length)
}
