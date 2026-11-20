import sys, re
# usage : pages.py fichier.txt 9-12,27 [max_car_par_page]
f, plages = sys.argv[1], sys.argv[2]
mx = int(sys.argv[3]) if len(sys.argv) > 3 else 99999
t = open(f, encoding="utf-8").read()
p = t.split("\f") if "\f" in t else re.split(r"\n===== PAGE \d+ =====\n", t)
sys.stdout.reconfigure(encoding="utf-8")
for morceau in plages.split(","):
    a, _, b = morceau.partition("-")
    for i in range(int(a), int(b or a) + 1):
        if i - 1 < len(p):
            x = re.sub(r"-\n(\w)", r"\1", p[i - 1])
            x = re.sub(r"\s+", " ", x).strip()
            print(f"[p{i}] {x[:mx]}")
