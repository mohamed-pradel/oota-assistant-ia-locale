# Fonctions communes : lire les sessions Goose et repérer les problèmes.
# Utilisé par journal-echecs.ps1 et banc-essai.ps1 (chargé avec : . "$PSScriptRoot\commun.ps1")
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$GooseExe = "$env:USERPROFILE\.local\bin\goose.exe"
$Utf8SansBom = New-Object System.Text.UTF8Encoding($false)

function Get-GooseSessions {
    $json = & $GooseExe session list -f json 2>$null | Out-String
    if (-not $json.Trim()) { return @() }
    $liste = ConvertFrom-Json $json   # PowerShell 5.1 : renvoie la liste en un seul bloc, on la déplie
    foreach ($x in $liste) { $x }
}

# Renvoie la session + une liste d'événements simples (utilisateur, assistant, appel, resultat)
function Read-GooseSession([string]$Id) {
    $f = Join-Path $env:TEMP "goose_export_$Id.json"
    & $GooseExe session export --session-id $Id --format json -o $f 2>$null | Out-Null
    if (-not (Test-Path $f)) { return $null }
    $s = [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | ConvertFrom-Json
    Remove-Item $f -Force
    $appels = @{}
    $evts = New-Object System.Collections.ArrayList
    foreach ($m in $s.conversation) {
        if ($m.metadata -and $m.metadata.userVisible -eq $false) { continue }
        foreach ($c in $m.content) {
            switch ($c.type) {
                'text' {
                    $g = 'assistant'; if ($m.role -eq 'user') { $g = 'utilisateur' }
                    if ($c.text.Trim()) { [void]$evts.Add([pscustomobject]@{ genre = $g; outil = $null; args = ''; texte = $c.text; erreur = $false; inexistant = $false }) }
                }
                'toolRequest' {
                    if ($c.toolCall.status -eq 'success') {
                        $v = $c.toolCall.value; $appels[$c.id] = $v.name
                        [void]$evts.Add([pscustomobject]@{ genre = 'appel'; outil = $v.name; args = ($v.arguments | ConvertTo-Json -Compress -Depth 6); texte = ''; erreur = $false; inexistant = $false })
                    } else {
                        [void]$evts.Add([pscustomobject]@{ genre = 'appel'; outil = '(appel mal formé)'; args = "$($c.toolCall.error)"; texte = ''; erreur = $true; inexistant = $false })
                    }
                }
                'toolResponse' {
                    $tr = $c.toolResult
                    $txt = (@($tr.value.content) | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text }) -join "`n"
                    if ($tr.status -ne 'success') { $txt = "$($tr.error) $txt" }
                    $inex = ($c.metadata.'goose.unclaimed_tool' -eq $true) -or ($txt -match "^Tool '.*' is not available")
                    [void]$evts.Add([pscustomobject]@{ genre = 'resultat'; outil = $appels[$c.id]; args = ''; texte = $txt; erreur = ([bool]$tr.value.isError -or $tr.status -ne 'success'); inexistant = $inex })
                }
            }
        }
    }
    return [pscustomobject]@{ Session = $s; Evenements = $evts }
}

function Couper([string]$t, [int]$n = 250) {
    if (-not $t) { return '' }
    $t = ($t -replace '\s+', ' ').Trim()
    if ($t.Length -gt $n) { return $t.Substring(0, $n) + '…' }
    return $t
}

$RegexRefus    = "(?i)\bje ne peux pas\b|je n'ai pas (accès|la possibilité|la capacité)|pas d'accès (à|a) (internet|ton|votre)|je ne suis pas en mesure|\bI can(not|'t)\b|I don't have access|mes connaissances (s'arrêtent|datent)"
$RegexErrShell = "(?i)n'est pas reconnu|is not recognized|CommandNotFoundException|ParserError|ParameterBindingException|Impossible de trouver (le chemin|un paramètre)|Cannot find path|Accès refusé|Access is denied"
$RegexFrustre  = "(?i)c'est faux|tu t'es tromp|tu te trompes|(ça|ca) (ne )?marche pas|n'importe quoi|pas ce que (j'ai|je)|tu n'as pas compris|t'as pas compris|recommence"
$RegexIdentite = "(?i)je suis (Claude|ChatGPT|Qwen)|développé par (Anthropic|OpenAI|Alibaba)"

function Test-PasFrancais([string]$t) {
    if ($t -match '[一-鿿]') { return $true }
    $en = [regex]::Matches(" $t ", '(?i)\s(the|and|is|you|your|are|with|this|that|of|to)\s').Count
    $fr = [regex]::Matches(" $t ", '(?i)\s(le|la|les|et|est|vous|des|une|pour|dans|de|du)\s').Count
    return ($t.Length -gt 80 -and $en -gt (2 * $fr + 3))
}

# Découpe une session en demandes (une par message utilisateur) avec leurs incidents
function Get-Demandes($lu) {
    $res = New-Object System.Collections.ArrayList
    $cur = $null
    $vus = @{}
    foreach ($e in $lu.Evenements) {
        if ($e.genre -eq 'utilisateur') {
            if ($cur) { [void]$res.Add($cur) }
            $cur = [pscustomobject]@{ demande = $e.texte; outils = New-Object System.Collections.ArrayList; reponse = ''; incidents = New-Object System.Collections.ArrayList; dernier = 'utilisateur' }
            $vus = @{}
            if ($e.texte -match $RegexFrustre -and $res.Count -gt 0) {
                [void]$res[$res.Count - 1].incidents.Add([pscustomobject]@{ type = 'utilisateur mécontent'; detail = Couper $e.texte })
            }
            continue
        }
        if (-not $cur) { continue }
        $cur.dernier = $e.genre
        switch ($e.genre) {
            'appel' {
                [void]$cur.outils.Add($e.outil)
                if ($e.erreur) { [void]$cur.incidents.Add([pscustomobject]@{ type = 'appel mal formé'; detail = Couper $e.args }) }
                $cle = "$($e.outil)|$($e.args)"; $vus[$cle] = 1 + [int]$vus[$cle]
                if ($vus[$cle] -eq 3) { [void]$cur.incidents.Add([pscustomobject]@{ type = 'boucle (même appel x3)'; detail = Couper "$($e.outil) $($e.args)" }) }
            }
            'resultat' {
                if ($e.inexistant) { [void]$cur.incidents.Add([pscustomobject]@{ type = 'outil inexistant'; detail = $e.outil }) }
                elseif ($e.erreur -or (Couper $e.texte 600) -match $RegexErrShell) { [void]$cur.incidents.Add([pscustomobject]@{ type = "erreur d'outil"; detail = Couper "[$($e.outil)] $($e.texte)" }) }
            }
            'assistant' {
                $cur.reponse = $e.texte
                if ($e.texte -match $RegexRefus) { [void]$cur.incidents.Add([pscustomobject]@{ type = 'refus / « je ne peux pas »'; detail = Couper $e.texte }) }
                if ($e.texte -match $RegexIdentite) { [void]$cur.incidents.Add([pscustomobject]@{ type = 'mauvaise identité'; detail = Couper $e.texte }) }
                if (Test-PasFrancais $e.texte) { [void]$cur.incidents.Add([pscustomobject]@{ type = 'réponse pas en français'; detail = Couper $e.texte }) }
            }
        }
    }
    if ($cur) { [void]$res.Add($cur) }
    foreach ($d in $res) {
        if ($d.dernier -ne 'assistant' -and $d.outils.Count -gt 0) { [void]$d.incidents.Add([pscustomobject]@{ type = 'pas de réponse finale'; detail = 'La session s''arrête après un outil.' }) }
    }
    return $res
}
