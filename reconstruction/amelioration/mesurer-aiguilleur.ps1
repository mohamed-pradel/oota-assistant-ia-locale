# Idée n°50 (18/11/2026) : mesure un modèle sur les exemples témoins de l'aiguillage (jamais vus à l'entraînement),
# avec EXACTEMENT la requête d'oOTA (Classer : vraie consigne, schéma JSON, think=false, temperature 0).
#   .\mesurer-aiguilleur.ps1 -Modele qwen3.5:4b-32k [-Fichier donnees\exemples-temoin.jsonl] [-Brut]
param([Parameter(Mandatory)][string]$Modele, [string]$Fichier = '', [switch]$Brut, [switch]$AvecFilet)
$ici = Split-Path -Parent $MyInvocation.MyCommand.Path
$projet = Split-Path $ici
if (-not $Fichier) { $Fichier = Join-Path $ici 'donnees\exemples-temoin.jsonl' }
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_mesurer_aiguilleur.json'
$retour = Get-Location
. (Join-Path $projet 'assistant.ps1')
Set-Location $retour
$modeleRapide = $Modele; $modeleAiguilleur = $Modele
$script:derniere = $null
$ok = 0; $okType = 0; $n = 0; $t0 = Get-Date
foreach ($ligne in [IO.File]::ReadAllLines($Fichier, [Text.Encoding]::UTF8)) {
    $x = $ligne | ConvertFrom-Json; $n++
    # piste 2 (19/11) : une suite de conversation est classée avec sa demande précédente, comme dans oOTA
    $script:derniere = if ($x.precedente) { [pscustomobject]@{ Question = $x.precedente; Type = $x.precedente_type } } else { $null }
    $r = Classer $x.demande
    # 19/11 : avec -AvecFilet, le résultat passe aussi par la vérification du programme (Corriger-Type-Simple), comme dans oOTA
    # 20/11 (idée n°54) : + les vérifications de la fiche et le sujet complété par les mots-clés, dans le même ordre que dans oOTA
    if ($AvecFilet) { $r = Completer-Sujet (Accorder-Fiche (Corriger-Type-Simple $r $x.demande) $x.demande) $x.demande $x.demande }
    $bon = ($r.type -eq $x.type) -and ($r.fiche -eq $x.fiche) -and (($x.type -ne 'expert') -or ($r.sujet -eq $x.sujet))
    if ($bon) { $ok++ }; if ($r.type -eq $x.type) { $okType++ }
    if (-not $bon) { Write-Host ("  raté : {0} -> {1}/{2}/{3} (attendu {4}/{5}/{6})" -f $x.demande, $r.type, $r.fiche, $r.sujet, $x.type, $x.fiche, $x.sujet) }
}
Write-Host ("{0} : {1}/{2} justes (type seul : {3}/{2}) en {4:N0} s" -f $Modele, $ok, $n, $okType, ((Get-Date) - $t0).TotalSeconds)
if ($Brut) {
    $schema = @{ type = 'object'; required = @('type','sujet','complexe','documents','fiche');
        properties = @{ type = @{ type = 'string'; enum = @('simple','recent','expert','important','action') };
                        sujet = @{ type = 'string'; enum = @('aucun','code','maths','redaction','explication') };
                        complexe = @{ type = 'boolean' }; documents = @{ type = 'boolean' };
                        fiche = @{ type = 'string'; enum = @(@('aucune') + @((Fiches).Nom)) } } }
    $r = Envoyer @{ model = $Modele; stream = $false; think = $false; format = $schema
        messages = @(@{ role = 'system'; content = (Consigne-Classer @(Fiches)) }, @{ role = 'user'; content = 'ferme firefox' })
        options = @{ num_ctx = $ctxRapide; temperature = 0; num_predict = 100 } } 120
    Write-Host "réponse brute : $($r.message.content)"
}
