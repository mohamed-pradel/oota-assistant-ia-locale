# Contrôle de généralisation (23/11/2026, demande de l'utilisateur). À chaque session de test EN VRAI, on tire 5 demandes déjà
# corrigées mais dites avec d'AUTRES MOTS (amelioration\controle-generalisation.json), et on les rejoue seulement en FIN de session
# (outils\essai-comme-utilisateur.ps1 -Ouvrir / -Dire / -Fermer). Un raté = la correction d'avant était trop locale :
# revoir la méthode (règle plus générale) au lieu d'ajouter une fonction de plus.
# Usage :
#   amelioration\controle-generalisation.ps1 -Tirer [-Nombre 5]       5 cas pas encore joués (sinon les plus anciens), phrases + quoi vérifier
#   amelioration\controle-generalisation.ps1 -Preparer                crée le dossier d'essai (Documents\essai generalisation)
#   amelioration\controle-generalisation.ps1 -Noter g08 reussi|rate ['remarque']
#   amelioration\controle-generalisation.ps1 -Bilan                   taux de réussite et cas usés
#   amelioration\controle-generalisation.ps1 -Nettoyer                efface le dossier d'essai
# Un cas est « usé » (écarté) dès qu'une de ses phrases apparaît dans tests\ ou dans un banc : oOTA l'a alors déjà vue.
[CmdletBinding(DefaultParameterSetName = 'Tirer')]
param(
    [Parameter(ParameterSetName = 'Tirer')][switch]$Tirer,
    [Parameter(ParameterSetName = 'Tirer')][int]$Nombre = 5,
    [Parameter(ParameterSetName = 'Preparer', Mandatory = $true)][switch]$Preparer,
    [Parameter(ParameterSetName = 'Noter', Mandatory = $true)][switch]$Noter,
    [Parameter(ParameterSetName = 'Noter', Position = 0)][string]$Cas,
    [Parameter(ParameterSetName = 'Noter', Position = 1)][ValidateSet('reussi', 'rate')][string]$Resultat,
    [Parameter(ParameterSetName = 'Noter', Position = 2)][string]$Remarque = '',
    [Parameter(ParameterSetName = 'Bilan', Mandatory = $true)][switch]$Bilan,
    [Parameter(ParameterSetName = 'Nettoyer', Mandatory = $true)][switch]$Nettoyer
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ici = $PSScriptRoot; $projet = Split-Path $ici
$fichierCas = if ($env:OOTA_GENERALISATION_CAS) { $env:OOTA_GENERALISATION_CAS } else { Join-Path $ici 'controle-generalisation.json' }
$historique = if ($env:OOTA_GENERALISATION_HISTO) { $env:OOTA_GENERALISATION_HISTO } else { Join-Path $ici 'rapports\historique-generalisation.csv' }
$dossierEssai = if ($env:OOTA_GENERALISATION_DOSSIER) { $env:OOTA_GENERALISATION_DOSSIER } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'essai generalisation' }

function Lire-Cas { @((Get-Content $fichierCas -Raw -Encoding UTF8 | ConvertFrom-Json).cas) }
function Normaliser([string]$t) { ($t.ToLowerInvariant() -replace [string][char]0x2019, "'" -replace '\s+', ' ').Trim() }
# texte de tout ce qu'oOTA a déjà « vu » en test : tests\ et bancs (pas ce fichier-ci)
function Texte-Vu {
    $f = @(Get-ChildItem (Join-Path $projet 'tests') -File -Include *.ps1, *.json, *.py -Recurse -ErrorAction SilentlyContinue) +
         @(Get-ChildItem $ici -File -Filter 'banc*' -ErrorAction SilentlyContinue)
    Normaliser (($f | ForEach-Object { try { Get-Content $_.FullName -Raw -Encoding UTF8 } catch { '' } }) -join "`n")
}
function Cas-Uses($liste, [string]$vu) { @($liste | Where-Object { $c = $_; @($c.tours | Where-Object { $_.Length -ge 12 -and $vu.Contains((Normaliser $_)) }).Count -gt 0 } | ForEach-Object { $_.id }) }
function Lire-Historique { if (Test-Path $historique) { @(Import-Csv $historique -Delimiter ';' -Encoding UTF8) } else { @() } }
# ordre : jamais joués d'abord (au hasard), puis les joués le plus anciennement
function Choisir($liste, $histo, [string[]]$uses, [int]$n) {
    $libres = @($liste | Where-Object { $uses -notcontains $_.id })
    $dernier = @{}; foreach ($h in $histo) { $dernier[$h.cas] = $h.date }
    $jamais = @($libres | Where-Object { -not $dernier.ContainsKey($_.id) } | Get-Random -Count ([Math]::Max(1, $libres.Count)))
    $deja = @($libres | Where-Object { $dernier.ContainsKey($_.id) } | Sort-Object { $dernier[$_.id] })
    @($jamais + $deja | Where-Object { $_ } | Select-Object -First $n)
}

