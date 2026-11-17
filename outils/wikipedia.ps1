# Wikipédia en français HORS LIGNE (Kiwix, introduction de tous les articles) : qui est X, c'est quoi Y, où est Z.
# 17/11/2026 : idée n°49 (demande de l'utilisateur : « siphonner au maximum » les ressources libres). Sans Internet, sans serveur.
param([Parameter(Mandatory = $true)][string]$Quoi)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$env:PYTHONIOENCODING = 'utf-8'
$py = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $py) { Write-Output "Python est absent : installe-le avec « winget install Python.Python.3.12 »."; exit 1 }
# -E -P (pas -I) : libzim est installée dans le dossier Python de l'utilisateur, que -I ignorerait
& $py -E -P (Join-Path $PSScriptRoot 'wikipedia.py') $Quoi
