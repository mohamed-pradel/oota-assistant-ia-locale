# Entretien du soir (lancé chaque jour par le Planificateur de tâches) :
# 1. journal des échecs  2. mise à jour de la base de connaissances  3. sauvegarde
# Le compte rendu est ajouté à rapports\entretien.log
$ici = $PSScriptRoot
$log = Join-Path $ici 'rapports\entretien.log'
function Etape([string]$titre, [scriptblock]$code) {
    Add-Content $log "`n[$(Get-Date -Format 'yyyy-MM-dd HH:mm')] $titre" -Encoding UTF8
    # 07/12/2026 (bilan du soir) : « ÉCHEC : 1483/1484 » sans dire quel test : les lignes « RATÉ » étaient coupées par le -Last 5,
    # et il fallait relancer 12 min de tests pour le savoir. Elles sont gardées (20 au plus), en plus des 5 dernières lignes.
    try {
        $sortie = @(& $code 2>&1 | ForEach-Object { "$_" })
        $rates = @($sortie | Where-Object { $_ -match '\bRAT\S{0,2} :' } | Select-Object -First 20)
        $fin = @($sortie | Select-Object -Last 5 | Where-Object { $rates -notcontains $_ })
        @($rates) + @($fin) | ForEach-Object { Add-Content $log "  $_" -Encoding UTF8 }
    }
    catch { Add-Content $log "  ERREUR : $($_.Exception.Message)" -Encoding UTF8 }
}
# Ollama doit tourner pour l'index
if (-not (Get-Process ollama -ErrorAction SilentlyContinue)) {
    $o = "$env:LOCALAPPDATA\Programs\Ollama\ollama app.exe"; if (Test-Path $o) { Start-Process $o; Start-Sleep 15 }
}
# 16/11/2026 : tests de non-régression (sans IA) ; une ligne « ÉCHEC » dans entretien.log = quelque chose est cassé
Etape 'Tests de non-régression' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path (Split-Path $ici) 'tests\lancer-tests.ps1') }
Etape 'Journal des échecs' { & powershell -NoProfile -ExecutionPolicy Bypass -File "$ici\journal-echecs.ps1" }
# Python : celui du PATH (installé n'importe où), sinon l'emplacement habituel
$python = (Get-Command python -ErrorAction SilentlyContinue).Source; if (-not $python) { $python = 'C:\Python314\python.exe' }
Etape 'Base de connaissances' { & $python -I "$ici\connaissances.py" index }
# 15/11/2026 : les fiches de Claude (~\.claude\skills) changent quand Claude se met à jour : on refait leurs « écrans » pour Goose
Etape 'Fiches de Claude masquées pour Goose' { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path (Split-Path $ici) 'outils\masquer-fiches-claude.ps1') }
# 15/11/2026 (idée n°40, Hermes Agent) : fiches proposées par oOTA après ses tâches réussies, en attente de vérification par Claude
Etape 'Fiches proposées par oOTA' {
    $p = Join-Path (Split-Path $ici) 'connaissances\fiches-proposees'
    $n = @(Get-ChildItem $p -Filter *.md -File -ErrorAction SilentlyContinue).Count
    "$n proposition(s) à vérifier dans $p$(if ($n) { ' (Claude : vérifier les commandes, installer dans .agents\skills, puis déplacer dans traitees\)' })"
}
# 16/11/2026 (idées n°16 et n°44) : les vrais échecs deviennent des tests (banc-auto.json) ; usage de chaque fiche
Etape 'Échecs -> tests du banc' { & $python -I "$ici\echecs-vers-banc.py" }
Etape 'Usage des fiches' { & $python -I "$ici\usage-fiches.py" | Select-String '^- ' }
# 17/11/2026 : tâches fréquentes faites par Goose sans outil (prochains outils à écrire) ; réussites exportées pour un ré-entraînement
Etape 'Tâches de Goose sans outil' { & $python -I "$ici\taches-goose.py" --jours 30 | Select-String '^\|' }
Etape 'Exemples tirés des réussites' { & $python -I "$ici\exemples-reussis.py" }
Etape 'Sauvegarde' { & powershell -NoProfile -ExecutionPolicy Bypass -File "$ici\sauvegarde.ps1" }
# Le fichier log ne doit pas grossir sans fin
$lignes = @(Get-Content $log -Encoding UTF8); if ($lignes.Count -gt 2000) { $lignes | Select-Object -Last 1000 | Set-Content $log -Encoding UTF8 }
