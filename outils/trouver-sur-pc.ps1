# trouver-sur-pc.ps1 : cherche dans la carte de la machine (connaissances\carte_machine.md) un programme, un raccourci,
# une page de Paramètres, un panneau, un dossier ou une catégorie de logiciels, et donne la commande pour l'ouvrir.
# Ne modifie rien. Avec -Ouvrir, lance SEULEMENT le meilleur résultat trouvé dans la carte (ouvrir n'est pas modifier).
# Usage :
#   powershell -NoProfile -ExecutionPolicy Bypass -File "<projet>\outils\trouver-sur-pc.ps1" -Quoi "calculatrice"
#   ... -Quoi "paramètres bluetooth" -Ouvrir
#   ... -Quoi "retoucher des photos"          (-> la ligne CATÉGORIE retouche photo et images)
# Si la carte manque ou a plus de 7 jours, elle est régénérée d'abord (carte-machine.ps1 -SansTailles, ~15 s).
# Créé le 11/11/2026 (nuit, PLAN_NUIT.md tâche A).
param([Parameter(Mandatory = $true)][string]$Quoi, [switch]$Ouvrir, [int]$Max = 8)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$carte = if ($env:OOTA_CARTE) { $env:OOTA_CARTE } else { Join-Path (Split-Path $PSScriptRoot) 'connaissances\carte_machine.md' }   # OOTA_CARTE : tests
if (-not (Test-Path $carte) -or ((Get-Date) - (Get-Item $carte).LastWriteTime).TotalDays -gt 7) {
    Write-Output "(carte absente ou de plus de 7 jours : régénération, ~15 s)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'carte-machine.ps1') -SansTailles | Out-Null
}
function Simple([string]$t) {
    $t = [regex]::Replace("$t", '[\uD800-\uDFFF]', '')
    try { $n = $t.Normalize([Text.NormalizationForm]::FormD) } catch { return $t.ToLower() }
    (-join ($n.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })).ToLower()
}
# synonymes fréquents (ce que dit l'utilisateur -> ce qui est écrit dans la carte)
$synonymes = @{ 'calculette' = 'calculatrice'; 'reglage' = 'parametres'; 'reglages' = 'parametres'; 'wifi' = 'wi-fi'; 'navigateur' = 'navigateur'; 'internet' = 'navigateur';
    'retoucher' = 'retouche'; 'retouche' = 'retouche'; 'dessiner' = 'dessin'; 'montage' = 'video'; 'videos' = 'video'; 'film' = 'video'; 'films' = 'video'; 'musique' = 'musique'; 'ecouter' = 'musique';
    'traitement' = 'bureautique'; 'texte' = 'bureautique'; 'tableur' = 'bureautique'; 'zip' = 'compression'; 'decompresser' = 'compression'; 'archive' = 'compression'; 'antivirus' = 'securite';
    'programmer' = 'developpement'; 'coder' = 'developpement'; 'code' = 'developpement'; 'jouer' = 'jeux'; 'jeu' = 'jeux'; 'discuter' = 'communication'; 'appel' = 'communication'; 'visio' = 'communication';
    'taches' = 'gestionnaire des taches'; 'peripheriques' = 'gestionnaire de peripheriques'; 'luminosite' = 'ecran'; 'resolution' = 'ecran'; 'souris' = 'souris'; 'imprimer' = 'imprimante'; 'imprimantes' = 'imprimante';
    'veille' = 'alimentation'; 'demarrage' = 'demarrage'; 'mises' = 'windows update'; 'maj' = 'windows update'; 'telechargements' = 'telechargements'; 'corbeille' = 'corbeille'; 'carte graphique' = 'carte graphique' }
