"""Textes de l'interface : une seule source, textes/interface.json, pour le mobile et le web.

Le web lit ce fichier directement. Pour le mobile, ce script écrit lib/core/textes.dart.
Il met aussi à jour docs/ui_strings_review.csv ; les relectures déjà notées sont gardées si le texte n'a pas changé.
Lancer après chaque modification : python scripts/generer_textes.py && dart format lib/core/textes.dart
"""
import csv
import json
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
LANGUES = ["dar", "ar", "en", "fr"]  # même ordre que AppLang dans lib/core/strings.dart
textes = json.loads((RACINE / "textes/interface.json").read_text(encoding="utf-8"))


def dart(s):
    s = s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$").replace("\n", "\\n")
    # Marques invisibles de direction (elles gardent « -5.55 » lisible en arabe) : écrites en clair.
    return "'" + s.replace("\u2066", "\\u2066").replace("\u2069", "\\u2069") + "'"


lignes = [
    "/// FICHIER GÉNÉRÉ par scripts/generer_textes.py : modifier textes/interface.json.",
    "/// Ordre : darija, arabe, anglais, français.",
    "/// Darija et arabe : BROUILLONS, reviewed:false jusqu'à la relecture (docs/ui_strings_review.csv).",
    "const Map<String, List<String>> textes = {",
    *(f"  {dart(cle)}: [{', '.join(dart(v[l]) for l in LANGUES)}]," for cle, v in textes.items()),
    "};",
]
(RACINE / "lib/core/textes.dart").write_text("\n".join(lignes) + "\n", encoding="utf-8")

revue = RACINE / "docs/ui_strings_review.csv"
anciennes = {}
if revue.exists():
    with open(revue, encoding="utf-8-sig", newline="") as f:
        anciennes = {tuple(r[:5]): r[5:] for r in list(csv.reader(f))[1:]}
with open(revue, "w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["key", *LANGUES, "reviewed", "reviewer", "correction"])
    for cle, v in textes.items():
        ligne = [cle, *(v[l] for l in LANGUES)]
        w.writerow(ligne + anciennes.get(tuple(ligne), ["false", "", ""]))
print("textes :", len(textes))
