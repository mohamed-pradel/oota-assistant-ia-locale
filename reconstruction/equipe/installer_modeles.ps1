# Télécharge les modèles de l'équipe UN PAR UN, en vérifiant l'espace disque avant chacun.
# Le PC reste éveillé pendant tout le téléchargement. Journal : equipe\journaux\installation_modeles.log
# Usage : installer_modeles.ps1  [-Modeles qwen3:14b,phi4:14b]
param([string[]]$Modeles = @('qwen3:14b', 'deepseek-r1:14b', 'phi4:14b', 'gemma4:12b'))   # llama2:13b retiré le 12/11/2026 (critique = gemma4:12b)

$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
$log = Join-Path $PSScriptRoot 'journaux\installation_modeles.log'
function Ecrire($t) { $l = "$(Get-Date -Format 'dd/MM HH:mm:ss')  $t"; Write-Host $l; [IO.File]::AppendAllText($log, $l + "`r`n", [Text.Encoding]::UTF8) }

Add-Type -Namespace W -Name Veille -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);' -ErrorAction SilentlyContinue
[void][W.Veille]::SetThreadExecutionState([uint32]2147483649)   # pas de veille tant que ce script tourne
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

try {
    foreach ($m in $Modeles) {
        $deja = (& $ollama list | Out-String)
        if ($deja -match "(?m)^$([regex]::Escape($m))\s") { Ecrire "$m : déjà installé"; continue }
        # Taille annoncée par la bibliothèque Ollama
        $n, $v = $m -split ':'
        $taille = 0
        try {
            $man = Invoke-RestMethod "https://registry.ollama.ai/v2/library/$n/manifests/$v" -Headers @{ Accept = 'application/vnd.docker.distribution.manifest.v2+json' } -TimeoutSec 60
            $taille = ($man.layers | Measure-Object size -Sum).Sum
        } catch { Ecrire "$m : INTROUVABLE dans la bibliothèque Ollama ($($_.Exception.Message))"; continue }
        $libre = (Get-PSDrive C).Free
        if ($libre -lt ($taille + 10GB)) { Ecrire ("$m : ESPACE INSUFFISANT ({0:N1} Go libres, {1:N1} Go nécessaires + 10 Go de marge)" -f ($libre / 1GB), ($taille / 1GB)); continue }
        Ecrire ("$m : téléchargement de {0:N1} Go ({1:N1} Go libres)" -f ($taille / 1GB), ($libre / 1GB))
        $ok = $false
        for ($essai = 1; $essai -le 3 -and -not $ok; $essai++) {
            & $ollama pull $m *> $null          # la reprise est automatique en cas de coupure
            $ok = ((& $ollama list | Out-String) -match "(?m)^$([regex]::Escape($m))\s")
            if (-not $ok) { Ecrire "$m : essai $essai échoué"; Start-Sleep 30 }
        }
        if ($ok) { Ecrire "$m : OK installé" } else { Ecrire "$m : ÉCHEC après 3 essais" }
    }
    Ecrire 'TERMINÉ'
} finally { [void][W.Veille]::SetThreadExecutionState([uint32]2147483648) }
