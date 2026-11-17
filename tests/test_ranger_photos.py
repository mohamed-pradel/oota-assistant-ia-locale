# -*- coding: utf-8 -*-
"""Tests de outils\\ranger-photos.py (17/11/2026) : sans IA, sur de petites photos fabriquées dans un dossier temporaire.
Le plus important : l'original n'est JAMAIS modifié, et le tri ne peut pas écrire dans l'original ni par-dessus un dossier existant."""
import contextlib, hashlib, importlib.util, io, os, sys, tempfile, unittest
from datetime import datetime

ICI = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('ranger_photos', os.path.join(os.path.dirname(ICI), 'outils', 'ranger-photos.py'))
rp = importlib.util.module_from_spec(spec)
sys.modules['ranger_photos'] = rp
spec.loader.exec_module(rp)

try:
    from PIL import Image
except ImportError:
    Image = None


def photo(chemin, taille=(800, 600), date=None, appareil=None, couleur=(200, 30, 30)):
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    im = Image.new('RGB', taille, couleur)
    ex = im.getexif()
    if date:
        ex[306] = date
    if appareil:
        ex[271], ex[272] = appareil
    im.save(chemin, exif=ex)


def empreintes(dossier):
    r = {}
    for dp, _, fs in os.walk(dossier):
        for f in fs:
            p = os.path.join(dp, f)
            with open(p, 'rb') as fh:
                r[os.path.relpath(p, dossier)] = hashlib.sha1(fh.read()).hexdigest()
    return r


