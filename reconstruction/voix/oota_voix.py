# -*- coding: utf-8 -*-
"""oOTA à la voix, 100 % hors ligne (idée n°22, 16/11/2026).

Écoute le micro -> transcription (faster-whisper « small », sur le processeur) -> oOTA (assistant.ps1 -Question, MÊME
conversation que la fenêtre texte : memoire_conversation.json) -> réponse lue à voix haute (Piper, voix française siwis).

Deux façons de parler :
  python -E -P oota_voix.py            -> Entrée pour parler ; on s'arrête de parler = fin (ou Entrée)
  python -E -P oota_voix.py --reveil   -> écoute en continu ; une phrase qui commence par « oOTA » est pour elle
                                          (« oOTA, quelle heure est-il ? », ou « oOTA » seul puis la demande)
Options : --muet (pas de voix, texte seulement) ; --test-voix « texte » (lit un texte et quitte) ;
          --fichier x.wav (transcrit un fichier au lieu du micro, pour les essais) ; --sans-oota (n'envoie rien à oOTA).
Pour arrêter : « au revoir oOTA », « arrête-toi », ou Ctrl+C.

-E -P et pas -I : -I ignore les paquets installés pour l'utilisateur (faster-whisper, piper) ; -P empêche quand même de
charger du code depuis le dossier courant.
"""
import argparse, json, os, queue, re, subprocess, sys, tempfile, time, wave

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)
ASSISTANT = os.path.join(PROJET, "assistant.ps1")
CONVERSATION = os.environ.get("OOTA_CONVERSATION") or os.path.join(PROJET, "memoire_conversation.json")   # variable = fichier d'essai
DONNEES = os.path.join(os.environ["LOCALAPPDATA"], "oOTA", "voix")
VOIX = os.path.join(DONNEES, "piper", "fr_FR-siwis-medium.onnx")
TAUX = 16000
# whisper écrit « oOTA » de plusieurs façons : Oota, Ota, Outa, Hota, Houta, O.T.A., Hôta…
RE_REVEIL = re.compile(r"^\W*(h?[oôö]+[ .-]*u?[ .-]*t+[ .-]*a+h?|o\.? ?t\.? ?a\.?)\b[\s,.!?:;-]*", re.I)
RE_FIN = re.compile(r"(?i)^\W*(au revoir|arr[êe]te[- ]toi|ferme[- ]toi|stop|tais[- ]toi)\b")

sys.stdout.reconfigure(encoding="utf-8")


def pour_la_voix(texte):
    """Texte à lire à voix haute : sans mise en forme (**, #, tableaux, liens, émojis), coupé s'il est trop long."""
    t = re.sub(r"```.*?```", " (code à l'écran) ", texte, flags=re.S)
    t = re.sub(r"https?://\S+", " (lien à l'écran) ", t)
    t = re.sub(r"(?m)^\s*\|.*\|\s*$", " ", t)              # tableaux
    t = re.sub(r"[*#_`>|]+", " ", t)
    t = re.sub(r"[\U0001F300-\U0001FAFF☀-➿]", " ", t)   # émojis
    t = re.sub(r"\s+", " ", t).strip()
    if len(t) > 700:   # au-delà, c'est long à écouter : le début, puis « la suite est à l'écran »
        coupe = t.rfind(". ", 0, 700)
        t = t[: coupe + 1 if coupe > 200 else 700] + " La suite est à l'écran."
    return t


def dire(texte, muet=False):
    """Lit le texte avec Piper (hors ligne)."""
    print("  oOTA : " + texte.strip().replace("\n", "\n         "))
    if muet or not texte.strip():
        return
    t = pour_la_voix(texte)
    try:
        from piper import PiperVoice
        import sounddevice as sd
        voix = PiperVoice.load(VOIX)
        morceaux = [c.audio_int16_array for c in voix.synthesize(t)]
        if morceaux:
            sd.play(np.concatenate(morceaux), voix.config.sample_rate)
            sd.wait()
    except Exception as e:   # pas de haut-parleur, voix absente… : le texte est déjà affiché
        print("  (voix indisponible : %s)" % e)


def bip(freq=880, duree=0.12):
    try:
        import sounddevice as sd
        t = np.linspace(0, duree, int(TAUX * duree), False)
        sd.play((0.2 * np.sin(2 * np.pi * freq * t)).astype(np.float32), TAUX)
        sd.wait()
    except Exception:
        pass


