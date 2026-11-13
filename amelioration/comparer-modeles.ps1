param([string]$Sortie)
$env:OOTA_SANS_TABLEAU = '1'
$env:OOTA_CONVERSATION = Join-Path (Split-Path $Sortie) 'conv_banc.json'
$assistant = 'C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\assistant.ps1'
$questions = @(
    "Salut, félicitations pour avoir créé le jeu du serpent.",
    "Bravo, j'ai réussi mon examen !",
    "Tu as créé un jeu aujourd'hui, peux-tu me dire ce que tu as fait ?",
    "ton tableau de bord est super",
    "Quelle est la capitale de l'Australie ?",
    "Si je pars à 14 h et que le trajet dure 2 h 45, j'arrive à quelle heure ?",
    "Explique-moi en deux phrases pourquoi le ciel est bleu.",
    "Combien de pattes a une araignée ?",
    "Quelle est ma date de naissance ?",
    "J'ai 3 pommes, j'en mange une et j'en achète 5. Combien j'en ai ?",
    "Écris une phrase pour souhaiter bon anniversaire à ma sœur.",
    "Qui a écrit Les Misérables ?"
)
$res = @()
foreach ($m in 'qwen3.5:4b', 'qwen3:8b') {
    foreach ($q in $questions) {
        Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
        $c = [Diagnostics.Stopwatch]::StartNew()
        $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $assistant -Simuler -Question "!modele $m $q" 2>&1 | Out-String)
        $s = [math]::Round($c.Elapsed.TotalSeconds, 1)
        $rep = ($out -split "`n" | Where-Object { $_ -notmatch '^===|^\s*Forcer|^\s*→' }) -join "`n"
        $res += [pscustomobject]@{ modele = $m; question = $q; secondes = $s; reponse = $rep.Trim() }
        $res | ConvertTo-Json -Depth 3 | Set-Content $Sortie -Encoding UTF8
    }
}
Remove-Item $env:OOTA_CONVERSATION -ErrorAction SilentlyContinue
"fini"
