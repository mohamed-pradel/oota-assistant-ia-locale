# Écrire dans la fenêtre qu'oOTA vient d'ouvrir (09/12/2026, 2e essai en vrai, point 6) : « ouvre le Bloc-notes » puis « écris dedans :
# bonjour test » -> Goose avait créé bonjour_test.txt sur le Bureau. La fenêtre ouverte est notée par trouver-sur-pc.ps1
# (%LOCALAPPDATA%\oOTA\derniere-fenetre.json) ; ce script la remet devant, tape le texte, puis le RELIT (UI Automation) pour le prouver.
# Usage : ecrire-dans-fenetre.ps1 -Texte "bonjour test"      Sortie : « FAIT : … » / « ÉCRIT (non relu) : … » / « ÉCHEC : … »
param([Parameter(Mandatory = $true)][string]$Texte, [int]$MaxMinutes = 60)
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$fEtat = if ($env:OOTA_FENETRE_ETAT) { $env:OOTA_FENETRE_ETAT } else { Join-Path $env:LOCALAPPDATA 'oOTA\derniere-fenetre.json' }
$etat = try { [IO.File]::ReadAllText($fEtat, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch { $null }
if (-not $etat -or ((Get-Date) - [datetime]$etat.date).TotalMinutes -gt $MaxMinutes) { "ÉCHEC : je n'ai pas ouvert de fenêtre récemment : dis-moi dans quel programme écrire (ex. « ouvre le Bloc-notes », puis « écris dedans : … »)."; exit 1 }
if (-not ('OotaEcr.W' -as [type])) {
    Add-Type -Namespace OotaEcr -Name W -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
'@
}
$h = [IntPtr][long]$etat.handle
if (-not [OotaEcr.W]::IsWindow($h)) { "ÉCHEC : la fenêtre « $($etat.titre) » est fermée : rouvre-la, puis redis-moi quoi écrire."; exit 1 }
[void][OotaEcr.W]::ShowWindow($h, 9); [void][OotaEcr.W]::SetForegroundWindow($h); Start-Sleep -Milliseconds 400
if ([OotaEcr.W]::GetForegroundWindow() -ne $h) { "ÉCHEC : Windows n'a pas laissé passer la fenêtre « $($etat.titre) » devant : clique dedans, puis redis-moi quoi écrire."; exit 1 }
Add-Type -AssemblyName System.Windows.Forms
# 3e essai en vrai (09/12) : « ouvre le Bloc-notes » a rouvert les onglets d'avant, et « bonjour test » est parti dans un fichier de
# l'utilisateur (« Nouveau Document texte (5).txt »). Un PROGRAMME ouvert (pas un document demandé) dont la fenêtre montre un fichier :
# le texte va dans un nouveau document vide (Ctrl+N), jamais dans un fichier existant qu'on n'a pas demandé.
$sbT = New-Object Text.StringBuilder 512; [void][OotaEcr.W]::GetWindowText($h, $sbT, 512); $titreNow = $sbT.ToString()   # titre d'AUJOURD'HUI (à l'ouverture, juste « Bloc-notes »)
if (-not $etat.document -and $titreNow -match '\.\w{1,5}\s*[-–—]') {
    [System.Windows.Forms.SendKeys]::SendWait('^n'); Start-Sleep -Milliseconds 1200
    $h = [OotaEcr.W]::GetForegroundWindow(); $etat.titre = 'nouveau document'
}
# + ^ % ~ ( ) { } [ ] ont un sens pour SendKeys : entre accolades ils sont tapés tels quels
$echappe = [regex]::Replace($Texte, '[+^%~(){}\[\]]', { param($m) '{' + $m.Value + '}' }) -replace "`r?`n", '{ENTER}'
[System.Windows.Forms.SendKeys]::SendWait($echappe); Start-Sleep -Milliseconds 300
# Preuve : relire le texte de la fenêtre (zone d'édition) avec UI Automation
$lu = ''
try {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $racine = [Windows.Automation.AutomationElement]::FromHandle($h)
    foreach ($el in $racine.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) {
        $p = $null
        if ($el.TryGetCurrentPattern([Windows.Automation.TextPattern]::Pattern, [ref]$p)) { $lu += $p.DocumentRange.GetText(100000) }
        elseif ($el.TryGetCurrentPattern([Windows.Automation.ValuePattern]::Pattern, [ref]$p)) { $lu += [string]$p.Current.Value }
        if ($lu.Contains($Texte.Trim())) { break }
    }
} catch {}
if ($lu.Contains($Texte.Trim())) { "FAIT : « $Texte » écrit dans la fenêtre « $($etat.titre) », et relu dedans." }
else { "ÉCRIT (non relu) : « $Texte » tapé dans la fenêtre « $($etat.titre) », mais je n'ai pas pu relire son contenu pour le vérifier : regarde la fenêtre." }
