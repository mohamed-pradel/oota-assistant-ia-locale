import pymupdf, sys, os, subprocess, tempfile, re
from concurrent.futures import ThreadPoolExecutor
TESS = r"C:\Program Files\Tesseract-OCR\tesseract.exe"
ENV = dict(os.environ, OMP_THREAD_LIMIT="1")
sortie = sys.argv[1]
os.makedirs(sortie, exist_ok=True)
tmp = tempfile.mkdtemp()


def ocr_page(args):
    pdf, i = args
    d = pymupdf.open(pdf)
    img = os.path.join(tmp, f"{os.getpid()}_{abs(hash(pdf))}_{i}.png")
    d[i].get_pixmap(dpi=170, colorspace=pymupdf.csGRAY).save(img)
    r = subprocess.run([TESS, img, "stdout", "-l", "eng", "--psm", "1"], capture_output=True, env=ENV)
    os.remove(img)
    return f"\n===== PAGE {i+1} =====\n" + r.stdout.decode("utf-8", "ignore")


with ThreadPoolExecutor(max_workers=10) as pool:
    for pdf in sys.argv[2:]:
        nom = re.sub(r'[^\w\-]+', '_', os.path.basename(pdf))[:120] + ".txt"
        dest = os.path.join(sortie, nom)
        if os.path.exists(dest):
            continue
        n = pymupdf.open(pdf).page_count
        morceaux = list(pool.map(ocr_page, [(pdf, i) for i in range(n)]))
        open(dest + ".part", "w", encoding="utf-8").write("".join(morceaux))
        os.replace(dest + ".part", dest)
        print("FINI", nom, n, "pages", flush=True)
