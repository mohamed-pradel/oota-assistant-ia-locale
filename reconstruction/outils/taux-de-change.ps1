# Taux de change officiel du jour (21/11/2026, session de test A : « et ça fait combien en dollars » -> un taux pris de tête, sans
# date ; puis « 1 € = 1,6038 $ » (le record de 2008) présenté comme actuel, et confirmé quand on a douté). Source : la Banque centrale
# européenne (cours de référence publiés chaque jour ouvré vers 16 h, avec leur date). Rien n'est deviné.
#   taux-de-change.ps1 -De EUR -Vers USD [-Montant 441]
# Sortie : « TAUX : 1 EUR = 1,0532 USD (Banque centrale européenne, cours du 20/11/2026) » + « CONVERSION : … », ou « ÉCHEC : … ».
param([string]$De = 'EUR', [string]$Vers = 'USD', [double]$Montant = 0)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
$fr = [Globalization.CultureInfo]'fr-FR'
$De = $De.ToUpper().Trim(); $Vers = $Vers.ToUpper().Trim()
try {
    $wc = New-Object Net.WebClient
    $xml = [xml]([Text.Encoding]::UTF8.GetString($wc.DownloadData('https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml')))
} catch { "ÉCHEC : la Banque centrale européenne ne répond pas (pas d'Internet ?) : $($_.Exception.Message)"; exit 1 }
$jour = $xml.Envelope.Cube.Cube
$taux = @{ EUR = 1.0 }
foreach ($c in @($jour.Cube)) { $taux[[string]$c.currency] = [double]::Parse([string]$c.rate, [Globalization.CultureInfo]::InvariantCulture) }
foreach ($m in $De, $Vers) { if (-not $taux.ContainsKey($m)) { "ÉCHEC : la BCE ne publie pas de cours pour « $m » (monnaies publiées : $(($taux.Keys | Sort-Object) -join ', '))."; exit 1 } }
$t = $taux[$Vers] / $taux[$De]
$date = ([datetime]$jour.time).ToString('dd/MM/yyyy')
"TAUX : 1 $De = $($t.ToString('N4', $fr)) $Vers (Banque centrale européenne, cours du $date)"
if ($Montant) { "CONVERSION : $($Montant.ToString('N2', $fr)) $De = $(($Montant * $t).ToString('N2', $fr)) $Vers (au cours du $date)" }
