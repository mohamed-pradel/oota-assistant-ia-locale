# Convertit un modèle enregistré par Heretic (modeles\<nom>-heretic, safetensors) en modèle Ollama Q4_K_M.
# Exemple : .\convertir-pour-ollama.ps1 -Dossier modeles\Qwen3.5-4B-heretic -Nom qwen3.5-4b-libre -Modelfile modeles\Modelfile-qwen3.5-4b-libre
#   -Modelfile : Modelfile avec « FROM ./<nom>-Q4_K_M.gguf » et les réglages du modèle d'origine (ollama show <modele> --modelfile).
# Pièges (27/11/2026) :
#   - Ollama ne compresse pas un GGUF (« quantize GGUF models before importing ») -> llama-quantize.exe de llama.cpp.
#   - Le llama.cpp récent FUSIONNE des tenseurs de Qwen3.5 (attn_qkv_gate, ssm_beta_alpha) qu'Ollama 0.40 attend séparés
#     (« tensor 'blk.0.ssm_beta.weight' not found »). L'outil de conversion est donc gardé sur le commit 3ba1ce0e2~1.
#     Après une mise à jour d'Ollama, comparer les noms de tenseurs avec le modèle d'origine avant de changer de commit.
param(
    [Parameter(Mandatory = $true)][string]$Dossier,
    [Parameter(Mandatory = $true)][string]$Nom,
    [Parameter(Mandatory = $true)][string]$Modelfile
)
$ici = $PSScriptRoot
$llama = Join-Path (Split-Path $ici) "outils-llama.cpp"
$python = Join-Path $ici ".venv\Scripts\python.exe"
$quantize = Join-Path $llama "binaires\llama-quantize.exe"
foreach ($f in $llama, $python, $quantize) { if (-not (Test-Path $f)) { Write-Host "Manque : $f" -ForegroundColor Red; exit 1 } }
$Dossier = (Resolve-Path $Dossier).Path
$sortie = Split-Path $Dossier
# Heretic réenregistre le tokenizer au format du transformers récent (« TokenizersBackend ») que l'outil de
# conversion ne reconnaît pas toujours (ex. Phi-4-mini : « Missing tokenizer.model »). Heretic ne change pas
# le tokenizer : on remet les fichiers du modèle d'origine (dossier du même nom sans « -heretic »), s'il est là.
$origine = $Dossier -replace '-heretic$', ''
if ($origine -ne $Dossier -and (Test-Path $origine)) {
    Get-ChildItem $origine -File | Where-Object { $_.Name -match '^(tokenizer.*|vocab\..*|merges\.txt|special_tokens_map\.json|added_tokens\.json)$' } |
        Copy-Item -Destination $Dossier -Force
    Write-Host "Tokenizer d'origine recopié depuis $origine" -ForegroundColor Cyan
}
$bf16 = Join-Path $sortie "$Nom-bf16.gguf"
$q4 = Join-Path $sortie "$Nom-Q4_K_M.gguf"
$env:PYTHONIOENCODING = "utf-8"
Write-Host "1/3 Conversion en GGUF..." -ForegroundColor Cyan
& $python (Join-Path $llama "convert_hf_to_gguf.py") $Dossier --outfile $bf16 --outtype bf16
if ($LASTEXITCODE -ne 0) { exit 1 }
Write-Host "2/3 Compression Q4_K_M..." -ForegroundColor Cyan
& $quantize $bf16 $q4 Q4_K_M
if ($LASTEXITCODE -ne 0) { exit 1 }
Remove-Item $bf16
Write-Host "3/3 Création dans Ollama : $Nom" -ForegroundColor Cyan
& ollama create $Nom -f (Resolve-Path $Modelfile).Path
if ($LASTEXITCODE -ne 0) { exit 1 }
Write-Host "Prêt. Vérifier : ollama run $Nom ""bonjour""" -ForegroundColor Green
