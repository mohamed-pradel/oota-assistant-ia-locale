# Actualités du jour (21/11/2026, session de test A : « c'est quoi les infos du jour en France » -> page Wikipédia de France Info et un
# animateur mort en 1998 présenté comme actuel ; « les nouvelles d'aujourd'hui » -> le Pèlerin, puis « consulte un site d'actualité »).
# La recherche Internet ne date rien : ce script lit les FLUX des rédactions (titres publiés, avec leur heure), sans IA.
#   actualites.ps1 [-Sujet "sport"] [-Max 8]
# Sortie : « ACTUALITÉS du … » puis une ligne par titre « - [source, heure] titre : début du résumé », ou « ÉCHEC : … ».
param([string]$Sujet = '', [int]$Max = 8, [int]$Heures = 36)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
$flux = @(
    @{ nom = 'franceinfo'; url = 'https://www.francetvinfo.fr/titres.rss' },
    @{ nom = 'Le Monde'; url = 'https://www.lemonde.fr/rss/une.xml' },
    @{ nom = '20 Minutes'; url = 'https://www.20minutes.fr/feeds/rss-une.xml' }
)
function Sans-Balises([string]$t) { ([Net.WebUtility]::HtmlDecode(($t -replace '<[^>]+>', ' '))) -replace '\s+', ' ' | ForEach-Object { $_.Trim() } }
function Sans-Accents([string]$t) { -join ($t.Normalize('FormD').ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' }) }
$articles = New-Object System.Collections.ArrayList; $lus = @()
foreach ($f in $flux) {
    try {
        $wc = New-Object Net.WebClient; $wc.Headers['User-Agent'] = 'Mozilla/5.0 (lecteur de flux)'
        $xml = [xml]([Text.Encoding]::UTF8.GetString($wc.DownloadData($f.url)))
        $n = 0
        foreach ($it in @($xml.rss.channel.item)) {
            $quand = $null; try { $quand = [DateTimeOffset]::Parse([string]$it.pubDate, [Globalization.CultureInfo]::InvariantCulture) } catch {}   # heure de la rédaction (Paris), pas celle du PC
            if ($quand -and ([DateTimeOffset]::UtcNow - $quand).TotalHours -gt $Heures) { continue }
            [void]$articles.Add([pscustomobject]@{ source = $f.nom; quand = $quand; titre = (Sans-Balises $it.SelectSingleNode('title').InnerText); resume = (Sans-Balises $(if ($it.SelectSingleNode('description')) { $it.SelectSingleNode('description').InnerText })); rang = $n })
            $n++
        }
        if ($n) { $lus += $f.nom }
    } catch {}
}
if (-not $articles.Count) { "ÉCHEC : aucun flux d'actualités n'a répondu (pas d'Internet, ou les sites ne répondent pas)."; exit 1 }
if ($Sujet) {
    $mots = @((Sans-Accents $Sujet.ToLower()) -split '\W+' | Where-Object { $_.Length -ge 3 })
    $choisis = @($articles | Where-Object { $t = Sans-Accents ("$($_.titre) $($_.resume)".ToLower()); @($mots | Where-Object { $t -match "\b$([regex]::Escape($_))" }).Count })
    if (-not $choisis.Count) { "RIEN SUR CE SUJET : aucun titre du jour ne parle de « $Sujet » dans $($lus -join ', '). Voici les grands titres :" } else { $articles = $choisis }
}
# les premiers titres de chaque rédaction (leur « une »), à tour de rôle, sans doublon
$vus = @{}; $liste = @()
foreach ($a in @($articles | Sort-Object rang, @{ e = { if ($_.quand) { $_.quand.UtcDateTime } else { [datetime]::MinValue } }; Descending = $true })) {
    $cle = (Sans-Accents $a.titre.ToLower()) -replace '\W', ''; if ($cle.Length -gt 40) { $cle = $cle.Substring(0, 40) }
    if (-not $cle -or $vus[$cle]) { continue }; $vus[$cle] = $true; $liste += $a
    if ($liste.Count -ge $Max) { break }
}
"ACTUALITÉS du $((Get-Date).ToString('dddd d MMMM yyyy', [Globalization.CultureInfo]'fr-FR')) (titres lus à l'instant dans les flux de : $($lus -join ', ') ; heures de publication à l'heure de Paris) :"
foreach ($a in $liste) {
    $r = $a.resume; if ($r.Length -gt 160) { $r = $r.Substring(0, 160).Trim() + '…' }
    "- [$($a.source)$(if ($a.quand) { ', ' + $a.quand.ToString('HH:mm') })] $($a.titre)$(if ($r -and $r -ne $a.titre) { ' : ' + $r })"
}
