# Carnet de commandes (tldr-pages, CC-BY 4.0) : donne la bonne commande Windows / PowerShell / adb / git… avec des exemples.
# 17/11/2026 : demande de l'utilisateur (« des gros carnets de méthodes déjà faits, à intégrer »). Le 4B inventait des commandes
# (« N'invente ni chemin, ni commande » dans rappel.md) sans avoir où les chercher, sauf Internet (lent).
# Seules les commandes présentes sur CE PC sont dans le carnet (voir carnet-commandes.py --construire).
param([Parameter(Mandatory = $true)][string]$Quoi)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$env:PYTHONIOENCODING = 'utf-8'
$py = (Get-Command python -ErrorAction SilentlyContinue).Source
if (-not $py) { Write-Output "Python est absent : installe-le avec « winget install Python.Python.3.12 »."; exit 1 }
& $py -I (Join-Path $PSScriptRoot 'carnet-commandes.py') $Quoi
