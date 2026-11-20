# Idée n°50 (18/11/2026) : fait tourner UNE séance d'entraînement et la relance si elle plante.
# Lancé (caché) par lancer-seance-entrainement.ps1 ; ne pas lancer à la main.
# Pourquoi : le 18/11 à 8 h 42 et 9 h 49, le pilote NVIDIA a été réinitialisé par Windows (événement nvlddmkm 153, « TDR » :
# une opération de la carte a dépassé le délai permis) ; le processus Python est mort sans un mot et la séance de 5 h n'a rien fait.
# Ici : après une fin anormale, la cause est écrite dans entrainement.log et la séance reprend à la dernière sauvegarde.
param([double]$Heures = 5, [int]$MaxRelances = 6)
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$travail = Join-Path $env:LOCALAPPDATA 'oOTA\entrainement'
$py = Join-Path $travail 'venv\Scripts\python.exe'
$journal = Join-Path $travail 'entrainement.log'
$couper = Join-Path $travail 'COUPER'          # posé par arreter-seance-entrainement.ps1 -ToutDeSuite : ne pas relancer
$etat = Join-Path $travail 'adaptateur\etat.json'
function Ecrire-Journal([string]$t) { Add-Content $journal ((Get-Date -Format 'HH:mm:ss ') + $t) -Encoding UTF8 }
# Après la fin du processus : 'fin' (arrêt voulu, séance ou entraînement fini) ou 'plantage' (à relancer).
function Decider-Suite([string[]]$NouvellesLignes, [bool]$Coupe, [bool]$Fini) {
    if ($Coupe -or $Fini) { return 'fin' }
    if (@($NouvellesLignes) -match 'arrêt demandé|séance finie|entraînement fini') { return 'fin' }
    return 'plantage'
}
if ($MyInvocation.InvocationName -eq '.') { return }   # chargé par un test : fonctions seulement
if (Test-Path $couper) { Remove-Item $couper -Force }
$fin = (Get-Date).AddHours($Heures)
$relances = 0
while ($true) {
    $reste = ($fin - (Get-Date)).TotalHours
    if ($reste -lt 0.25) { break }
    # Libérer la carte : décharger les modèles d'Ollama (sinon l'entraînement déborde en mémoire vive et devient 2x plus lent)
    foreach ($m in @((Invoke-RestMethod 'http://localhost:11434/api/ps' -TimeoutSec 5 -ErrorAction SilentlyContinue).models)) {
        if ($m.name) { & ollama stop $m.name | Out-Null }
    }
    $env:OOTA_EPOQUES = '1'; $env:OOTA_HEURES = ('{0:0.00}' -f $reste).Replace(',', '.'); $env:PYTHONIOENCODING = 'utf-8'
    $avant = @(Get-Content $journal -Encoding UTF8 -ErrorAction SilentlyContinue).Count
    $depart = Get-Date
    $p = Start-Process $py -ArgumentList "`"$(Join-Path $ici 'entrainer-aiguilleur.py')`" entrainer" -WorkingDirectory $ici `
        -WindowStyle Hidden -PassThru -RedirectStandardError (Join-Path $travail 'seance-erreurs.txt')
    $p.WaitForExit()
    $coupe = Test-Path $couper
    if ($coupe) { Remove-Item $couper -Force; Ecrire-Journal 'séance coupée à la main (-ToutDeSuite) : pas de relance' }
    $nouvelles = @(Get-Content $journal -Encoding UTF8 -ErrorAction SilentlyContinue | Select-Object -Skip $avant)
    $fini = [bool]((Test-Path $etat) -and (Get-Content $etat -Raw | ConvertFrom-Json).fini)
    if ((Decider-Suite $nouvelles $coupe $fini) -eq 'fin') { break }
    # Fin anormale : chercher la cause
    $tdr = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'nvlddmkm'; StartTime = $depart } -ErrorAction SilentlyContinue)
    $cause = if ($tdr) { "pilote de la carte graphique réinitialisé par Windows à $($tdr[0].TimeCreated.ToString('HH:mm:ss')) (TDR, nvlddmkm $($tdr[0].Id))" }
             else { "processus Python arrêté (code $($p.ExitCode)) ; dernières lignes d'erreur : " + ((Get-Content (Join-Path $travail 'seance-erreurs.txt') -Tail 2 -Encoding UTF8) -join ' / ') }
    $relances++
    if ($relances -gt $MaxRelances) { Ecrire-Journal "PLANTAGE : $cause. $MaxRelances relances déjà faites : séance abandonnée"; break }
    Ecrire-Journal "PLANTAGE : $cause. Relance $relances/$MaxRelances dans 60 s depuis la dernière sauvegarde"
    Start-Sleep 60
}
