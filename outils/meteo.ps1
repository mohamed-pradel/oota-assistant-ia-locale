# Météo par oOTA (23/11/2026, test en vrai : « il va faire quel temps demain à Lyon ? » -> 155 s de recherche Internet, puis
# « et ce week-end il va pleuvoir ? » -> la ville perdue, des pages sur Tanger, aucune réponse). La prévision se LIT dans un vrai
# service météo (Open-Meteo, gratuit, sans clé : modèles de Météo-France et du centre européen), jamais de mémoire ni dans une page web.
# Usage : outils\meteo.ps1 -Ville 'Lyon' [-Quand aujourdhui|demain|apres-demain|weekend|semaine|lundi…dimanche]
# Sortie : « LIEU : … » puis une ligne « JOUR : … » par jour demandé ; « ÉCHEC : … » si la ville est inconnue ou sans Internet.
# 09/12/2026 (2e essai en vrai, point 2) : « Tanger » -> Tangerang (Indonésie) : le 1er résultat du service est le plus peuplé des noms
# qui COMMENCENT par « Tanger ». Le lieu est choisi par Choisir-Lieu : nom exact d'abord, puis un pays ou une région cités dans la
# conversation (-Contexte), puis le pays du PC ; les homonymes d'autres pays sont donnés (ligne « HOMONYMES ») pour que l'utilisateur corrige.
# -Resultats (JSON du service, pour les tests) : seulement LIEU / REGION / HOMONYMES, sans Internet.
param([Parameter(Mandatory = $true)][string]$Ville, [string]$Quand = 'aujourdhui', [string]$Contexte = '', [string]$Resultats = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$fr = [Globalization.CultureInfo]'fr-FR'
$codes = @{ 0 = 'ciel dégagé'; 1 = 'plutôt dégagé'; 2 = 'partiellement nuageux'; 3 = 'couvert'; 45 = 'brouillard'; 48 = 'brouillard givrant'
    51 = 'bruine légère'; 53 = 'bruine'; 55 = 'bruine forte'; 56 = 'bruine verglaçante'; 57 = 'bruine verglaçante'; 61 = 'pluie faible'; 63 = 'pluie'; 65 = 'forte pluie'
    66 = 'pluie verglaçante'; 67 = 'pluie verglaçante'; 71 = 'neige faible'; 73 = 'neige'; 75 = 'forte neige'; 77 = 'grains de neige'; 80 = 'averses'; 81 = 'averses'
    82 = 'violentes averses'; 85 = 'averses de neige'; 86 = 'fortes averses de neige'; 95 = 'orages'; 96 = 'orages avec grêle'; 99 = 'orages avec grêle' }
function Simple([string]$s) { ($s.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '' -replace '[^a-zA-Z0-9]', '').ToLower() }
function Choisir-Lieu($res, [string]$ville, [string]$contexte) {
    $v = Simple $ville
    $ctxMots = @(($contexte.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 4 })
    $pcPays = try { [Globalization.RegionInfo]::CurrentRegion.TwoLetterISORegionName } catch { '' }
    $notes = foreach ($r in @($res)) {
        $s = 0
        if ((Simple $r.name) -eq $v) { $s += 100 }
        foreach ($champ in @($r.country, $r.admin1)) { if ($champ -and $ctxMots -contains (($champ.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 4 } | Select-Object -First 1)) { $s += 50; break } }
        if ($pcPays -and $r.country_code -eq $pcPays) { $s += 20 }
        [pscustomobject]@{ r = $r; s = $s; pop = [double]$(if ($r.population) { $r.population } else { 0 }) }
    }
    $tri = @($notes | Sort-Object @{ e = 's'; Descending = $true }, @{ e = 'pop'; Descending = $true })
    $l = $tri[0].r
    # homonymes : même nom (ou qui commence pareil), dans un AUTRE pays, assez peuplés pour qu'on ait pu vouloir dire celui-là
    $autres = @($tri | Select-Object -Skip 1 | Where-Object { $_.r.country -ne $l.country -and (Simple $_.r.name).StartsWith($v) -and $_.pop -ge 50000 } | Select-Object -First 2 | ForEach-Object { "$($_.r.name) ($((@($_.r.admin1, $_.r.country) | Where-Object { $_ }) -join ', '))" })
    [pscustomobject]@{ lieu = $l; homonymes = $autres }
}
try {
    $g = if ($Resultats) { $Resultats | ConvertFrom-Json } else { Invoke-RestMethod -Uri ("https://geocoding-api.open-meteo.com/v1/search?count=10&language=fr&format=json&name=" + [uri]::EscapeDataString($Ville.Trim())) -TimeoutSec 15 }
    if (-not $g.results) { Write-Output "ÉCHEC : je ne connais pas de ville nommée « $Ville »."; exit 1 }
    $choixL = Choisir-Lieu $g.results $Ville $Contexte; $l = $choixL.lieu
    if ($Resultats) { Write-Output "LIEU : $($l.name)"; Write-Output "REGION : $((@($l.admin1, $l.country) | Where-Object { $_ -and $_ -ne $l.name }) -join ', ')"; if ($choixL.homonymes) { Write-Output "HOMONYMES : $($choixL.homonymes -join ' ; ')" }; exit 0 }
    $lat = ([string]$l.latitude).Replace(',', '.'); $lon = ([string]$l.longitude).Replace(',', '.')
    $u = "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&timezone=auto&forecast_days=8&daily=weather_code,temperature_2m_min,temperature_2m_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max"
    $m = Invoke-RestMethod -Uri $u -TimeoutSec 15
} catch { Write-Output "ÉCHEC : service météo injoignable ($($_.Exception.Message))."; exit 1 }
$auj = (Get-Date).Date
$jours = @(0..($m.daily.time.Count - 1) | ForEach-Object { [pscustomobject]@{ i = $_; date = [datetime]::ParseExact($m.daily.time[$_], 'yyyy-MM-dd', $null) } })
$choix = switch -regex ((($Quand -replace "[’']", '') -replace '[éè]', 'e').ToLower()) {
    '^demain$' { @($jours | Where-Object { $_.date -eq $auj.AddDays(1) }) }
    '^apres-?demain$' { @($jours | Where-Object { $_.date -eq $auj.AddDays(2) }) }
    '^week-?end$' { $sam = @($jours | Where-Object { $_.date.DayOfWeek -eq 'Saturday' -and $_.date -ge $auj })[0]; if ($auj.DayOfWeek -eq 'Sunday') { @($jours | Where-Object { $_.date -eq $auj }) } else { @($jours | Where-Object { $sam -and $_.date -ge $sam.date -and $_.date -le $sam.date.AddDays(1) }) } }
    '^semaine$' { @($jours | Select-Object -First 7) }
    '^(lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche)$' { $n = $Matches[1]; @(@($jours | Where-Object { $_.date.ToString('dddd', $fr) -eq $n })[0]) }
    default { @($jours | Where-Object { $_.date -eq $auj }) }
}
$choix = @($choix | Where-Object { $_ })
if (-not $choix.Count) { Write-Output "ÉCHEC : pas de prévision pour « $Quand » (8 jours au plus)."; exit 1 }
Write-Output "LIEU : $($l.name)"
Write-Output "REGION : $((@($l.admin1, $l.country) | Where-Object { $_ -and $_ -ne $l.name }) -join ', ')"
if ($choixL.homonymes) { Write-Output "HOMONYMES : $($choixL.homonymes -join ' ; ')" }
foreach ($j in $choix) {
    $i = $j.i; $d = $m.daily
    $ciel = $codes[[int]$d.weather_code[$i]]; if (-not $ciel) { $ciel = 'temps variable' }
    $pluie = [double]$d.precipitation_sum[$i]; $proba = $d.precipitation_probability_max[$i]
    $txtPluie = if ($pluie -ge 0.2) { "pluie $([math]::Round($pluie, 1)) mm" } else { 'pas de pluie' }
    if ($null -ne $proba) { $txtPluie += " (risque $proba %)" }
    $nom = if ($j.date -eq $auj) { "aujourd'hui" } elseif ($j.date -eq $auj.AddDays(1)) { 'demain' } else { $j.date.ToString('dddd d MMMM', $fr) }
    Write-Output ("JOUR : {0} : {1}, {2} à {3} °C, {4}, vent jusqu'à {5} km/h" -f $nom, $ciel, [math]::Round([double]$d.temperature_2m_min[$i]), [math]::Round([double]$d.temperature_2m_max[$i]), $txtPluie, [math]::Round([double]$d.wind_speed_10m_max[$i]))
}
Write-Output "SOURCE : Open-Meteo (prévision lue à $(Get-Date -Format 'HH:mm'))"