class Oreille:
    """Micro + détection de parole simple (énergie du son), réglée sur le bruit de la pièce au démarrage."""

    def __init__(self):
        import sounddevice as sd
        self.sd = sd
        self.q = queue.Queue()
        self.flux = sd.InputStream(samplerate=TAUX, channels=1, dtype="float32", blocksize=int(TAUX * 0.03),
                                   callback=lambda d, n, t, s: self.q.put(d[:, 0].copy()))
        self.flux.start()
        bruit = [float(np.sqrt(np.mean(self.q.get() ** 2))) for _ in range(30)]   # ~1 s de silence pour mesurer
        self.seuil = max(0.01, 3 * float(np.median(bruit)))

    def vider(self):
        while not self.q.empty():
            self.q.get_nowait()

    def phrase(self, attente_max=None, silence_fin=0.9, duree_max=20):
        """Attend une phrase (parole puis silence) et la renvoie, ou None si rien entendu pendant attente_max s."""
        self.vider()
        debut, morceaux, avant = time.time(), [], []
        parle, dernier_son = False, 0.0
        while True:
            b = self.q.get()
            fort = float(np.sqrt(np.mean(b ** 2))) > self.seuil
            if not parle:
                avant = (avant + [b])[-10:]   # 0,3 s gardées avant le début de la parole
                if fort:
                    parle, morceaux, dernier_son = True, avant[:], time.time()
                elif attente_max and time.time() - debut > attente_max:
                    return None
                continue
            morceaux.append(b)
            if fort:
                dernier_son = time.time()
            dure = len(morceaux) * 0.03
            if time.time() - dernier_son > silence_fin or dure > duree_max:
                return np.concatenate(morceaux) if dure > 0.5 else None


def transcrire(modele, audio):
    segs, _ = modele.transcribe(audio, language="fr", beam_size=3, vad_filter=True,
                                initial_prompt="oOTA, l'assistant de l'utilisateur.")   # aide whisper à écrire « oOTA »
    return " ".join(s.text.strip() for s in segs).strip()


def demander_a_oota(texte):
    """Envoie la demande à oOTA (même conversation que la fenêtre texte) et renvoie sa réponse finale."""
    env = dict(os.environ, OOTA_CONVERSATION=CONVERSATION, OOTA_SANS_WT="1")
    avant = os.path.getmtime(CONVERSATION) if os.path.exists(CONVERSATION) else 0
    # la sortie d'oOTA (travail de Goose, outils) reste visible à l'écran
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ASSISTANT, "-Question", texte], env=env)
    try:
        if os.path.getmtime(CONVERSATION) <= avant:
            return ""
        msgs = json.load(open(CONVERSATION, encoding="utf-8-sig")).get("messages", [])
        for m in reversed(msgs):
            if m.get("role") == "assistant":
                return m.get("content", "")
    except Exception:
        pass
    return ""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reveil", action="store_true")
    ap.add_argument("--muet", action="store_true")
    ap.add_argument("--test-voix")
    ap.add_argument("--fichier")
    ap.add_argument("--sans-oota", action="store_true")
    a = ap.parse_args()
    if a.test_voix:
        dire(a.test_voix)
        return
    from faster_whisper import WhisperModel
    print("oOTA (voix) : chargement de la transcription…")
    modele = WhisperModel("small", device="cpu", compute_type="int8", download_root=os.path.join(DONNEES, "whisper"))

    if a.fichier:   # essai sans micro
        with wave.open(a.fichier) as w:
            brut = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
            if w.getframerate() != TAUX:
                brut = np.interp(np.linspace(0, len(brut), int(len(brut) * TAUX / w.getframerate()), False), np.arange(len(brut)), brut).astype(np.float32)
        t = transcrire(modele, brut)
        m = RE_REVEIL.match(t)
        print("Transcrit : %s\nMot de réveil : %s\nDemande : %s" % (t, "oui" if m else "non", t[m.end():] if m else t))
        if not a.sans_oota and t:
            dire(demander_a_oota(t[m.end():] if m else t), a.muet)
        return

    oreille = Oreille()
    if a.reveil:
        print("Je t'écoute. Commence ta phrase par « oOTA » (ex. « oOTA, quelle heure est-il ? »). « au revoir oOTA » pour arrêter.")
    else:
        print("Appuie sur Entrée puis parle ; je m'arrête quand tu te tais. « au revoir » pour arrêter.")
    while True:
        try:
            if not a.reveil:
                input("\n[Entrée pour parler] ")
                bip()
                audio = oreille.phrase(attente_max=8)
            else:
                audio = oreille.phrase()
            if audio is None:
                continue
            t = transcrire(modele, audio)
            if not t:
                continue
            if a.reveil:
                m = RE_REVEIL.match(t)
                if not m:
                    continue   # pas pour oOTA
                t = t[m.end():].strip()
                if len(t) < 3:   # « oOTA » seul : la demande vient juste après
                    bip()
                    audio = oreille.phrase(attente_max=8)
                    t = transcrire(modele, audio) if audio is not None else ""
                    if not t:
                        continue
            print("\nToi (voix) : " + t)
            if RE_FIN.match(t):
                dire("À bientôt mon capitaine !", a.muet)
                break
            if a.sans_oota:
                continue
            reponse = demander_a_oota(t)
            oreille.vider()
            dire(reponse or "Je n'ai pas de réponse à lire : regarde l'écran.", a.muet)
            oreille.vider()   # ne pas s'entendre soi-même
        except KeyboardInterrupt:
            print("\nÀ bientôt.")
            break


if __name__ == "__main__":
    main()
