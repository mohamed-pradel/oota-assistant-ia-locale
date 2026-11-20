# -*- coding: utf-8 -*-
r"""Idée n°52 (20/11/2026) : banc « questions dures » du carnet de commandes (langage familier, fautes, sms)
et essai d'un petit reclasseur (cross-encoder) qui réordonne les 15 premières pages du carnet.
Le carnet réel n'est pas modifié.

  python amelioration\banc-reclasseur.py                  -> carnet actuel seul (top 1 / top 3)
  python amelioration\banc-reclasseur.py --reclasseur NOM  -> + reclassement par le cross-encoder NOM (sentence-transformers)
"""
import importlib.util, os, re, sys, time

ICI = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('carnet_commandes', os.path.join(ICI, '..', 'outils', 'carnet-commandes.py'))
cc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cc)

# Formulations familières ou avec fautes, comme l'utilisateur les tape vite (jamais vues par le réglage du carnet)
BANC_DUR = [
    ('c koi mon adress ip', 'ipconfig|get-netipaddress|getmac'),
    ('jveux tuer chrome il bloque', 'taskkill|stop-process'),
    ('comment je vire une appli de mon tel', 'adb-uninstall|adb:.*uninstall.*'),
    ('eteint le pc ds 1h', 'shutdown'),
    ('kel programme bouffe toute ma ram', 'tasklist|get-process'),
    ('le net marche pa', 'depannage:.*(network|internet|connect|wifi|wireless).*|ipconfig|netsh.*|ping|test-netconnection|ms-settings:network.*'),
    ('mettre a jour tt mes logiciel', 'winget'),
    ("c'est quoi ma version de windaube", 'winver|systeminfo|ver|get-computerinfo'),
    ("kelqu'un utilise le port 3000 ?", 'netstat|get-nettcpconnection'),
    ('est ce que google repond', 'ping|curl|test-netconnection'),
    ('mon pc a des fichier systeme cassé', 'sfc|dism'),
    ('faire un screen de mon tel', 'adb:take-a-screenshot|adb-shell|adb|screencap'),
    ('ouvrir un fichier zip', 'tar|expand-archive|7z'),
    ('regler le bluetooth', 'ms-settings:bluetooth'),
    ('baisser le son', 'set-volume|ms-settings:sound.*'),
    ('mettre une autre image en fond decran', 'ms-settings:personalization-background'),
    ('zipper mon dossier photos', 'compress-archive|tar|7z'),
    ("l'imprimante veut pas imprimer", 'depannage:.*print.*|get-printer|ms-settings:printers|.*print.*'),
    ("c'est koi le nom de mon pc", 'hostname|systeminfo|get-computerinfo'),
    ('je suis connecté avec quel compte', 'whoami'),
    ('lancer un truc chaque matin tout seul', 'schtasks.*|register-scheduledtask|new-scheduledtask.*'),
    ('verifier mon disque dur il fait du bruit', 'chkdsk|repair-volume|get-physicaldisk'),
    ('afficher les fichier caché', 'attrib|get-childitem|dir'),
    ("redemare l'ordi", 'shutdown|restart-computer'),
    ('liberer de la place sur le disque c', 'cleanmgr|ms-settings:storage.*|depannage:.*(space|storage|disk).*'),
    ('mettre du texte dans le presse papier', 'set-clipboard|clip'),
    ("changer l'heure du pc", 'set-date|tzutil|set-timezone|ms-settings:dateandtime'),
    ('trouver un mot dans plein de fichiers texte', 'findstr|select-string|find'),
    ("voir l'etat de la batterie du portable", 'powercfg|ms-settings:batterysaver.*'),
    ('mon tel est pas detecté', 'adb-devices|adb:query-for-devices|adb.*|depannage:.*usb.*'),
    ('redemarer le telephone', 'adb-reboot'),
    ("verifier qu'un fichier telechargé est pas corrompu", 'get-filehash|certutil'),
    ('ma souris va trop lentement', 'ms-settings:mousetouchpad|depannage:.*mouse.*'),
    ('activer le mode avion', 'ms-settings:network-airplanemode'),
    ('ecran bleu au demarage', 'depannage:.*(blue|stop|bsod|startup|boot).*'),
    ('voir mes cartes wifi et ethernet', 'get-netadapter|ipconfig|netsh.*'),
]


def verifier_banc():
    """Chaque réponse attendue doit exister dans le carnet (sinon la question est injuste)."""
    cles = [p['cle'] for p in cc.charger_tout()[0]]
    for q, a in BANC_DUR:
        if not any(re.fullmatch(a, k) for k in cles):
            print(f'   ATTENTION, aucune page ne correspond : {q} -> {a}')


def classement(q, nb):
    return re.findall(r'^## (\S+)', cc.chercher(q, nb, 'mixte'), re.M)


def mesurer(reclasser=None, nb_candidats=15):
    top1 = top3 = 0; t_total = 0.0
    pages = {p['cle']: p for p in cc.charger_tout()[0]}
    for q, attendu in BANC_DUR:
        t0 = time.time()
        noms = classement(q, nb_candidats if reclasser else 3)
        if reclasser:
            noms = reclasser(q, noms, pages)
        t_total += time.time() - t0
        ok = [bool(re.fullmatch(attendu, x)) for x in noms[:3]]
        top1 += bool(ok[:1] and ok[0]); top3 += any(ok)
        if not any(ok):
            print(f'   raté : {q} -> {noms[:3]}')
    n = len(BANC_DUR)
    print(f"{'reclasseur' if reclasser else 'carnet seul'} : top 1 = {top1}/{n}, top 3 = {top3}/{n}, {t_total / n:.2f} s par question")
    return top1, top3


def reclasseur_cross_encoder(nom):
    from sentence_transformers import CrossEncoder
    modele = CrossEncoder(nom, max_length=256, device='cpu')

    def reclasser(q, noms, pages):
        textes = [cc.texte_sens(pages[n])[:600] for n in noms]
        scores = modele.predict([(q, t) for t in textes])
        return [n for _, n in sorted(zip(scores, noms), key=lambda x: -x[0])]
    return reclasser


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    verifier_banc()
    mesurer()
    if '--reclasseur' in sys.argv:
        nom = sys.argv[sys.argv.index('--reclasseur') + 1]
        t0 = time.time(); r = reclasseur_cross_encoder(nom); print(f'chargement du reclasseur : {time.time() - t0:.1f} s')
        mesurer(r)
