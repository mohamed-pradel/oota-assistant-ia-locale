@echo off
rem Commande oota : lance oOTA dans le terminal courant, comme claude.
rem   oota               : conversation (exit ou ferme oota pour quitter)
rem   oota ta question   : une seule question, puis rend la main
rem Fichier en ASCII pur : cmd lit les .cmd dans l'ancienne page de code, les accents cassent les lignes.
set "OOTA_SCRIPT=C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\assistant.ps1"
if "%~1"=="" goto conversation
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%OOTA_SCRIPT%" -Question "%*"
goto :eof
:conversation
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%OOTA_SCRIPT%"
