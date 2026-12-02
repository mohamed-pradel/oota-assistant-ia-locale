# Recherche web et lecture de page, sans dépendance (PowerShell 5.1).
# Usage :
#   recherche.ps1 -Requete "météo Lyon"          -> 5 résultats (titre, lien, résumé)
#   recherche.ps1 -Url "https://exemple.com"       -> texte de la page (8000 caractères max)
#   recherche.ps1 -Url "https://exemple.com" -Titres -> en plus, les intertitres (h2/h3) à la fin : la liste d'un article « top 10 »
param([string]$Requete, [string]$Url, [int]$Max = 5, [int]$Taille = 8000, [switch]$Titres)

$ErrorActionPreference = 'Stop'
$tmp = Join-Path $env:TEMP ("web_" + [guid]::NewGuid().ToString('N') + ".html")

function Get-Page([string]$u) {
    & curl.exe -s -L --max-time 20 -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" -o $tmp $u
    if (-not (Test-Path $tmp)) { throw "Téléchargement impossible : $u" }
    $t = [IO.File]::ReadAllText($tmp, [Text.Encoding]::UTF8); Remove-Item $tmp -Force; return $t
}
function Clean([string]$h) {
    $h = [regex]::Replace($h, '(?is)<(script|style|noscript|svg|head)[^>]*>.*?</\1>', ' ')
    $h = [regex]::Replace($h, '(?is)<br\s*/?>|</(p|div|li|h[1-6]|tr)>', "`n")
    $h = [regex]::Replace($h, '(?s)<[^>]+>', ' ')
    $h = [Net.WebUtility]::HtmlDecode($h)
    $h = [regex]::Replace($h, '[ \t\r\f\v]+', ' ')
    return ([regex]::Replace($h, '(\s*\n\s*)+', "`n")).Trim()
}

# Secours (11/11/2026) : DuckDuckGo renvoie une page « anomaly » (anti-robot) dès qu'on enchaîne 2 recherches.
# L'interface officielle de Wikipédia, elle, répond toujours (français puis anglais).
function Wikipedia([string]$q, [int]$n) {
    # Wikipédia exige TOUS les mots : avec une longue requête il ne trouve rien -> on réessaie avec moins de mots
    $mots = @($q -split '\s+' | Where-Object { $_ -and $_ -notmatch "^(nom|nombre|combien|quel|quelle|quels|est|sont|de|des|du|la|le|les|un|une|et|ou|sur|pour|qui|que)$" })
    foreach ($k in @($mots.Count, 4, 3, 2) | Where-Object { $_ -le $mots.Count -and $_ -ge 1 } | Select-Object -Unique) {
        $l = @(Wikipedia-Essai (($mots | Select-Object -First $k) -join ' ') $n)
        if ($l.Count) { return $l }
    }
    return @()
}
function Wikipedia-Essai([string]$q, [int]$n) {
    $lignes = @(); $i = 0
    foreach ($langue in 'fr', 'en') {
        try {
            $u = "https://$langue.wikipedia.org/w/api.php?action=query&list=search&format=json&utf8=1&srlimit=$n&srsearch=" + [uri]::EscapeDataString($q)
            $j = Invoke-RestMethod $u -UserAgent 'oOTA-assistant-local/1.0' -TimeoutSec 20
            foreach ($r in $j.query.search) {
                $i++
                $lignes += "[$i] $($r.title) — Wikipédia ($langue)"
                $lignes += "    https://$langue.wikipedia.org/wiki/" + [uri]::EscapeDataString(($r.title -replace ' ', '_'))
                $lignes += "    " + (Clean $r.snippet)
                if ($i -ge $n) { break }
            }
        } catch {}
        if ($i -gt 0) { break }
    }
    return $lignes
}

if ($Requete) {
    # DuckDuckGo injoignable (délai dépassé) : même secours que s'il bloquait
    try { $html = Get-Page ("https://html.duckduckgo.com/html/?q=" + [uri]::EscapeDataString($Requete)) } catch { $html = '' }
    $blocs = [regex]::Matches($html, '(?is)<a[^>]+class="result__a"[^>]+href="([^"]+)"[^>]*>(.*?)</a>.*?class="result__snippet"[^>]*>(.*?)</a>')
    if ($blocs.Count -eq 0) {
        $w = @(Wikipedia $Requete $Max)
        if ($w.Count) { "(DuckDuckGo bloque les requêtes pour l'instant : résultats de Wikipédia)"; $w; exit 0 }
        "Aucun résultat : DuckDuckGo bloque les requêtes pour l'instant et Wikipédia n'a rien trouvé. Réessaie avec d'autres mots, ou dans 1 minute."; exit 1
    }
    $i = 0
    foreach ($b in $blocs) {
        $lien = [Net.WebUtility]::HtmlDecode($b.Groups[1].Value)
        if ($lien -match 'uddg=([^&]+)') { $lien = [uri]::UnescapeDataString($Matches[1]) }
        if ($lien -match 'duckduckgo\.com/y\.js') { continue }   # publicité
        $i++
        "[$i] " + (Clean $b.Groups[2].Value)
        "    $lien"
        "    " + (Clean $b.Groups[3].Value)
        if ($i -ge $Max) { break }
    }
}
elseif ($Url) {
    $html = Get-Page $Url
    # Garder le contenu principal (sans menus) quand la page le balise
    foreach ($tag in 'main','article') { $m = [regex]::Match($html, "(?is)<$tag\b[^>]*>(.*)</$tag>"); if ($m.Success -and $m.Groups[1].Value.Length -gt 500) { $html = $m.Groups[1].Value; break } }
    $html = [regex]::Replace($html, '(?is)<(nav|header|footer|aside)\b[^>]*>.*?</\1>', ' ')
    $texte = Clean $html
    "Page : $Url ($($texte.Length) caractères)"
    if ($texte.Length -gt $Taille) { $texte.Substring(0, $Taille) + "`n[... tronqué, relance avec -Taille 20000 pour plus]" } else { $texte }
    if ($Titres) {
        $t = @([regex]::Matches($html, '(?is)<h[23]\b[^>]*>(.*?)</h[23]>') | ForEach-Object { ((Clean $_.Groups[1].Value) -replace '\s+', ' ').Trim() } | Where-Object { $_.Length -ge 2 -and $_.Length -le 200 } | Select-Object -Unique)
        if ($t.Count) { "`nINTERTITRES DE LA PAGE :"; $t }
    }
}
else { "Usage : -Requete ""texte""  ou  -Url ""https://...""" }
