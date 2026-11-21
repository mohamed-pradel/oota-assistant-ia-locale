# Banc des CONVERSATIONS d'oOTA (nuit du 12/11/2026) : plusieurs tours d'affilée dans une même fenêtre, en simulation.
# Vérifie que la suite d'une conversation est comprise (« et une fourmi ? », « de quoi on parlait ? »…).
# Usage : banc-conversations.ps1
$ici = $PSScriptRoot
$assistant = Join-Path (Split-Path $ici) 'assistant.ps1'
$env:OOTA_SANS_TABLEAU = '1'
$env:OOTA_CONVERSATION = Join-Path $env:TEMP 'oota_banc_conv2.json'
$OutputEncoding = New-Object Text.UTF8Encoding $false   # 21/11/2026 : sinon le tuyau envoie en ASCII (« araignée » -> « araign?e »)
$scenarios = @(
    @{ nom = 'suite-culture'; tours = @('Combien de pattes a une araignée ?', 'et une fourmi ?'); attendu = '\b(6|six)\b' },
    @{ nom = 'suite-idee'; tours = @('Donne-moi une idée de garniture pour un gâteau au chocolat.', 'de quoi on parlait ?'); attendu = 'g[âa]teau|chocolat|garniture' },
    @{ nom = 'suite-capitale'; tours = @('Quelle est la capitale de l''Italie ?', 'et combien d''habitants elle a ?'); attendu = 'Rome|millions?' },
    @{ nom = 'compliment-milieu'; tours = @('Qui a peint la Joconde ?', 'merci, t''es top'); attendu = 'merci|plaisir|rien' },
    @{ nom = 'suite-calcul'; tours = @('Combien font 12 fois 12 ?', 'et divisé par 2 ?'); attendu = '\b72\b' },
    @{ nom = 'reformuler'; tours = @('tu peut oi', 'je voulais dire : quelle heure est-il ?'); attendu = '\d{1,2}:\d{2}|\d+\s?h' },
    # 16/11/2026 : « et dans mes documents ? » était recopié puis cherché comme un sujet (« contrat assurance auto ») au lieu de refaire la demande
    @{ nom = 'suite-detail'; tours = @("c'est quoi les 3 plus gros fichier dans mes telechargement ?", 'et dans mes documents ?'); attendu = 'mesurer_fichiers[\s\S]*Documents' }
)
$ok = 0
foreach ($sc in $scenarios) {
    Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
    $entree = (@($sc.tours) + 'quitter') -join "`n"
    $chrono = [Diagnostics.Stopwatch]::StartNew()
    $sortie = ($entree | & powershell -NoProfile -ExecutionPolicy Bypass -File $assistant -Simuler | Out-String)
    $sortie = $sortie -replace '\x1b\[[0-9;]*m', ''   # 16/11 : les couleurs de l'affichage (gras = code ANSI) collaient au chiffre (« m72 »)
    $s = [math]::Round($chrono.Elapsed.TotalSeconds)
    # la réponse du DERNIER tour : tout ce qui suit la dernière ligne « → … »
    $morceaux = $sortie -split '(?m)^\s*→'
    $fin = $morceaux[-1]
    $reussi = $fin -match "(?i)$($sc.attendu)"
    if ($reussi) { $ok++ }
    $court = (($fin -split "`r?`n" | Where-Object { $_.Trim() -and $_ -notmatch '^Toi' }) | Select-Object -First 4) -join ' / '
    Write-Host ("[{0}] {1} ({2} s) : {3}" -f $(if ($reussi) { 'OK  ' } else { 'RATÉ' }), $sc.nom, $s, ($court.Substring(0, [Math]::Min(260, $court.Length)))) -ForegroundColor $(if ($reussi) { 'Green' } else { 'Red' })
}
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
Write-Host "`nConversations : $ok/$($scenarios.Count)" -ForegroundColor Cyan
