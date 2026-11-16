@echo off
rem Commande oota-voix : parler a oOTA au micro, reponse lue a voix haute (hors ligne). Idee n.22, 16/11/2026.
rem   oota-voix           : Entree pour parler
rem   oota-voix --reveil  : ecoute en continu, commencer la phrase par "oOTA"
rem   oota-voix --muet    : pas de voix, texte seulement
rem Fichier en ASCII pur : cmd lit les .cmd dans l'ancienne page de code.
rem -E -P et pas -I : -I ignore les paquets installes pour l'utilisateur (faster-whisper, piper).
set "PYTHONUTF8=1"
C:\Python314\python.exe -E -P "C:\Users\<utilisateur>\Desktop\All projects\Assistant oOTA\voix\oota_voix.py" %*
