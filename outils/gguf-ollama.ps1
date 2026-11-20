# Chemin du fichier GGUF d'un modèle déjà téléchargé par Ollama (idée n°21, 17/11/2026).
# Pourquoi : llama.cpp (accélération par brouillon) lit les mêmes fichiers qu'Ollama ; inutile de retélécharger 9 Go.
#   gguf-ollama.ps1 qwen3:14b   -> C:\Users\...\.ollama\models\blobs\sha256-...
param([Parameter(Mandatory = $true)][string]$Modele)
$racine = if ($env:OLLAMA_MODELS) { $env:OLLAMA_MODELS } else { Join-Path $env:USERPROFILE '.ollama\models' }
$nom, $etiquette = $Modele -split ':', 2; if (-not $etiquette) { $etiquette = 'latest' }
$manifeste = if ($nom -match '/') { Join-Path $racine "manifests\$($nom -replace '/', '\')\$etiquette" } else { Join-Path $racine "manifests\registry.ollama.ai\library\$nom\$etiquette" }
if (-not (Test-Path -LiteralPath $manifeste)) { "ÉCHEC : modèle $Modele introuvable (pas de manifeste $manifeste)."; exit 1 }
$m = Get-Content -LiteralPath $manifeste -Raw | ConvertFrom-Json
$couche = $m.layers | Where-Object { $_.mediaType -eq 'application/vnd.ollama.image.model' } | Select-Object -First 1
$blob = Join-Path $racine ("blobs\" + ($couche.digest -replace ':', '-'))
if (-not (Test-Path -LiteralPath $blob)) { "ÉCHEC : fichier du modèle absent ($blob)."; exit 1 }
$blob
