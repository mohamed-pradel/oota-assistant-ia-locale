# Bilan du soir d'oOTA (17/11/2026, demande de l'utilisateur : « je ne vais pas revenir vers toi à chaque fois », « qu'elle se débrouille
# sans être corrigée toutes les deux secondes »). Lancé chaque soir par la tâche planifiée « oOTA - bilan du soir ».
#  1. l'entretien habituel (tests, journal des échecs, base de connaissances, sauvegarde…) : entretien.ps1
#     puis le rejeu des vraies demandes réussies (rejeu-nuit.ps1) : une décision changée = régression possible
#  2. Claude Code, sans fenêtre, relit la journée d'oOTA (erreurs rattrapées par les juges, mauvais choix, promesses sans action,
#     plaintes de l'utilisateur) et corrige les CAUSES selon CLAUDE.md et CONSIGNES.md, tests à l'appui.
# Compte rendu pour l'utilisateur : rapports\bilan-AAAAMMJJ.md (+ la sortie brute dans rapports\bilan-AAAAMMJJ.log).
# Essai sans rien lancer : bilan-du-soir.ps1 -Essai (affiche la commande et la consigne).
param([switch]$Essai)
$ici = $PSScriptRoot
$projet = Split-Path $ici
$rapports = Join-Path $ici 'rapports'
New-Item -ItemType Directory -Force $rapports | Out-Null
$jour = Get-Date -Format 'yyyyMMdd'
$log = Join-Path $rapports "bilan-$jour.log"
function Ecrire([string]$t) { Add-Content $log "[$(Get-Date -Format 'HH:mm')] $t" -Encoding UTF8 }

# Claude Code : là où npm l'installe (il se met à jour seul : on le cherche à chaque fois)
# (le vrai .exe d'abord : claude.ps1 / claude.cmd ne transmettent pas toujours la consigne envoyée par le tuyau)
$claude = @(
    (Join-Path $env:APPDATA 'npm\node_modules\@anthropic-ai\claude-code\bin\claude.exe'),
    (Join-Path $env:USERPROFILE '.local\bin\claude.exe'),
    (Get-Command claude.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

$depuis = (Get-Date).AddHours(-24).ToString('dd/MM/yyyy HH:mm')
$consigne = @"
Bilan du soir d'oOTA, lancé automatiquement (l'utilisateur n'est pas devant le PC : ne lui pose aucune question, décide toi-même avec l'option recommandée). Réponds et écris tout en français.

But : qu'oOTA s'améliore seule, sans que l'utilisateur ait à signaler chaque erreur. Regarde ce qui s'est passé depuis le $depuis :
- donnees\oota-reponses.jsonl (dates en UTC) : types « juge-action-refus-* », « juge-refus », « erreur », réponses qui disent avoir fait quelque chose, mauvais outil ou mauvaise fiche pour la demande (les lignes marquées « essai » ou « banc » viennent des essais, pas de l'utilisateur : leurs erreurs comptent quand même, mais pas ses plaintes) ;
- memoire_conversation.json : la dernière conversation (ce que l'utilisateur a demandé, s'il a dû répéter ou corriger, s'il s'est plaint) ;
- %LOCALAPPDATA%\oOTA\commandes-goose.jsonl : commandes de Goose (boucles, refus, commandes en erreur) ET, même non refusées, chaque commande qui lance un script qui n'est pas un outil d'oOTA ni une fiche, ou qui touche au réseau, au son, à l'alimentation, aux services ou aux réglages de Windows sans que la demande le veuille (le 03/12, un script trouvé sur le disque a coupé le Wi-Fi de l'utilisateur, noté « refuse:false ») : c'est l'erreur la plus grave de la journée ;
- amelioration\rapports\entretien.log : la fin (tests en ÉCHEC, journal des échecs) ;
- connaissances\fiches-proposees : propositions de fiches à traiter (voir CLAUDE.md du projet) ;
- amelioration\rapports\rejeu-nuit-$jour.md : le rejeu de cette nuit (vraies demandes réussies, rejouées avec le code du jour). Chaque décision CHANGÉE est soit une régression (corrige la cause, avec un test), soit un meilleur chemin voulu par une correction récente (accepte-le : amelioration\rejeu-nuit.ps1 -Accepter <n°>). Dis lequel dans le compte rendu.

Pour chaque vraie erreur (3 au plus, les plus utiles d'abord) : trouve la CAUSE et fais une correction GÉNÉRALE, comme le demandent CLAUDE.md et CONSIGNES.md (jamais un correctif local, jamais corriger le résultat à la place d'oOTA : filtrer ou retoucher une réponse après coup n'est pas une correction de la cause). Une correction qui reconnaît une phrase par ses mots est locale : vérifie-la sur au moins 3 autres façons de dire la même chose, et des contre-exemples, avant de la garder. Ajoute un test dans tests\ pour chaque erreur corrigée, puis lance tests\lancer-tests.ps1 : il doit afficher « TOUT PASSE ». Si tu n'arrives pas à le faire passer, annule ta modification (remets le fichier comme avant) et note-le.
Limites : ne touche qu'au dossier du projet oOTA et à C:\Users\<utilisateur>\.agents\skills ; pas de git push, pas de publication, rien ne sort du PC ; ne supprime aucun fichier de l'utilisateur ; pas de nouvelle installation de logiciel ; ne change aucun réglage de Windows. Ne relance pas les demandes de l'utilisateur qui modifient le PC (point d'accès, son, installations…) : les tests avec IA, seulement en lecture seule.
S'il n'y a aucune erreur réelle : ne change rien.

À la fin :
1. ajoute une entrée datée au journal du projet (JOURNAL_DU_PROJET.md, section 7) et rafraîchis la copie reconstruction\ des fichiers changés ;
2. écris le compte rendu pour l'utilisateur dans amelioration\rapports\bilan-$jour.md : court, en français simple, sans jargon : ce qui a raté aujourd'hui, pourquoi, ce que tu as corrigé, ce qui reste (et si tu as dû annuler quelque chose).
"@

if ($Essai) { "Claude : $claude"; "--- consigne ---"; $consigne; return }

# 1. l'entretien habituel
Ecrire 'Entretien du soir'
try { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ici 'entretien.ps1') | Out-Null } catch { Ecrire "Entretien : ERREUR $($_.Exception.Message)" }

# 1 bis. (02/12/2026, chantier 6, l'utilisateur : « qu'elle lance ses tests toute seule, comme ça on voit s'il y a des régressions ») :
# les vraies demandes réussies sont rejouées avec le code et les modèles du jour (décision seulement) ; le rapport va au bilan
Ecrire 'Rejeu de nuit des vraies demandes'
try { $rejeu = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ici 'rejeu-nuit.ps1') 2>&1 | Select-Object -Last 1 | Out-String).Trim(); Ecrire $rejeu } catch { Ecrire "Rejeu : ERREUR $($_.Exception.Message)" }

# 2. le bilan par Claude Code
if (-not $claude) { Ecrire 'Claude Code introuvable : bilan pas fait.'; return }
Ecrire "Bilan par Claude Code ($claude)"
Push-Location $projet
try {
    # claude.exe écrit en UTF-8 : sans ça, PowerShell 5.1 lit sa sortie dans la page OEM et abîme les accents du log
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.Encoding]::UTF8
    $sortie = $consigne | & $claude -p --permission-mode bypassPermissions 2>&1
    Add-Content $log ($sortie | Out-String) -Encoding UTF8
    Ecrire "Fin du bilan (code $LASTEXITCODE)"
} catch { Ecrire "Bilan : ERREUR $($_.Exception.Message)" }
finally { Pop-Location }