$vides = '^(ouvre|ouvrir|ouvres|lance|lancer|affiche|afficher|montre|va|vas|aller|dans|sur|les|des|une|un|le|la|de|du|mes|mon|ma|moi|pour|avec|quel|quels|quelle|quelles|est|ce|que|qui|j|ai|je|tu|peux|stp|svp|logiciel|logiciels|programme|programmes|application|applications|appli|page|cette|et|en|a|au|aux|me|l|d|c|y|il|faire|utiliser|installe|installes|qu|quoi|est-ce|se|s|lancent|demarrent|tout|tous|seul|seuls|seules|automatiquement)$'
$q = Simple $Quoi
$mots = @(($q -split "[^a-z0-9+#-]+") | Where-Object { $_ -and $_ -notmatch $vides })
$termes = New-Object System.Collections.ArrayList
foreach ($m in $mots) {
    $t = if ($synonymes.ContainsKey($m) -and -not ($m -eq 'taches' -and $q -match 'planifi')) { $synonymes[$m] } else { $m }   # « tâches planifiées » ≠ gestionnaire des tâches
    if ($t.Length -ge 6 -and $t -notmatch ' ') { $t = $t.Substring(0, [math]::Max(5, $t.Length - 2)) }   # « retoucher » -> « retouch », « photos » -> « phot »
    elseif ($t.Length -ge 5 -and $t -match 's$') { $t = $t.TrimEnd('s') }
    if ($t -notin $termes) { [void]$termes.Add($t) }
}
if (-not $termes.Count) { Write-Output "Rien à chercher dans « $Quoi »."; exit 1 }
$veutParam = $q -match 'parametre|reglage'
$veutCategorie = $q -match "\bpour\b|quels? (logiciel|programme|appli)|qu.est-ce que j.ai|ai[- ]je|j.ai quoi"
$veutDossier = $q -match '\bdossier|\bmes (documents|telechargements|images|photos|videos|musiques?)\b|\b(mon|le) bureau\b|corbeille'
# « paramètres » / « réglages » choisit le TYPE de ligne (bonus plus bas), ce n'est pas un mot à trouver dans le nom
if ($veutParam -and $termes.Count -gt 1) { $termes = [Collections.ArrayList]@($termes | Where-Object { $_ -notmatch '^parametr' }) }
$lignes = [IO.File]::ReadAllLines($carte, [Text.Encoding]::UTF8) | Where-Object { $_ -match '^- [A-ZÀÂÇÉÈÊÎÔÛ-]+ ' }   # « TÂCHE PLANIFIÉE » : Â compris
$parType = @{}
$notes = foreach ($l in $lignes) {
    $s = Simple $l
    $avantLancer = ($s -split ' — lancer : ')[0]
    # NOM = ce qui suit l'étiquette (APPLI, PARAMÈTRES [thème]…) jusqu'au premier « — » ou « : » ; le reste (thème, catégorie, liste) compte moins
    $corps = $avantLancer -replace '^- [a-z-]+(?: [a-z-]+)?? ?', ''
    $theme = ''; if ($corps -match '^\[([^\]]*)\]\s*(.*)$') { $theme = $Matches[1]; $corps = $Matches[2] }
    $nom = ($corps -split ' — | : ')[0]
    if ($s -match '^- (pc|processeur|ram|carte graphique|disque|ecran|batterie|bios|windows|langue|lecteur) ') { $nom = $avantLancer }   # lignes du résumé : tout compte (« CARTE GRAPHIQUE : NVIDIA… »)
    $reste = $theme + ' ' + $corps.Substring([math]::Min($corps.Length, $nom.Length))
    # 15/11/2026 : l'étiquette (DÉMARRAGE, IMPRIMANTE, LECTEUR, NAVIGATEUR…) était retirée avant la recherche : « programmes au
    # démarrage » ne trouvait AUCUNE ligne DÉMARRAGE (Goose a conclu « aucun programme au démarrage », alors qu'il y en a 12).
    $etiquette = if ($l -cmatch '^- ([A-ZÀÂÇÉÈÊÎÔÛ-]{2,}(?: [A-ZÀÂÇÉÈÊÎÔÛ-]{2,})*)(?=[ :])') { Simple $Matches[1] } else { '' }   # en MAJUSCULES dans la carte
    $n = 0; $trouves = 0
    foreach ($t in $termes) {
        $re = '(^|[^a-z0-9])' + [regex]::Escape($t)   # début de mot seulement (« son » ne doit pas trouver « personnalisation »)
        $poids = 1 + [math]::Min(2, $t.Length / 6)
        if ($nom -match $re) { $n += $poids; $trouves++ } elseif ($etiquette -match $re) { $n += 0.9 * $poids; $trouves++; $parType[$etiquette] = 1 + [int]$parType[$etiquette] } elseif ($reste -match $re) { $n += 0.35 * $poids; $trouves++ }
    }
    if (-not $n) { continue }
    if ($trouves -lt $termes.Count) { $n *= 0.6 }   # tous les mots trouvés = bien mieux
    if ($s -match '^- parametres ' -and $veutParam) { $n += 1.5 }
    if ($s -match '^- categorie ' -and $veutCategorie) { $n += 2 }
    if ($s -match '^- dossier ' -and $veutDossier) { $n += 1.5 }
    if ($s -match '^- (appli|panneau) ') { $n += 0.4 }                    # se lancent toujours
    if ($s -match '^- programme ' -and $s -match 'pas de lanceur') { $n -= 0.5 }
    if ($s -match 'composants systeme|desinstall|uninstall|reset|website|site web|manual|\(cible speciale\)') { $n -= 1.5 }
    # 29/11/2026 (soir, cas g50) : « ouvre 7-Zip » a ouvert « 7-Zip Help » (à égalité avec le gestionnaire, nom plus court). Une aide,
    # un lisez-moi ou une notice n'est pas le programme : elle ne passe devant que si on la demande.
    if ($q -notmatch '\b(aide|help|manuel|notice|documentation|doc|lisez-moi|readme)\b' -and ($nom -match '\b(help|aide|readme|lisez-moi|documentation|manuel)\b' -or $avantLancer -match '\.(chm|pdf|txt|url|html?)\b')) { $n -= 1.5 }
    [pscustomobject]@{ note = [math]::Round($n, 2); long = $nom.Length; ligne = $l }
}
# Question sur un TYPE de lignes (« programmes au démarrage », « mes imprimantes ») : on donne toute la liste, pas seulement 8 lignes
if ($parType.Count -and ($parType.Values | Measure-Object -Maximum).Maximum -gt $Max) { $Max = [math]::Min(40, ($parType.Values | Measure-Object -Maximum).Maximum + 6) }   # + les lignes d'autres types mieux notées (Paramètres…)
# à note égale, le nom le plus court (« VLC media player » avant « VLC media player skinned »)
$top = @($notes | Sort-Object @{ e = 'note'; Descending = $true }, @{ e = 'long'; Descending = $false } | Select-Object -First $Max)
if (-not $top.Count) { Write-Output "PAS TROUVÉ dans la carte : « $Quoi » (mots cherchés : $($termes -join ', ')). Essaie un autre mot, ou cherche le programme avec Get-StartApps."; exit 1 }
Write-Output "Résultats pour « $Quoi » (mots cherchés : $($termes -join ', ')) :"
$top | ForEach-Object { Write-Output ("[{0}] {1}" -f $_.note, $_.ligne) }
if ($Ouvrir) {
    $premier = $top[0].ligne
    if ($premier -notmatch ' — lancer : Start-Process (.+)$') { Write-Output "`nÉCHEC : le meilleur résultat n'a pas de commande pour l'ouvrir."; exit 1 }
    $commande = "Start-Process $($Matches[1])"
    if ($commande -match '(?i)regedit|format|diskpart|cmd\.exe|powershell') { Write-Output "`nPas ouvert automatiquement (outil sensible) : $commande"; exit 0 }
    if ($top.Count -ge 2 -and $top[1].note -eq $top[0].note -and ($top[1].ligne -split ' — ')[0] -ne ($premier -split ' — ')[0]) { Write-Output "`n(Deux résultats à égalité : j'ouvre le premier.)" }
    # jamais Invoke-Expression : un nom de raccourci pourrait contenir du code. On ne lance qu'un chemin entre guillemets.
    if ($commande -notmatch '^Start-Process (?:(explorer\.exe) )?"([^"]+)"$') { Write-Output "`nÉCHEC : commande inattendue, pas lancée : $commande"; exit 1 }
    $prog = $Matches[1]; $cible = $Matches[2]
    # un DOCUMENT demandé (« ouvre courses.txt ») ou un programme (« ouvre le Bloc-notes ») : un programme peut rouvrir d'anciens fichiers
    $docOuvert = (-not $prog) -and $cible -notmatch '(?i)\.(exe|lnk|url|appref-ms|msc|cpl)$|^shell:' -and (Test-Path -LiteralPath $cible -PathType Leaf)
    # 29/11/2026 (soir, cas g48) : « OUVERT : Start-Process … » ne disait que la commande lancée ; le juge n'y voyait pas de preuve, Goose
    # relançait et ouvrait une 2e calculatrice. La preuve, c'est une fenêtre apparue (ou déjà là, au nom de la chose) : elle est cherchée 10 s.
    if (-not ('OotaOuv.W' -as [type])) {
        Add-Type -Namespace OotaOuv -Name W -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
public delegate bool EnumProc(IntPtr h, IntPtr l);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
public static System.Collections.Generic.List<string> Lister() {
  var l = new System.Collections.Generic.List<string>();
  EnumWindows((h, x) => { if (IsWindowVisible(h)) { var s = new System.Text.StringBuilder(512); GetWindowText(h, s, 512); if (s.Length > 0) l.Add(h.ToInt64() + "|" + s.ToString()); } return true; }, IntPtr.Zero);
  return l; }
'@
    }
    $avantF = @{}; foreach ($w in [OotaOuv.W]::Lister()) { $avantF[($w -split '\|', 2)[0]] = $true }
    $nomVise = (($premier -split ' — ')[0] -replace '^\s*\S+\s+', '').Trim()   # « APPLI Calculatrice » -> « Calculatrice »
    try {
        if ($prog) { Start-Process -FilePath $prog -ArgumentList "`"$cible`"" } else { Start-Process -FilePath $cible }
    } catch { Write-Output "`nÉCHEC à l'ouverture : $($_.Exception.Message)"; exit 1 }
    $vue = $null; $fin = (Get-Date).AddSeconds(10)
    while (-not $vue -and (Get-Date) -lt $fin) {
        Start-Sleep -Milliseconds 500
        foreach ($w in [OotaOuv.W]::Lister()) {
            $h, $titre = $w -split '\|', 2
            if (-not $avantF.ContainsKey($h) -or ($nomVise.Length -ge 4 -and (Simple $titre).Contains((Simple $nomVise)))) { $vue = $titre; $hVue = $h; break }
        }
    }
    # 09/12/2026 (2e essai, point 6) : « écris dedans : … » juste après doit viser CETTE fenêtre (outils\ecrire-dans-fenetre.ps1)
    if ($vue) { try { $fEtat = if ($env:OOTA_FENETRE_ETAT) { $env:OOTA_FENETRE_ETAT } else { Join-Path $env:LOCALAPPDATA 'oOTA\derniere-fenetre.json' }
        [IO.File]::WriteAllText($fEtat, (@{ handle = [long]$hVue; titre = $vue; date = (Get-Date).ToString('o'); document = $docOuvert } | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding $false)) } catch {} }
    if ($vue) { Write-Output "`nOUVERT : $commande (vérifié : fenêtre « $vue » à l'écran)" }
    else { Write-Output "`nOUVERT : $commande (lancé, mais aucune fenêtre nouvelle vue en 10 s : il démarre peut-être encore)" }
}
