# Mini serveur MCP (stdio) pour Goose : donne au modèle de vrais outils Internet.
# Outils : recherche_internet (DuckDuckGo) et lire_page_web (texte d'une page).
# Réutilise recherche.ps1 (même dossier). Aucune installation nécessaire.
$ErrorActionPreference = 'Continue'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::InputEncoding = $utf8
$in  = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
$out = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), $utf8)
$out.AutoFlush = $true
$script = Join-Path $PSScriptRoot 'recherche.ps1'

function Send($obj) { $out.WriteLine(($obj | ConvertTo-Json -Compress -Depth 20)) }
function Reply($id, $result) { Send @{ jsonrpc = '2.0'; id = $id; result = $result } }

$tools = @(
    @{ name = 'recherche_internet'
       description = "Cherche sur Internet (DuckDuckGo). A utiliser pour toute info recente : actualite, meteo, prix, versions, dates, personnes. Renvoie titres, liens et resumes."
       inputSchema = @{ type = 'object'; properties = @{ requete = @{ type = 'string'; description = 'Les mots a chercher' } }; required = @('requete') } },
    @{ name = 'lire_page_web'
       description = "Lit le texte d'une page web a partir de son adresse (https://...)."
       inputSchema = @{ type = 'object'; properties = @{ url = @{ type = 'string'; description = 'Adresse de la page' } }; required = @('url') } }
)

while ($null -ne ($ligne = $in.ReadLine())) {
    if (-not $ligne.Trim()) { continue }
    try { $msg = $ligne | ConvertFrom-Json } catch { continue }
    $id = $msg.id
    switch ($msg.method) {
        'initialize' {
            $v = '2024-11-05'; if ($msg.params.protocolVersion) { $v = $msg.params.protocolVersion }
            Reply $id @{ protocolVersion = $v; capabilities = @{ tools = @{} }; serverInfo = @{ name = 'internet'; version = '1.0' } }
        }
        'ping'       { Reply $id @{} }
        'tools/list' { Reply $id @{ tools = $tools } }
        'tools/call' {
            $a = $msg.params.arguments; $erreur = $false
            try {
                if ($msg.params.name -eq 'recherche_internet') { $texte = & $script -Requete $a.requete -Max 5 2>&1 | Out-String }
                elseif ($msg.params.name -eq 'lire_page_web') { $texte = & $script -Url $a.url -Taille 8000 2>&1 | Out-String }
                else { $texte = "Outil inconnu : $($msg.params.name)"; $erreur = $true }
            } catch { $texte = "Erreur : $($_.Exception.Message)"; $erreur = $true }
            if (-not $texte.Trim()) { $texte = 'Aucun résultat.' }
            Reply $id @{ content = @(@{ type = 'text'; text = $texte.Trim() }); isError = $erreur }
        }
        default {
            if ($null -ne $id) { Send @{ jsonrpc = '2.0'; id = $id; error = @{ code = -32601; message = 'Methode inconnue' } } }
        }
    }
}
