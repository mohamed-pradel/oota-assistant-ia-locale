# Mise en veille du PC sur secteur, sans droits administrateur.
#   veille.ps1 desactiver   -> plus de veille ni de veille prolongée sur secteur (le PC travaille toute la nuit)
#   veille.ps1 reactiver    -> valeurs d'origine de ce PC (veille 15 min, veille prolongée 180 min)
#   veille.ps1 verifier     -> affiche l'état actuel
param([Parameter(Position = 0)][ValidateSet('desactiver', 'reactiver', 'verifier')][string]$Action = 'verifier')

function Etat {
    $l = powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE | Select-String 'courant alternatif|AC Power Setting'
    $hex = if ($l) { ($l[0].Line -split ':')[-1].Trim() } else { '' }
    if ($hex -match '^0x') { $min = [Convert]::ToInt32($hex, 16) / 60; if ($min -eq 0) { 'jamais' } else { "après $min min" } } else { 'inconnu' }
}

$avant = Etat
switch ($Action) {
    'desactiver' { powercfg /change standby-timeout-ac 0; powercfg /change hibernate-timeout-ac 0 }
    'reactiver'  { powercfg /change standby-timeout-ac 15; powercfg /change hibernate-timeout-ac 180 }
}
$apres = Etat
if ($Action -eq 'verifier') { "Veille sur secteur : $apres" ; exit 0 }
"Veille sur secteur : Avant -> Après : $avant -> $apres"
$attendu = if ($Action -eq 'desactiver') { 'jamais' } else { 'après 15 min' }
if ($apres -eq $attendu) { 'OK : réglage modifié et vérifié.' } else { "ÉCHEC : la veille est « $apres » au lieu de « $attendu »." }
