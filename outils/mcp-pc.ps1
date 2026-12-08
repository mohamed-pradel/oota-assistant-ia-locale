# Mini serveur MCP (stdio) pour Goose : les outils d'oOTA qu'il inventait, rendus RÉELS (idée n°33, 15/11/2026).
# Pourquoi : au banc Goose du 15/11 (10/14), 3 échecs sur 4 venaient d'un nom de FICHE appelé comme un outil (« localiser »,
# « mesurer-fichiers ») : erreur « outil inexistant », un tour perdu, parfois une boucle. Une consigne de plus n'avait pas suffi
# (elle existe depuis le 13/11). Open Interpreter : « imposer par l'outil, pas par la consigne ». Ces outils lancent les vrais scripts.
# 3 outils seulement (chaque outil coûte ~150 tokens à chaque demande).
$ErrorActionPreference = 'Continue'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::InputEncoding = $utf8
$in  = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
$out = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), $utf8)
$out.AutoFlush = $true
$outils = $PSScriptRoot

function Send($obj) { $out.WriteLine(($obj | ConvertTo-Json -Compress -Depth 20)) }
function Reply($id, $result) { Send @{ jsonrpc = '2.0'; id = $id; result = $result } }
# Lance un script d'oOTA dans un PowerShell séparé (un « exit » du script ne coupe pas ce serveur), sortie en UTF-8
function Lancer([string]$script, [hashtable]$params) {
    $args_ = ($params.GetEnumerator() | Where-Object { $_.Value } | ForEach-Object { "-$($_.Key) '$([Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent([string]$_.Value))'" }) -join ' '
    $cmd = "[Console]::OutputEncoding=[Text.Encoding]::UTF8; & '$(Join-Path $outils $script)' $args_"
    $code = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    $ancien = [Console]::OutputEncoding; [Console]::OutputEncoding = $utf8
    try { (& powershell -NoProfile -ExecutionPolicy Bypass -EncodedCommand $code 2>&1 | ForEach-Object { "$_" }) -join "`n" } finally { [Console]::OutputEncoding = $ancien }
}

$tools = @(
    @{ name = 'localiser'
       description = "Trouve OÙ est un dossier, un fichier, un projet, un programme ou un site (carnet des lieux, tout le disque, Internet ; tolère les fautes). À utiliser avant de dire « je ne trouve pas » et au lieu de demander un chemin à l'utilisateur. action=ouvrir pour l'ouvrir."
       inputSchema = @{ type = 'object'; properties = @{
            quoi = @{ type = 'string'; description = "2 à 5 mots qui décrivent la chose (ex. « jeu du serpent », « projet oOTA », « dossier factures »)" }
            action = @{ type = 'string'; enum = @('chercher', 'ouvrir'); description = 'chercher (par défaut) ou ouvrir' } }; required = @('quoi') } },
    @{ name = 'mesurer_fichiers'
       description = "Répond EXACTEMENT à une question chiffrée sur les fichiers d'un dossier : combien, le plus gros, le plus récent, le plus ancien, la taille, la liste. Le script compte : ne compte jamais toi-même. Lecture seule."
       inputSchema = @{ type = 'object'; properties = @{
            dossier = @{ type = 'string'; description = 'Nom courant (Téléchargements, Images, Bureau, Documents, projet oOTA) ou chemin complet' }
            filtre = @{ type = 'string'; description = 'Motif comme *.md ou *.pdf, ou une catégorie : photos, videos, musiques, documents, tout' }
            operation = @{ type = 'string'; enum = @('compter', 'plus-gros', 'plus-recent', 'plus-ancien', 'taille', 'lister') }
            sous_dossiers = @{ type = 'string'; enum = @('oui', 'non'); description = 'non si la demande dit « directement dans », sinon oui' } }; required = @('dossier', 'operation') } },
    @{ name = 'inspecter_projet'
       description = "Avant d'installer un projet de code (dépôt GitHub ou dossier) : type de projet, ce qu'il faut, ce qui est déjà installé, ce qui manque, étapes et commande de lancement. Copie le dépôt dans C:\Users\<utilisateur>\Projets si besoin."
       inputSchema = @{ type = 'object'; properties = @{
            depot = @{ type = 'string'; description = 'Nom du dépôt GitHub (ex. oOTA-v2) ou compte/nom' }
            dossier = @{ type = 'string'; description = 'OU le chemin du projet déjà sur le PC' } } } },
    # 15/11 (soir) : 7 Start-Process ratés (guillemets imbriqués autour de C:\Program Files) pour lancer MariaDB pendant l'installation
    @{ name = 'lancer_en_fond'
       description = "Lance un programme qui doit RESTER allumé (serveur de base de données, php -S, node, python) sans bloquer, puis dit s'il tourne, quel port il écoute, ou pourquoi il s'est arrêté. Programme et arguments séparés : pas de guillemets imbriqués."
       inputSchema = @{ type = 'object'; properties = @{
            programme = @{ type = 'string'; description = 'Chemin complet du .exe (ex. C:\Program Files\MariaDB 13.0\bin\mariadbd.exe) ou nom (php)' }
            arguments = @{ type = 'string'; description = 'Ses arguments, tels quels (ex. -S 127.0.0.1:8000 -t public)' }
            dossier = @{ type = 'string'; description = 'Dossier de travail (ex. le dossier du projet)' }
            attendre = @{ type = 'integer'; description = 'Secondes avant de vérifier (8 par défaut)' } }; required = @('programme') } },
    # 16/11 : Invoke-WebRequest cache le contenu d'une page en erreur 500 (PowerShell 5.1) : le vrai message n'était jamais lu
    @{ name = 'tester_page'
       description = "Teste une page web (ex. http://127.0.0.1:8000) : code HTTP, et pour une erreur (500…) le VRAI message d'erreur de la page et du journal du projet. À utiliser pour vérifier un site et pour comprendre une erreur 500."
       inputSchema = @{ type = 'object'; properties = @{
            adresse = @{ type = 'string'; description = 'Adresse de la page (ex. http://127.0.0.1:8000/galerie)' }
            dossier = @{ type = 'string'; description = 'Dossier du projet, pour lire ses journaux (var\log…)' } }; required = @('adresse') } },
    # 16/11 : 3 tours sans réussir à activer intl (php.ini protégé, chemins relatifs, PHPRC = « . »)
    @{ name = 'php_extensions'
       description = "Active des extensions PHP (ex. intl,gd,fileinfo) même si php.ini est protégé (sans droits administrateur), puis vérifie avec php -m et dit quels serveurs PHP relancer."
       inputSchema = @{ type = 'object'; properties = @{
            activer = @{ type = 'string'; description = 'Extensions séparées par des virgules (ex. intl,gd,fileinfo). Vide = voir les extensions actives.' } } } },
    # 17/11 : carnet tldr-pages (497 commandes présentes sur ce PC) : chercher une commande au lieu de l'inventer
    @{ name = 'carnet_commandes'
       description = "Donne la bonne commande pour une action (Windows, PowerShell, page des Paramètres, adb/téléphone, git, winget…) avec des exemples prêts à copier, ou les étapes de Microsoft pour une panne Windows. À utiliser avant d'écrire une commande dont tu n'es pas sûr, au lieu de l'inventer."
       inputSchema = @{ type = 'object'; properties = @{
            quoi = @{ type = 'string'; description = "2 à 5 mots tirés de la demande du moment : le verbe, puis ce qu'il vise (logiciel, fichier, réglage…)" } }; required = @('quoi') } },
    # 28/11 (refonte, étape B) : Goose avait inventé quel modèle avait répondu ; le dossier de demande le dit
    @{ name = 'qui_a_repondu'
       description = "Dit qui a traité les dernières demandes d'oOTA (outil, Goose et son modèle, juge, relances), lu dans son dossier. Ne devine jamais un modèle : appelle cet outil."
       inputSchema = @{ type = 'object'; properties = @{
            combien = @{ type = 'integer'; description = 'Nombre de demandes (1 par défaut)' } } } }
)

