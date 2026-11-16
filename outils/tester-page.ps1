# Teste une page web locale ou en ligne et donne la VRAIE raison d'une erreur.
# Pourquoi (16/11/2026, installation d'oOTA-v2) : dans PowerShell 5.1, Invoke-WebRequest s'arrête sur une erreur 500 et CACHE le contenu
# de la page, qui contenait pourtant le message exact (« …Please install the "intl" extension… »). Goose a tourné 2 tours sans le voir,
# et sans trouver le journal de l'application. Ce script lit la page même en erreur, en sort le message, et lit les journaux du projet.
# Usage : tester-page.ps1 -Adresse http://127.0.0.1:8000 [-Dossier "C:\chemin\du\projet"]
param([Parameter(Mandatory)][string]$Adresse, [string]$Dossier = '')
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
if ($Adresse -notmatch '^https?://') { $Adresse = "http://$Adresse" }
Add-Type -AssemblyName System.Web -ErrorAction SilentlyContinue

$code = 0; $corps = ''; $erreurReseau = ''
$sw = [Diagnostics.Stopwatch]::StartNew()
try {
    $r = Invoke-WebRequest $Adresse -UseBasicParsing -TimeoutSec 30 -MaximumRedirection 5
    $code = [int]$r.StatusCode; $corps = [string]$r.Content
} catch {
    $rep = $_.Exception.Response
    if ($rep) {
        $code = [int]$rep.StatusCode
        try { $corps = (New-Object IO.StreamReader($rep.GetResponseStream())).ReadToEnd() } catch {}
    } else { $erreurReseau = $_.Exception.Message }
}
$duree = [math]::Round($sw.Elapsed.TotalSeconds, 1)

Write-Output "ADRESSE : $Adresse"
if ($erreurReseau) {
    Write-Output "CODE HTTP : aucun (la page ne répond pas : $erreurReseau)"
    Write-Output "Le serveur n'est sans doute pas lancé, ou pas sur ce port : vérifie avec Get-NetTCPConnection -State Listen -LocalPort <port>."
} else {
    Write-Output "CODE HTTP : $code ($(if ($code -ge 200 -and $code -lt 300) { 'la page marche' } elseif ($code -ge 500) { "erreur du programme sur le serveur" } elseif ($code -ge 400) { 'page refusée ou introuvable' } else { 'redirection' })) en $duree s"
    $titre = [Web.HttpUtility]::HtmlDecode(([regex]::Match($corps, '(?is)<title>(.*?)</title>').Groups[1].Value -replace '\s+', ' ').Trim())
    if ($titre) { Write-Output "TITRE DE LA PAGE : $($titre.Substring(0, [math]::Min(400, $titre.Length)))" }
    if ($code -ge 400) {
        # message d'erreur des pages de débogage courantes (Symfony, Laravel, Django, Express), sinon le texte visible du début
        $motifs = '(?is)class="exception-message[^"]*"[^>]*>(.*?)</', '(?is)<h1[^>]*>(.*?)</h1>', '(?is)"message"\s*:\s*"(.*?)"', '(?is)<pre[^>]*>(.*?)</pre>'
        $msg = ''
        foreach ($m in $motifs) { $x = [regex]::Match($corps, $m); if ($x.Success -and $x.Groups[1].Value.Trim()) { $msg = $x.Groups[1].Value; break } }
        if (-not $msg) { $msg = $corps -replace '(?is)<(script|style)[^>]*>.*?</\1>', ' ' }
        $msg = ([Web.HttpUtility]::HtmlDecode(($msg -replace '<[^>]+>', ' ')) -replace '\s+', ' ').Trim()
        if ($msg -and $msg -ne $titre) { Write-Output "MESSAGE D'ERREUR : $($msg.Substring(0, [math]::Min(600, $msg.Length)))" }
    }
}

# 16/11 : la page répondait 200 mais s'affichait « toute cassée » : son CSS et son JS répondaient 404 (php -S sans routeur). Un site
# marche seulement si ses ressources (styles, scripts, images) se chargent aussi : on les teste toutes (40 au plus).
$ressourcesKo = @()
if ($code -ge 200 -and $code -lt 300 -and $corps) {
    $base = [Uri]$Adresse
    $liens = @([regex]::Matches($corps, '(?i)<(?:link|script|img|source)\b[^>]*?(?:href|src)="([^"#]+)"') | ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -notmatch '^(data:|mailto:|javascript:)' -and ($_ -match '\.(css|js|mjs|png|jpe?g|webp|gif|svg|ico|woff2?)(\?|$)' -or $_ -match '/assets?/|/build/|/static/') } | Select-Object -Unique | Select-Object -First 40)
    foreach ($l in $liens) {
        $u = try { [Uri]::new($base, $l) } catch { continue }
        if ($u.Host -ne $base.Host) { continue }   # ressources d'autres sites (polices Google…) : pas testées
        $cr = 0
        try { $cr = [int](Invoke-WebRequest $u.AbsoluteUri -UseBasicParsing -TimeoutSec 15 -Method Get).StatusCode } catch { $cr = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 } }
        if ($cr -lt 200 -or $cr -ge 400) { $ressourcesKo += "$cr $($u.AbsolutePath)" }
    }
    if ($liens.Count) {
        if ($ressourcesKo) {
            Write-Output "RESSOURCES EN ERREUR : $($ressourcesKo.Count) sur $($liens.Count) (la page s'affiche sans style ou sans script : elle est CASSÉE pour l'utilisateur)"
            $ressourcesKo | Select-Object -First 8 | ForEach-Object { "  $_" }
            Write-Output "À FAIRE : une ressource en 404 alors que la page marche vient souvent du serveur web : avec php -S, relance le serveur avec le routeur d'oOTA (arguments : -S 127.0.0.1:8000 -t public "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\outils\routeur-php.php") : il sert les vrais fichiers et passe les autres à l'application (Symfony AssetMapper, Laravel). Sinon, cherche comment ce projet construit ses fichiers (README)."
        } else { Write-Output "RESSOURCES : $($liens.Count) testées (styles, scripts, images), toutes OK" }
    }
}

# Journaux de l'application (Symfony var\log, Laravel storage\logs, autres *.log récents à la racine)
if ($Dossier -and (Test-Path $Dossier)) {
    $journaux = @(Get-ChildItem (Join-Path $Dossier 'var\log'), (Join-Path $Dossier 'var\logs'), (Join-Path $Dossier 'storage\logs'), (Join-Path $Dossier 'logs') -Filter *.log -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 2)
    if ($journaux) {
        foreach ($j in $journaux) {
            $lignes = @(Get-Content $j.FullName -Tail 400 -ErrorAction SilentlyContinue | Where-Object { $_ -match '(?i)\.(CRITICAL|ERROR|EMERGENCY|ALERT)\b|\b(Fatal|Exception|Uncaught)\b' } | Select-Object -Last 3)
            Write-Output "JOURNAL $($j.FullName) (modifié le $($j.LastWriteTime.ToString('dd/MM HH:mm'))) : $(if ($lignes) { '' } else { 'aucune erreur récente' })"
            $lignes | ForEach-Object { $l = ($_ -replace '\s+', ' ').Trim(); "  $($l.Substring(0, [math]::Min(500, $l.Length)))" }
        }
    } else { Write-Output "JOURNAL : aucun fichier .log trouvé dans var\log, var\logs, storage\logs ni logs du projet." }
}
if ($code -ge 500) { Write-Output "À FAIRE : lis le MESSAGE D'ERREUR ci-dessus mot à mot : il dit ce qui manque. Corrige cette cause, puis reteste la page." }
