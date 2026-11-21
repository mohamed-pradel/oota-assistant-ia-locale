# Banc « un spécialiste par sujet pour les questions courantes » (idée n°70, 21/11/2026)
# Question : pour une question courante que oOTA donne aujourd'hui au 8B (type « simple »), un spécialiste (gemma4 pour la
# traduction et la reformulation, deepseek-r1 pour les énigmes, qwen3:14b pour « pourquoi / comment ») répond-il VRAIMENT mieux,
# et à quel prix en temps ? Même consigne que la voie « simple » d'oOTA (seul le modèle change), passée par la vraie fonction
# Repondre (tutoiement, style). Les réponses sont rangées sous des lettres A / B tirées au hasard, pour être notées à l'aveugle ;
# la correspondance est dans un fichier à part.
# Usage : powershell -File amelioration\banc-specialistes.ps1 [-Sortie dossier]
param([string]$Sortie = (Join-Path $PSScriptRoot 'rapports'))
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$projet = Split-Path $PSScriptRoot
$env:OOTA_CHARGER_FONCTIONS = '1'; $env:OOTA_SANS_WT = '1'; $env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_banc_specialistes.json'
$chronoFichier = Join-Path $env:TEMP "oota_banc_specialistes_chrono_$PID.csv"; $env:OOTA_CHRONO = $chronoFichier
Push-Location $projet; . .\assistant.ps1 *> $null; Pop-Location

$cas = @(
    @{ id = 'ciel';      q = 'Pourquoi le ciel est bleu ?';                                                   sp = 'qwen3:14b' }
    @{ id = 'virus';     q = 'Quelle différence entre un virus et une bactérie ?';                             sp = 'qwen3:14b' }
    @{ id = 'basilic';   q = 'Comment conserver le basilic ?';                                                 sp = 'qwen3:14b' }
    @{ id = 'hijra';     q = 'ça veut dire quoi hijra';                                                        sp = 'qwen3:14b' }
    @{ id = 'ram';       q = "c'est quoi la différence entre la RAM et le stockage ?";                         sp = 'qwen3:14b' }
    @{ id = 'trad-en';   q = "traduis en anglais : je suis désolé pour le retard, je t'envoie le dossier demain matin"; sp = 'gemma4:12b' }
    @{ id = 'trad-es';   q = 'traduis en espagnol : où se trouve la gare la plus proche ?';                    sp = 'gemma4:12b' }
    @{ id = 'poli';      q = "reformule plus poliment : t'as toujours pas payé ce que tu me dois";             sp = 'gemma4:12b' }
    @{ id = 'fautes';    q = "corrige les fautes : sa fait longtemp que je tai pas vu, tu me manque";          sp = 'gemma4:12b' }
    @{ id = 'machines';  q = 'Si 5 machines font 5 objets en 5 minutes, combien de temps faut-il à 100 machines pour faire 100 objets ?'; sp = 'deepseek-r1:14b' }
    @{ id = 'chaussettes'; q = "J'ai 10 chaussettes noires et 10 blanches dans un tiroir, dans le noir. Combien dois-je en prendre pour être sûr d'avoir une paire ?"; sp = 'deepseek-r1:14b' }
)
# la consigne de la voie « simple » d'oOTA pour une question qui ne parle ni de l'utilisateur ni d'oOTA (assistant.ps1, branche 'simple')
$sys = @{ role = 'system'; content = "Tu t'appelles oOTA, l'assistante de l'utilisateur. Réponds en français, clairement et brièvement, à la question posée.`n`n$(Maintenant)`n`n$regleSansOutil`n`n$rappelStyle" }

$resultats = @()
$hasard = New-Object Random
# regroupé par modèle : un seul chargement par modèle (le temps de chargement est noté à part, voir chrono)
$ordre = @($cas | ForEach-Object { [pscustomobject]@{ c = $_; m = $modele8b } }) + @($cas | Sort-Object { $_.sp } | ForEach-Object { [pscustomobject]@{ c = $_; m = $_.sp } })
foreach ($o in $ordre) {
    $c = $o.c; $m = $o.m
    $avant = if (Test-Path $chronoFichier) { @(Get-Content $chronoFichier).Count } else { 0 }
    $t = [Diagnostics.Stopwatch]::StartNew()
    $num = if ($m -eq $modele8b) { 0 } else { 900 }   # le 8B sans limite, comme dans oOTA ; un 14B limité (vitesse)
    try { $rep = Repondre (Avec-Style @($sys, @{ role = 'user'; content = $c.q })) $m $num -Silencieux } catch { $rep = "ERREUR : $_" }
    $s = [math]::Round($t.Elapsed.TotalSeconds, 1)
    $charge = 0; $l = @(Get-Content $chronoFichier -ErrorAction SilentlyContinue | Select-Object -Skip $avant); if ($l.Count) { $charge = [double](($l[-1] -split ';')[4] -replace ',', '.') }
    Write-Host ("{0,-12} {1,-16} {2,6} s (chargement {3:N0} s)" -f $c.id, $m, $s, $charge)
    $resultats += [pscustomobject]@{ id = $c.id; question = $c.q; modele = $m; secondes = $s; chargement_s = $charge; reponse = $rep }
}
# lettres au hasard pour noter à l'aveugle
$aveugle = @(); $cles = @()
foreach ($c in $cas) {
    $deux = @($resultats | Where-Object { $_.id -eq $c.id })
    if ($hasard.Next(2)) { [array]::Reverse($deux) }
    $aveugle += [pscustomobject]@{ id = $c.id; question = $c.q; A = $deux[0].reponse; B = $deux[1].reponse }
    $cles += [pscustomobject]@{ id = $c.id; A = $deux[0].modele; B = $deux[1].modele; A_s = $deux[0].secondes; B_s = $deux[1].secondes; A_charge = $deux[0].chargement_s; B_charge = $deux[1].chargement_s }
}
$jour = Get-Date -Format 'yyyyMMdd_HHmm'
New-Item -ItemType Directory -Force $Sortie | Out-Null
$aveugle | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Sortie "banc-specialistes-$jour-aveugle.json") -Encoding UTF8
$cles | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Sortie "banc-specialistes-$jour-cles.json") -Encoding UTF8
Write-Host "FINI : $(Join-Path $Sortie "banc-specialistes-$jour-aveugle.json")"
Remove-Item $chronoFichier -ErrorAction SilentlyContinue