while ($null -ne ($ligne = $in.ReadLine())) {
    if (-not $ligne.Trim()) { continue }
    try { $msg = $ligne | ConvertFrom-Json } catch { continue }
    $id = $msg.id
    switch ($msg.method) {
        'initialize' {
            $v = '2024-11-05'; if ($msg.params.protocolVersion) { $v = $msg.params.protocolVersion }
            Reply $id @{ protocolVersion = $v; capabilities = @{ tools = @{} }; serverInfo = @{ name = 'pc'; version = '1.0' } }
        }
        'ping'       { Reply $id @{} }
        'tools/list' { Reply $id @{ tools = $tools } }
        'tools/call' {
            $a = $msg.params.arguments; $erreur = $false
            try {
                switch ($msg.params.name) {
                    'localiser'        { $p = @{ Quoi = $a.quoi }; if ($a.action -eq 'ouvrir') { $p.Action = 'ouvrir' }; $texte = Lancer 'localiser.ps1' $p }
                    'mesurer_fichiers' { $texte = Lancer 'mesurer-fichiers.ps1' @{ Dossier = $a.dossier; Filtre = $(if ($a.filtre) { $a.filtre } else { 'tout' }); Operation = $a.operation; SousDossiers = $(if ($a.sous_dossiers) { $a.sous_dossiers } else { 'non' }) } }
                    'inspecter_projet' { $texte = Lancer 'inspecter-projet.ps1' @{ Depot = $a.depot; Dossier = $a.dossier } }
                    'php_extensions'   { $texte = if ($a.activer) { Lancer 'php-extensions.ps1' @{ Activer = $a.activer } } else { Lancer 'php-extensions.ps1' @{} } }
                    'carnet_commandes' { $texte = Lancer 'carnet-commandes.ps1' @{ Quoi = $a.quoi } }
                    'qui_a_repondu'    { $texte = Lancer 'qui-a-repondu.ps1' @{ Combien = $(if ($a.combien) { [string]$a.combien } else { '' }) } }
                    'tester_page'      { $texte = Lancer 'tester-page.ps1' @{ Adresse = $a.adresse; Dossier = $a.dossier } }
                    'lancer_en_fond'   { $texte = Lancer 'lancer-en-fond.ps1' @{ Programme = $a.programme; Arguments = $a.arguments; Dossier = $a.dossier; Attendre = $(if ($a.attendre) { [string]$a.attendre } else { '' }) } }
                    default            { $texte = "Outil inconnu : $($msg.params.name)"; $erreur = $true }
                }
            } catch { $texte = "Erreur : $($_.Exception.Message)"; $erreur = $true }
            if (-not "$texte".Trim()) { $texte = 'Aucun résultat.' }
            Reply $id @{ content = @(@{ type = 'text'; text = "$texte".Trim() }); isError = $erreur }
        }
        default {
            if ($null -ne $id) { Send @{ jsonrpc = '2.0'; id = $id; error = @{ code = -32601; message = 'Methode inconnue' } } }
        }
    }
}
