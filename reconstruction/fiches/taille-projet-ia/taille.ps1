# Mesure la place du projet d'IA locale sur le disque (lecture seule, 1 à 2 min).
$d = @("$env:USERPROFILE\.ollama", "$env:LOCALAPPDATA\Programs\Ollama", "$env:LOCALAPPDATA\Ollama", "$env:USERPROFILE\.local\bin\goose.exe",
       "$env:APPDATA\Block\goose", "$env:LOCALAPPDATA\Android\platform-tools", "$env:USERPROFILE\Desktop\All projects\Assistant oOTA",
       "$env:USERPROFILE\.agents", "$env:USERPROFILE\GooseBackups", "$env:LOCALAPPDATA\GooseConnaissances", "$env:APPDATA\Python")
$t = 0
foreach ($x in $d) {
    if (Test-Path $x) {
        $s = (Get-ChildItem $x -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $t += $s; "{0,8:N2} Go  {1}" -f ($s / 1GB), $x
    }
}
"TOTAL {0:N2} Go" -f ($t / 1GB)
"Place libre sur C: : {0:N1} Go" -f ((Get-PSDrive C).Free / 1GB)
"`nModèles :"
ollama list
