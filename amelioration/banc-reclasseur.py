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
# Idée n°53 (20/11/2026) : banc de CONTRÔLE, écrit AVANT la normalisation des fautes / sms et jamais utilisé pour la régler.
# Le banc dur ci-dessus sert à la mise au point ; celui-ci dit si elle marche sur des phrases qu'elle n'a pas vues.
BANC_CONTROLE = [
    ('koman je ferme un programme ki repond plu', 'taskkill|stop-process'),
    ('c koi mon adresse mac', 'getmac|ipconfig|get-netadapter'),
    ('vider la corbeil', 'clear-recyclebin'),
    ('tester ma conexion internet', 'ping|test-netconnection|depannage:.*(network|internet|connect).*'),
    ('lister les fichier dun dossier', 'get-childitem|tree|where'),
    ("qui est connecté sur l'ordi", 'whoami|query.*|quser'),
    ('arreter lordi maintenant', 'shutdown|stop-computer'),
    ('voir les tache planifié', 'schtasks.*|get-scheduledtask'),
    ('renomer plein de fichier dun coup', 'rename-item|ren'),
    ("voir l'historique de mon depot git", 'git-log'),
    ('clonner un depot git', 'git-clone'),
    ('mettre en pause les mise a jour windows', 'ms-settings:windowsupdate.*'),
    ('activer le bluetooth stp', 'ms-settings:bluetooth'),
    ('regler la luminosite de lecran', 'ms-settings:display|depannage:.*bright.*'),
    ('voir mes pilote installé', 'driverquery|pnputil|get-pnpdevice'),
    ('le wifi se coupe tt le temps', 'depannage:.*(wireless|wifi|wi-fi).*|netsh.*|ms-settings:network.*'),
    ('ecrire du texte ds un fichier', 'set-content|out-file|add-content'),
    ('calculer le hash dun fichier', 'get-filehash|certutil'),
    ('liste des port ouvert sur le pc', 'netstat|get-nettcpconnection'),
    ('c koi les programmes ki se lance au demarage', 'ms-settings:startupapps|get-ciminstance|tasklist'),
    ('desinstaler un logiciel', 'winget|ms-settings:appsfeatures.*'),
    ('instaler vlc', 'winget'),
    ('voir les logs de mon tel', 'adb-logcat'),
    ('redemarer un service windows', 'restart-service|sc|net'),
    ('changer le clavier en qwerty', 'ms-settings:keyboard|ms-settings:regionlanguage.*|set-winuserlanguagelist'),
    ('mettre le pc en veille prolongé', 'shutdown|powercfg'),
    ('formater une cle usb', 'format-volume|format|diskpart'),
    ("voir l'arborescence dun dossier", 'tree|get-childitem'),
    ('modifier les notif de windows', 'ms-settings:notifications'),
    ('installer une apk sur mon tel', 'adb-install|adb:install.*'),
]
# Idée n°55 (20/11/2026) : banc NEUF « vocabulaire », écrit AVANT d'ajouter les mots techniques au carnet et jamais utilisé
# pour le régler. Phrases en français correct avec des mots du métier (formater, arborescence, partition, chiffrer…).
BANC_VOCABULAIRE = [
    ('formater le disque d en ntfs', 'format-volume|format|diskpart'),
    ("afficher l'arborescence du dossier documents", 'tree'),
    ('mettre l\'ordinateur en hibernation', 'shutdown|powercfg|ms-settings:powersleep|depannage:.*hibernation.*'),
    ('défragmenter le disque dur', 'defrag|optimize-volume'),
    ('créer une nouvelle partition', 'new-partition|diskpart'),
    ('agrandir une partition', 'resize-partition|diskpart'),
    ('chiffrer le disque avec bitlocker', 'enable-bitlocker|manage-bde.*'),
    ('changer le fuseau horaire', 'tzutil|set-timezone|ms-settings:dateandtime'),
    ('afficher la table de routage', 'route|get-netroute'),
    ('comparer le contenu de deux fichiers', 'fc|compare-object'),
    ("trier les lignes d'un fichier texte", 'sort|sort-object'),
    ("compter les lignes d'un fichier", 'measure-object|find'),
    ('créer un lien symbolique vers un dossier', 'mklink|new-item'),
    ('voir les périphériques branchés', 'get-pnpdevice|pnputil'),
    ('fermer ma session windows', 'logoff|shutdown'),
    ('créer un point de restauration', 'checkpoint-computer'),
    ('exporter une clé du registre', 'reg-export|reg'),
    ("extraire le contenu d'une archive", 'expand-archive|tar'),
    ('réparer les fichiers système endommagés', 'sfc|dism.*'),
    ('voir les tâches programmées', 'schtasks.*|get-scheduledtask'),
    ('écrire une ligne à la fin d\'un fichier', 'add-content|out-file'),
    ('renommer un fichier en powershell', 'rename-item|ren'),
    ("lister le contenu d'un répertoire", 'get-childitem|dir|tree'),
    ('voir mon adresse mac', 'getmac|ipconfig|get-netadapter'),
    ('rapport sur la santé de la batterie', 'powercfg'),
    ('monter un lecteur réseau', 'new-psdrive|net.*'),
    ('désactiver un périphérique', 'disable-pnpdevice|pnputil'),
    ('vérifier les secteurs défectueux du disque', 'chkdsk|repair-volume'),
    ('afficher les volumes et les lettres de lecteur', 'get-volume|get-partition|diskpart|mountvol'),
    ('purger le cache dns', 'ipconfig|clear-dnsclientcache'),
]