switch ($PSCmdlet.ParameterSetName) {
    'Tirer' {
        $liste = @(Lire-Cas); $uses = @(Cas-Uses $liste (Texte-Vu))
        if ($uses.Count) { Write-Host "Cas usés (phrase entrée dans tests\ ou un banc) : $($uses -join ', ') -> écrire de nouvelles reformulations dans controle-generalisation.json" -ForegroundColor Yellow }
        $choix = Choisir $liste @(Lire-Historique) $uses $Nombre
        if ($choix.Count -lt $Nombre) { Write-Host "Seulement $($choix.Count) cas disponibles : ajouter des reformulations." -ForegroundColor Yellow }
        Write-Host "`nÀ rejouer EN FIN de session, en vrai (essai-comme-utilisateur.ps1 -Dire), tour par tour :" -ForegroundColor Cyan
        if (@($choix | Where-Object { $_.preparer }).Count) { Write-Host "  (d'abord : amelioration\controle-generalisation.ps1 -Preparer)" -ForegroundColor Cyan }
        foreach ($c in $choix) {
            Write-Host "`n[$($c.id)] $($c.classe)  (corrigé : $($c.origine))" -ForegroundColor White
            foreach ($t in $c.tours) { Write-Host ("   -Dire '" + ($t -replace "'", "''") + "'") }
            Write-Host "   Vérifier : $($c.verifier -replace '\{DOSSIER\}', $dossierEssai)" -ForegroundColor Gray
            if ($c.nettoyer) { Write-Host "   Après : $($c.nettoyer)" -ForegroundColor Gray }
        }
        Write-Host "`nPuis pour chacun : -Noter <id> reussi|rate 'remarque'. Un raté = correction trop locale : revoir la méthode, pas une fonction de plus." -ForegroundColor Cyan
    }
    'Preparer' {
        New-Item -ItemType Directory -Force $dossierEssai | Out-Null
        foreach ($n in 'note courses.txt', 'idees cadeaux.txt', 'liste films.txt') { Set-Content (Join-Path $dossierEssai $n) "Fichier d'essai : $n" -Encoding UTF8 }
        Set-Content (Join-Path $dossierEssai 'budget vacances.csv') "poste;montant`ntrain;120`nhotel;300" -Encoding UTF8
        Set-Content (Join-Path $dossierEssai 'reunion equipe.txt') ("Compte rendu de la réunion d'équipe du 18 novembre.`nPrésents : Léa, Karim, Paul.`n" +
            "Décisions : le site sera mis à jour avant Noël ; Karim s'occupe des commandes.`nProchaine réunion : mardi 9 décembre à 10 h.") -Encoding UTF8
        Add-Type -AssemblyName System.Drawing
        foreach ($n in 'photo test.png', 'schema.png') {
            $b = New-Object Drawing.Bitmap 64, 64; $g = [Drawing.Graphics]::FromImage($b); $g.Clear([Drawing.Color]::SteelBlue); $g.Dispose()
            $b.Save((Join-Path $dossierEssai $n), [Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
        }
        Write-Host "Dossier d'essai prêt : $dossierEssai (3 .txt, 1 .csv, 1 compte rendu, 2 images)"
    }
    'Noter' {
        if (-not $Cas -or -not $Resultat) { throw 'usage : -Noter g08 reussi|rate [remarque]' }
        if (-not (@(Lire-Cas) | Where-Object { $_.id -eq $Cas })) { throw "cas inconnu : $Cas" }
        $d = Split-Path $historique; if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }
        $ligne = [pscustomobject]@{ date = (Get-Date -Format 'yyyy-MM-dd HH:mm'); cas = $Cas; resultat = $Resultat; remarque = $Remarque }
        $ligne | Export-Csv $historique -Delimiter ';' -Encoding UTF8 -NoTypeInformation -Append
        Write-Host "Noté : $Cas $Resultat"
        if ($Resultat -eq 'rate') { Write-Host "Raté : chercher pourquoi la correction de $((@(Lire-Cas) | Where-Object { $_.id -eq $Cas }).origine) ne couvre pas cette formulation, corriger la MÉTHODE, ajouter un test avec cette phrase (le cas s'use) et écrire une nouvelle reformulation de la même classe." -ForegroundColor Yellow }
    }
    'Bilan' {
        $liste = @(Lire-Cas); $h = @(Lire-Historique); $uses = @(Cas-Uses $liste (Texte-Vu))
        $ok = @($h | Where-Object { $_.resultat -eq 'reussi' }).Count
        Write-Host ("Joués : {0}  réussis : {1}  ratés : {2}  cas disponibles : {3}/{4}" -f $h.Count, $ok, ($h.Count - $ok), ($liste.Count - $uses.Count), $liste.Count)
        foreach ($r in @($h | Where-Object { $_.resultat -eq 'rate' })) { Write-Host "  raté $($r.date) $($r.cas) : $($r.remarque)" -ForegroundColor Red }
        if ($uses.Count) { Write-Host "  usés : $($uses -join ', ')" -ForegroundColor Yellow }
    }
    'Nettoyer' { if (Test-Path $dossierEssai) { Remove-Item $dossierEssai -Recurse -Force -Confirm:$false; Write-Host "Effacé : $dossierEssai" } else { Write-Host 'Rien à effacer.' } }
}