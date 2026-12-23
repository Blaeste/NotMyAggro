"""Vérifie les textes : chaque clé française a son anglais, mêmes formats, aucun caractère hors Latin-1, aucune inutile."""
import glob, io, os, re, sys
sys.stdout.reconfigure(encoding="utf-8")
D = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "NotMyAggro")
S = r'"((?:[^"\\]|\\.)*)"'
used, en, bad = {}, {}, []
for p in glob.glob(D + "/*.lua"):
    s = open(p, encoding="utf-8").read()
    for k in re.findall(r"\bL\[" + S + r"\]", s): used[k] = os.path.basename(p)
    if p.endswith("Indicator.lua"):                        # libellés de textures : L[t[2]]
        for k in re.findall(r'^    \{ "\w+", ' + S + ",", s, re.M): used[k] = "Indicator.lua"
for p in glob.glob(D + "/Locales/*.lua"):
    for k, v in re.findall(r"^EN\[" + S + r"\]\s*=\s*" + S, open(p, encoding="utf-8").read(), re.M): en[k] = v
fmt = lambda t: re.findall(r"%[.\d]*[a-z%]", t)
for k, f in used.items():
    if k not in en: bad.append(f"sans anglais ({f}) : {k}")
for k, v in en.items():
    if k not in used: bad.append(f"inutile : {k}")
    if fmt(k) != fmt(v): bad.append(f"formats differents : {k}")
    if any(ord(c) > 255 for c in k + v): bad.append(f"hors Latin-1 : {k}")
print("\n".join(bad) if bad else f"OK    textes : {len(used)} cles, toutes traduites")
sys.exit(1 if bad else 0)
