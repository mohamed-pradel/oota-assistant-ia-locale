# Extensions données à Goose selon la demande (idées n°2 et 39, 17/11/2026). Chargé par assistant.ps1 et par le banc d'essai.
#
# Pourquoi : avec tout le profil, Goose recevait 22 outils et 8 024 jetons avant le moindre mot. La mémoire de Goose (4 outils
# + ses consignes), l'analyse de code et la recherche dans les documents en prenaient ~1 800, pour 3, 4 et 12 sessions sur 199
# en 30 jours. Plus il y a d'outils, plus le 4B se trompe d'outil. La mémoire de Goose gardait en plus une fausse méthode
# (« fermer Firefox : Stop-Process -Id 23108 », numéro périmé) : oOTA a sa propre mémoire, celle de Goose n'est plus chargée.
# Idée n°39 : Goose prenait des passages du journal (recherche dans les documents) pour l'emplacement d'un FICHIER. Sans cette
# extension, il passe par pc__localiser ; elle n'est donnée que si la demande porte sur le CONTENU des documents.

$reDemandeContenuDocs = "(?i)r[ée]sum.{0,40}(documents?|fichiers?|pdf|cours|notes?)\b|que (dit|disent)|qu.est-ce qu.(il|elle|ils|elles) (dit|disent|y a)|\bcontenu\b|d.apr[èe]s mes|selon mes|dans mes (documents|notes|cours)|o[uù] (j.ai|est-ce que j.ai) (not|[ée]crit|parl)|j.avais not|\bnot[ée] (quelque part|dans)"
$reDemandeCode = '(?i)\bcode\b|\bscripts?\b|\bprojets?\b|\bbugs?\b|\bfonctions?\b|python|\bphp\b|html|javascript|\.js\b|\bsite\b|\bjeux?\b|\bpages?\b|composer|symfony|\bclasses?\b'

function Extensions-Goose([string]$Demande, [switch]$Docs, [string]$Fiche = 'aucune') {
    $racine = Split-Path $PSScriptRoot   # dossier d'oOTA (ce fichier est dans outils\)
    $integrees = @('developer', 'tom', 'todo')   # tom = rappel relu à chaque tour (GOOSE_MOIM_MESSAGE_FILE), todo = suivi des longues tâches
    if ($Demande -match $reDemandeCode) { $integrees += 'analyze' }
    if ($Docs) { $integrees += 'computercontroller' }   # fichiers Word / PDF / Excel
    $a = @('--no-profile', '--with-builtin', ($integrees -join ','))
    # \" : PowerShell 5.1 met l'argument entre guillemets (il contient des espaces) sans échapper ceux de l'intérieur
    $a += @('--with-extension', "pc:powershell -NoProfile -ExecutionPolicy Bypass -File \`"$racine\outils\mcp-pc.ps1\`"")
    $a += @('--with-extension', "internet:powershell -NoProfile -ExecutionPolicy Bypass -File \`"$env:USERPROFILE\.agents\skills\recherche-web\mcp-web.ps1\`"")
    if ($Fiche -eq 'chercher-documents' -or $Demande -match $reDemandeContenuDocs) {
        $py = if (Test-Path 'C:\Python314\python.exe') { 'C:\Python314\python.exe' } else { 'python' }
        $a += @('--with-extension', "documents:$py -I \`"$racine\amelioration\connaissances.py\`" mcp")
    }
    , $a
}
