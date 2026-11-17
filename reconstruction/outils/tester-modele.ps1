# tester-modele.ps1 : test rapide d'un modèle Ollama installé : vitesse (tokens/s) et placement (% carte graphique / % processeur).
# 16/11/2026 : remplace « oota_equipe.py --tester-modele » (l'équipe d'IA a été retirée). Utilisé par la fiche installer-modele-ollama.
# Usage :
#   powershell -NoProfile -ExecutionPolicy Bypass -File "<projet>\outils\tester-modele.ps1" -Modele qwen3:14b
# Affiche une ligne : « OK qwen3:14b : 12.3 tokens/s, 100 % GPU (8.1 Go) » ; ou « ÉCHEC … » avec la raison. Résultat noté dans
# equipe\journaux\tests_modeles.md.
param([Parameter(Mandatory = $true)][string]$Modele, [string]$Api = 'http://127.0.0.1:11434')
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$corps = @{ model = $Modele; prompt = 'Explique en trois phrases à quoi sert une sauvegarde.'; stream = $false; options = @{ num_predict = 120 } }
if ($Modele -match '^(qwen3|deepseek-r1|gemma4)') { $corps.think = $false }
try {
    $r = Invoke-RestMethod "$Api/api/generate" -Method Post -Body ([Text.Encoding]::UTF8.GetBytes(($corps | ConvertTo-Json))) -ContentType 'application/json; charset=utf-8' -TimeoutSec 600
} catch {
    Write-Output "ÉCHEC $Modele : $($_.Exception.Message)"
    exit 1
}
$vitesse = if ($r.eval_duration -gt 0) { [math]::Round($r.eval_count / ($r.eval_duration / 1e9), 1) } else { 0 }
$place = ''
try {
    $m = @((Invoke-RestMethod "$Api/api/ps" -TimeoutSec 10).models | Where-Object { $_.name -eq $Modele -or $_.name -eq "$($Modele):latest" })[0]
    if ($m -and $m.size -gt 0) { $place = ", {0} % GPU ({1:N1} Go)" -f [math]::Round(100 * $m.size_vram / $m.size), ($m.size / 1GB) }
} catch {}
$ligne = "OK $Modele : $vitesse tokens/s$place"
Write-Output $ligne
try { Add-Content (Join-Path (Split-Path $PSScriptRoot) 'equipe\journaux\tests_modeles.md') "- $(Get-Date -Format 'dd/MM/yyyy HH:mm') : $ligne" -Encoding UTF8 } catch {}