class Lecture(unittest.TestCase):
    def test_date_dans_le_nom(self):
        self.assertEqual(rp.date_du_nom('IMG_20170914_153022.jpg'), datetime(2017, 9, 14, 15, 30, 22))
        self.assertEqual(rp.date_du_nom('IMG-20170914-WA0001.jpg'), datetime(2017, 9, 14))
        self.assertEqual(rp.date_du_nom('Screenshot_2021-03-05-10-11-12.png'), datetime(2021, 3, 5, 10, 11, 12))
        self.assertIsNone(rp.date_du_nom('DSC01234.JPG'))
        self.assertIsNone(rp.date_du_nom('photo_20171345.jpg'))   # mois 13 : pas une date

    def test_contexte_du_dossier(self):
        self.assertEqual(rp.contexte(r'Vacances Tanger\DCIM\100APPLE\IMG_1.JPG'), 'Vacances Tanger')
        self.assertEqual(rp.contexte(r'photo du yemen\x.jpg'), 'Yemen')
        self.assertEqual(rp.contexte(r'Dossier Maya sanaa (4)\x.jpg'), 'Maya sanaa')
        self.assertEqual(rp.contexte(r'WhatsApp Images\Sent\x.jpg'), 'WhatsApp')
        self.assertEqual(rp.contexte(r'Nouveau dossier (2)\x.jpg'), 'Divers')

    def test_image_d_internet_ou_photo(self):
        petite = {'genre': 'image', 'ext': '.jpg', 'l': 120, 'h': 90}
        self.assertTrue(rp.est_telechargee(petite, r'Divers\logo.jpg'))
        self.assertFalse(rp.est_telechargee(dict(petite, appareil='Apple iPhone'), r'Divers\IMG_1.jpg'))
        self.assertTrue(rp.est_telechargee({'genre': 'image', 'ext': '.jpg', 'l': 2000, 'h': 1500, 'appareil': 'x'}, r'Recette_fichiers\a.jpg'))
        self.assertFalse(rp.est_telechargee({'genre': 'image', 'ext': '.jpg', 'l': 1600, 'h': 1200}, r'Famille\scan.jpg'))

    def test_lieu_ville_la_plus_proche_sinon_pays_sinon_gps(self):
        v = {'grille': {}, 'pays': {'MA': 'Maroc'}}
        for nom, la, lo, pays, pop in [('Tangier', 35.767, -5.8, 'MA', 950000), ('Petiteville', 35.9, -5.6, 'MA', 16000)]:
            v['grille'].setdefault((int(la // 1), int(lo // 1)), []).append((nom, la, lo, pays, pop))
        self.assertEqual(rp.lieu(35.78, -5.81, v), 'Tangier')
        self.assertEqual(rp.lieu(35.0, -5.7, v), 'Maroc')       # à ~90 km : pas de ville, mais le pays
        self.assertEqual(rp.lieu(10.0, 10.0, v), 'GPS 10.0,10.0')


@unittest.skipIf(Image is None, 'Pillow absent')
class TriComplet(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.src = os.path.join(self.tmp, 'Mes photos')
        photo(os.path.join(self.src, 'Vacances Tanger', 'DCIM', 'IMG_0001.JPG'), date='2017:09:14 15:30:22', appareil=('Apple', 'iPhone 6'))
        photo(os.path.join(self.src, 'Copie', 'IMG_0001.JPG'), date='2017:09:14 15:30:22', appareil=('Apple', 'iPhone 6'))   # doublon exact
        photo(os.path.join(self.src, 'WhatsApp Images', 'IMG-20190102-WA0003.jpg'), couleur=(0, 90, 200))
        photo(os.path.join(self.src, 'Divers', 'logo.png'), taille=(100, 100), couleur=(5, 5, 5))
        photo(os.path.join(self.src, 'Famille', 'scan.jpg'), taille=(1200, 900), couleur=(9, 99, 9))
        with open(os.path.join(self.src, 'notes.txt'), 'w') as f:
            f.write('pas une photo')
        self.avant = empreintes(self.src)

    def lancer(self, *args):
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie):
            code = rp.main(list(args))
        return code, sortie.getvalue()

    def test_copie_triee_et_original_intact(self):
        code, texte = self.lancer('copier', self.src)
        self.assertEqual(code, 0, texte)
        dest = self.src + ' - TRIÉES'
        copies = empreintes(dest)
        self.assertIn(os.path.join('1 - Photos et videos perso', '2017', '2017-09 Septembre - Vacances Tanger', '2017-09-14 153022 - IMG_0001.JPG'), copies)
        self.assertIn(os.path.join('1 - Photos et videos perso', '2019', '2019-01 Janvier - WhatsApp', '2019-01-02 000000 - IMG-20190102-WA0003.jpg'), copies)
        self.assertIn(os.path.join('2 - Photos perso sans date', 'Famille', 'scan.jpg'), copies)
        self.assertIn(os.path.join('3 - Images internet et telechargements', 'Divers', 'logo.png'), copies)
        self.assertEqual(sum(1 for k in copies if k.endswith('IMG_0001.JPG')), 1)   # le doublon n'est copié qu'une fois
        self.assertIn('index - origine vers nouveau.csv', copies)
        self.assertEqual(empreintes(self.src), self.avant)                             # original : mêmes fichiers, même contenu
        self.assertIn('FAIT', texte)

    def test_simulation_ne_copie_rien(self):
        code, texte = self.lancer('simuler', self.src)
        self.assertEqual(code, 0)
        self.assertIn('SIMULATION', texte)
        self.assertFalse(os.path.exists(self.src + ' - TRIÉES'))
        self.assertEqual(empreintes(self.src), self.avant)

    def test_refus_d_ecrire_dans_l_original_ou_par_dessus(self):
        code, texte = self.lancer('copier', self.src, '--vers', os.path.join(self.src, 'tri'))
        self.assertEqual(code, 1)
        self.assertIn("EN DEHORS du dossier d'origine", texte)
        plein = os.path.join(self.tmp, 'deja')
        os.makedirs(plein)
        open(os.path.join(plein, 'x.txt'), 'w').close()
        code, texte = self.lancer('copier', self.src, '--vers', plein)
        self.assertEqual(code, 1)
        self.assertIn("n'est pas vide", texte)
        self.assertEqual(empreintes(self.src), self.avant)


if __name__ == '__main__':
    unittest.main()
