"""Checks the texts and writes Foldsmith/Localizable.xcstrings: python3 tools/strings/build.py [json for the preview]"""
import json, os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.normpath(os.path.join(here, "../.."))
sys.path.insert(0, here); sys.dont_write_bytecode = True
from words import W
ORDER = ("en", "de", "fr", "es", "tr", "ja", "ko")
table = {k: dict(zip(ORDER, v)) for k, v in W.items()}
def marks(s): return sorted(re.findall(r"%(?:\d\$)?@", s))
bad = [f"{k}: {len(v)} languages" for k, v in W.items() if len(v) != len(ORDER)]
for k, t in table.items():
    for lang, s in t.items():
        if marks(s) != marks(t["en"]): bad.append(f"{k} [{lang}]: {marks(s)}")
        if not s.strip() or "—" in s: bad.append(f"{k} [{lang}]: empty or dash")
if bad: sys.exit("\n".join(bad))
unit = lambda s: {"stringUnit": {"state": "translated", "value": s}}
cat = {"sourceLanguage": "en", "version": "1.0", "strings": {k: {"extractionState": "manual", "localizations": {l: unit(s) for l, s in sorted(t.items())}} for k, t in sorted(table.items())}}
with open(os.path.join(root, "Foldsmith/Localizable.xcstrings"), "w") as f: json.dump(cat, f, ensure_ascii=False, indent=2, separators=(",", " : ")); f.write("\n")
if len(sys.argv) > 1: json.dump(table, open(sys.argv[1], "w"), ensure_ascii=False)
print(len(table), "texts in", len(ORDER), "languages")