def verifier_banc(questions=BANC_DUR):
    """Chaque réponse attendue doit exister dans le carnet (sinon la question est injuste)."""
    cles = [p['cle'] for p in cc.charger_tout()[0]]
    for q, a in questions:
        if not any(re.fullmatch(a, k) for k in cles):
            print(f'   ATTENTION, aucune page ne correspond : {q} -> {a}')


def classement(q, nb):
    return re.findall(r'^## (\S+)', cc.chercher(q, nb, 'mixte'), re.M)


def mesurer(reclasser=None, nb_candidats=15, questions=BANC_DUR, titre='banc dur'):
    top1 = top3 = plafond = 0; t_total = 0.0
    pages = {p['cle']: p for p in cc.charger_tout()[0]}
    for q, attendu in questions:
        t0 = time.time()
        noms = classement(q, nb_candidats if reclasser else 3)
        plafond += any(re.fullmatch(attendu, x) for x in noms)  # la bonne page est-elle parmi les candidates ?
        if reclasser:
            noms = reclasser(q, noms, pages)
        t_total += time.time() - t0
        ok = [bool(re.fullmatch(attendu, x)) for x in noms[:3]]
        top1 += bool(ok[:1] and ok[0]); top3 += any(ok)
        if not any(ok):
            print(f'   raté : {q} -> {noms[:3]}')
    n = len(questions)
    print(f"{titre}, {'reclasseur' if reclasser else 'carnet seul'} : top 1 = {top1}/{n}, top 3 = {top3}/{n}, {t_total / n:.2f} s par question"
          + (f", bonne page parmi les {nb_candidats} candidates : {plafond}/{n}" if reclasser else ''))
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
    verifier_banc(); verifier_banc(BANC_CONTROLE); verifier_banc(BANC_VOCABULAIRE)
    mesurer()
    mesurer(questions=BANC_CONTROLE, titre='banc de contrôle')
    mesurer(questions=BANC_VOCABULAIRE, titre='banc vocabulaire')
    if '--reclasseur' in sys.argv:
        nom = sys.argv[sys.argv.index('--reclasseur') + 1]
        t0 = time.time(); r = reclasseur_cross_encoder(nom); print(f'chargement du reclasseur : {time.time() - t0:.1f} s')
        mesurer(r)
