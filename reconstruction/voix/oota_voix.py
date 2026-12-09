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

--oreille (17/11/2026, l'utilisateur : « quand je tape oota, le terminal s'ouvre prêt à écouter, pas besoin de dire oOTA ») :
  les oreilles et la bouche de la conversation d'oOTA (assistant.ps1), pilotées par lignes sur l'entrée standard :
    ECOUTE -> écoute ; la première phrase entendue est renvoyée « ENTENDU <texte> », puis pause
    PAUSE  -> arrête d'écouter (l'utilisateur tape au clavier, ou oOTA travaille)
    DIRE <base64 utf-8> -> lit la réponse à voix haute (le micro est coupé pendant ce temps : oOTA ne s'entend pas)
    TAIS   -> arrête tout de suite la lecture en cours (l'utilisateur tape, parle, ou a coupé la voix)
    ENREGISTRE -> F3 enfoncée (20/11/2026) : tout ce qui est dit est gardé, sans attendre de silence ;
    STOP   -> F3 relâchée : transcrit ce qui a été gardé et renvoie « ENTENDU <texte> », ou « RIEN »
  Sorties : PRET (micro et transcription chargés) ou ERREUR <raison> puis fin. Rien d'autre sur la sortie standard.
  20/11/2026 (l'utilisateur : « remets la voix, mais un homme ») : voix d'homme Piper fr_FR-tom-medium (siwis, la voix de femme,
  seulement si tom manque). La lecture tourne à part : la ligne « Toi : » revient tout de suite, et TAIS la coupe.

-E -P et pas -I : -I ignore les paquets installés pour l'utilisateur (faster-whisper, piper) ; -P empêche quand même de
charger du code depuis le dossier courant.
"""
import argparse, base64, json, os, queue, re, subprocess, sys, tempfile, threading, time, wave

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
PROJET = os.path.dirname(ICI)


def surnom():
    """Idée n°75 (21/11/2026) : le surnom vient du profil de l'utilisateur (« - Surnom : … « X » »), sinon aucun."""
    try:
        with open(os.path.join(PROJET, 'profil_utilisateur.md'), encoding='utf-8-sig') as f:
            m = re.search(r'(?im)^\s*-?\s*surnom\s*:[^\r\n]*?«\s*([^»\r\n]{1,40}?)\s*»', f.read())
        return m.group(1).strip() if m else ''
    except OSError:
        return ''
ASSISTANT = os.path.join(PROJET, "assistant.ps1")
CONVERSATION = os.environ.get("OOTA_CONVERSATION") or os.path.join(PROJET, "memoire_conversation.json")   # variable = fichier d'essai
DONNEES = os.path.join(os.environ["LOCALAPPDATA"], "oOTA", "voix")
VOIX_HOMME = os.path.join(DONNEES, "piper", "fr_FR-tom-medium.onnx")
VOIX = VOIX_HOMME if os.path.exists(VOIX_HOMME) else os.path.join(DONNEES, "piper", "fr_FR-siwis-medium.onnx")
TAUX = 16000
# whisper écrit « oOTA » de plusieurs façons : Oota, Ota, Outa, Hota, Houta, O.T.A., Hôta…
RE_REVEIL = re.compile(r"^\W*(h?[oôö]+[ .-]*u?[ .-]*t+[ .-]*a+h?|o\.? ?t\.? ?a\.?)\b[\s,.!?:;-]*", re.I)
RE_FIN = re.compile(r"(?i)^\W*(au revoir|arr[êe]te[- ]toi|ferme[- ]toi|stop|tais[- ]toi)\b")
# Sans mot de réveil, tout son peut devenir une demande : whisper « entend » des phrases toutes faites dans le bruit ou le
# silence (génériques de vidéos sur lesquels il a appris). Elles ne sont jamais une vraie demande.
RE_BRUIT = re.compile(r"(?i)sous-?titr|amara\.org|merci(\s+\w+){0,3}\s+d.avoir (regard|suivi|[ée]cout)|regard[ée] cette vid[ée]o|"
                      r"abonnez-vous|n.oubliez pas de vous abonner|[àa] la prochaine (vid[ée]o|fois)\W*$|"
                      r"^\W*(merci|musique|applaudissements|rires?|\.+|euh+|hm+|ah+|oh+)\W*$")


def nettoyer_entendu(t):
    """Texte entendu -> demande pour oOTA, ou "" si ce n'est que du bruit. Le mot « oOTA » en tête est enlevé s'il est dit."""
    t = (t or "").strip()
    if not t or RE_BRUIT.search(t):
        return ""
    m = RE_REVEIL.match(t)
    if m:
        t = t[m.end():].strip()
    return t if len(re.sub(r"\W", "", t)) >= 2 else ""

def nettoyer_commande(ligne):
    """Ligne reçue d'oOTA -> commande, sans la marque BOM (\\ufeff, ou ï»¿ si mal décodée) ni les espaces autour."""
    return (ligne or "").replace("﻿", "").replace("ï»¿", "").strip()


def decoder_dire(commande):
    """« DIRE <base64 utf-8> » -> le texte à lire, ou "" si la ligne est mal formée."""
    try:
        return base64.b64decode(commande[5:], validate=True).decode("utf-8")
    except (ValueError, UnicodeDecodeError):   # binascii.Error est un ValueError
        return ""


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


_voix_chargee = None


def parler(texte, arreter=None):
    """Lit le texte avec Piper (hors ligne), sans rien afficher. La voix est chargée une seule fois.
    arreter : threading.Event ; s'il est levé, la lecture s'arrête (phrase par phrase, puis sd.stop)."""
    global _voix_chargee
    from piper import PiperVoice
    import sounddevice as sd
    if _voix_chargee is None:
        _voix_chargee = PiperVoice.load(VOIX)
    morceaux = []
    for c in _voix_chargee.synthesize(pour_la_voix(texte)):
        if arreter is not None and arreter.is_set():
            return
        morceaux.append(c.audio_int16_array)
    if morceaux and not (arreter is not None and arreter.is_set()):
        sd.play(np.concatenate(morceaux), _voix_chargee.config.sample_rate)
        sd.wait()


def dire(texte, muet=False):
    """Affiche puis lit le texte avec Piper (hors ligne)."""
    print("  oOTA : " + texte.strip().replace("\n", "\n         "))
    if muet or not texte.strip():
        return
    try:
        parler(texte)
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

    def phrase(self, attente_max=None, silence_fin=0.9, duree_max=20, interrompre=None):
        """Attend une phrase (parole puis silence) et la renvoie, ou None si rien entendu pendant attente_max s
        (ou si interrompre() devient vrai : une commande d'oOTA est arrivée)."""
        self.vider()
        debut, morceaux, avant = time.time(), [], []
        parle, dernier_son = False, 0.0
        while True:
            if interrompre and interrompre():
                return None
            try:
                b = self.q.get(timeout=0.2)
            except queue.Empty:
                continue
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
    # un morceau que whisper juge « probablement pas de la parole » est laissé de côté (bruit, toux, porte…)
    return " ".join(s.text.strip() for s in segs if getattr(s, "no_speech_prob", 0) < 0.6).strip()


def mode_oreille():
    """Oreilles et bouche de la conversation d'oOTA (voir --oreille en tête du fichier)."""
    # Les messages techniques des bibliothèques (avertissements…) iraient dans la fenêtre d'oOTA : ils vont dans un journal.
    try:
        os.makedirs(DONNEES, exist_ok=True)
        journal = open(os.path.join(DONNEES, "oreille.log"), "a", encoding="utf-8")
        os.dup2(journal.fileno(), 2)
        sys.stderr = journal
    except Exception:
        pass

    def envoyer(ligne):
        print(ligne, flush=True)

    cmds = queue.Queue()

    def lire_commandes():
        for ligne in sys.stdin:
            # 20/11/2026 : PowerShell écrit une marque UTF-8 invisible (BOM) avant sa 1re ligne : « ﻿ENREGISTRE »
            # n'était pas reconnu, et la 1re commande de chaque ouverture d'oOTA était perdue.
            cmds.put(nettoyer_commande(ligne))
        cmds.put("FIN")   # oOTA fermée
    threading.Thread(target=lire_commandes, daemon=True).start()
    try:
        from faster_whisper import WhisperModel
        modele = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=os.cpu_count() or 4, download_root=os.path.join(DONNEES, "whisper"))
        oreille = Oreille()
    except Exception as e:
        envoyer("ERREUR " + (str(e).splitlines() or ["micro ou transcription indisponible"])[0][:200])
        return
    envoyer("PRET")
    ecoute = False
    enregistre = None          # F3 enfoncée : liste des morceaux de son gardés
    arreter = threading.Event()
    lecture = [None]           # fil de la lecture à voix haute en cours

    def lire(texte):
        try:
            parler(texte, arreter)
        except Exception as e:
            print("voix : %s" % e, file=sys.stderr, flush=True)

    def taire():
        if lecture[0] is not None and lecture[0].is_alive():
            arreter.set()
            try:
                oreille.sd.stop()
            except Exception:
                pass
            lecture[0].join(timeout=2)

    def en_train_de_parler():
        return lecture[0] is not None and lecture[0].is_alive()

    while True:
        while not cmds.empty():
            c = cmds.get()
            if c == "FIN":
                taire()
                return
            if c == "ECOUTE":
                ecoute = True
            elif c == "PAUSE":
                ecoute = False
            elif c == "TAIS":
                taire()
            elif c == "ENREGISTRE":
                taire()
                oreille.vider()
                enregistre = []
                continue
            elif c == "STOP":
                morceaux = enregistre or []
                while not oreille.q.empty():   # la fin de la phrase, captée juste avant le relâchement
                    morceaux.append(oreille.q.get_nowait())
                enregistre = None
                t = ""
                if len(morceaux) * 0.03 > 0.3:
                    try:
                        t = nettoyer_entendu(transcrire(modele, np.concatenate(morceaux)))
                    except Exception as e:
                        print("transcription : %s" % e, file=sys.stderr, flush=True)
                fort = max((float(np.sqrt(np.mean(b ** 2))) for b in morceaux), default=0.0)
                print("dictée : %.1f s de son (volume max %.3f, seuil %.3f) -> %r" % (len(morceaux) * 0.03, fort, oreille.seuil, t), file=sys.stderr, flush=True)
                envoyer("ENTENDU " + t.replace("\n", " ") if t else "RIEN")
                ecoute = False
            elif c.startswith("DIRE "):
                ecoute = False
                taire()
                arreter.clear()
                texte_dit = decoder_dire(c)
                if texte_dit:   # base64 mal formé : la ligne est ignorée au lieu de faire planter les oreilles
                    lecture[0] = threading.Thread(target=lire, args=(texte_dit,), daemon=True)
                    lecture[0].start()
            if enregistre is None:
                oreille.vider()   # ce qui a été capté pendant ce temps (dont la voix d'oOTA) n'est pas une demande
        if enregistre is not None:   # F3 enfoncée : on garde tout, jusqu'à STOP (60 s au plus)
            try:
                enregistre.append(oreille.q.get(timeout=0.05))
            except queue.Empty:
                pass
            if len(enregistre) * 0.03 > 60:
                enregistre = enregistre[-2000:]
            continue
        if en_train_de_parler():     # oOTA ne s'écoute pas elle-même
            time.sleep(0.05)
            oreille.vider()
            continue
        if not ecoute:
            time.sleep(0.05)
            oreille.vider()
            continue
        audio = oreille.phrase(interrompre=lambda: not cmds.empty())
        if audio is None or not cmds.empty():
            continue
        try:
            t = nettoyer_entendu(transcrire(modele, audio))
        except Exception as e:   # une transcription ratée ne doit pas arrêter l'écoute (comme dans la dictée F3)
            print("transcription : %s" % e, file=sys.stderr, flush=True)
            continue
        if t and cmds.empty():
            envoyer("ENTENDU " + t.replace("\n", " "))
            ecoute = False


def demander_a_oota(texte):
    """Envoie la demande à oOTA (même conversation que la fenêtre texte) et renvoie sa réponse finale."""
    env = dict(os.environ, OOTA_CONVERSATION=CONVERSATION, OOTA_SANS_WT="1")
    avant = os.path.getmtime(CONVERSATION) if os.path.exists(CONVERSATION) else 0
    # la sortie d'oOTA (travail de Goose, outils) reste visible à l'écran
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ASSISTANT, "-Question", texte], env=env)
    try:
        if os.path.getmtime(CONVERSATION) <= avant:
            return ""
        with open(CONVERSATION, encoding="utf-8-sig") as f:
            msgs = json.load(f).get("messages", [])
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
    ap.add_argument("--oreille", action="store_true")
    a = ap.parse_args()
    if a.oreille:
        mode_oreille()
        return
    if a.test_voix:
        dire(a.test_voix)
        return
    from faster_whisper import WhisperModel
    print("oOTA (voix) : chargement de la transcription…")
    modele = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=os.cpu_count() or 4, download_root=os.path.join(DONNEES, "whisper"))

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
                dire(("À bientôt %s !" % surnom()) if surnom() else "À bientôt !", a.muet)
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
