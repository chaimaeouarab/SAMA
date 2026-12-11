"""Comprend la question avec un vocabulaire fermé (pas d'IA générative) : un sujet et, si possible, une culture.

Les mots darija et arabes sont des brouillons à faire relire par un locuteur natif.
"""
import re
import unicodedata
from dataclasses import dataclass
from difflib import SequenceMatcher

from app.donnees import _json

# Ordre de priorité : « quand semer du blé » parle de date, même si « semer » évoque aussi le choix.
SUJETS = {
    "eau": "eau irriguer irrigation arroser arrosage water irrigate watering ماء سقي نسقي اسقي lma sqi nsqi ns9i s9i",
    "risque": "risque danger secheresse risk risky drought خطر مخاطر جفاف khatar lkhatar khatr jafaf",
    "date": "quand date when متي وقتاش فاش موعد waqtach wa9tach fach fo9ach",
    "pluie": "pluie pleuvoir pleut meteo rain raining weather forecast مطر امطار شتا شتاء طقس chta lchta",
    "choix": "planter plante semer seme cultiver culture plant sow crop grow conseil conseille advice "
             "ازرع نزرع زرع نغرس محصول زراعه nzra3 nzre3 nghers zra3",
}
SUJETS = {s: set(m.split()) for s, m in SUJETS.items()}

# Noms courants, en plus des noms de crops.json.
SYNONYMES = {
    "softwheat": ["blé", "wheat", "قمح", "9am7", "gem7"], "durumwheat": ["durum"], "barley": ["ch3ir"],
    "maize": ["corn", "dra"], "fava": ["fève", "broad bean", "foul"], "chickpea": ["pois chiches"],
    "lentil": ["3des"], "pea": ["petit pois", "pea", "jelbana"], "onion": ["bsla"], "potato": ["patate", "batata"],
    "tomato": ["maticha"], "watermelon": ["della7"], "olive": ["zitoun"], "apple": ["pommes", "pomme"],
    "grape": ["raisin"], "almond": ["amande"], "fig": ["figue"], "citrus": ["orange"], "plum": ["prune"],
}


def mots(texte: str) -> list[str]:
    t = unicodedata.normalize("NFC", texte.lower()).replace("’", "'")
    # Sans accent, « maïs » devient « mais » (la conjonction) : on le met à l'abri.
    t = re.sub(r"\bmaïs\b|(?<=\bdu )mais\b|(?<=\ble )mais\b|(?<=\bmon )mais\b", "maizefr", t)
    # « الما » (l'eau en darija) perdrait son article et deviendrait « ما » (« que » ou « ne pas »).
    t = re.sub(r"\b([وبف]?ال|لل)ما\b", r"\1ماء", t)
    t = "".join(c for c in unicodedata.normalize("NFD", t) if not unicodedata.combining(c))
    t = t.translate(str.maketrans({"ة": "ه", "ى": "ي", "ـ": None}))
    res = []
    for m in re.findall(r"\w+", t):
        if "؀" <= m[0] <= "ۿ":
            m = re.sub(r"^[وبف]?ال(?=\w{2})|^لل(?=\w{2})", "", m)  # article et prépositions collés
        elif re.match(r"^l[0-9]", m):
            m = m[1:]  # arabizi : « l9am7 » = « le blé »
        elif len(m) > 4 and m[-1] in "sx":
            m = m[:-1]  # pluriel français ou anglais
        res.append(m)
    return res


def _noms():
    res = []
    for c in _json("crops.json"):
        for n in [*c["names"].values(), *SYNONYMES.get(c["id"], [])]:
            res.append((mots(n), c["id"]))
    # Les noms longs d'abord : « pomme de terre » avant « pomme », « الذرة الرفيعة » avant « الذرة ».
    return sorted(res, key=lambda e: (-len(e[0]), -len("".join(e[0]))))


NOMS = _noms()


def _meme_mot(a, b):
    """Tolère une petite faute d'écriture ou de transcription, seulement sur les mots assez longs."""
    return a == b or (min(len(a), len(b)) >= 5 and SequenceMatcher(None, a, b).ratio() >= 0.88)


def trouver_culture(texte: str) -> str | None:
    """Première culture citée dans le texte."""
    ms = mots(texte)
    for i in range(len(ms)):
        for nom, code in NOMS:
            if len(nom) <= len(ms) - i and all(_meme_mot(x, y) for x, y in zip(nom, ms[i:])):
                return code
    return None


@dataclass(frozen=True)
class Question:
    sujet: str | None
    culture: str | None


def comprendre(texte: str, historique: list[dict] = ()) -> Question:
    ms = mots(texte)
    culture = trouver_culture(texte)
    sujet = next((s for s, v in SUJETS.items() if any(m in v for m in ms)), None)
    if sujet is None and culture:
        sujet = "choix"
    if culture is None and sujet in ("eau", "date", "risque"):
        # « Et combien d'eau ? » : on reprend la dernière culture de la conversation.
        culture = next((c for m in reversed(historique) if (c := trouver_culture(m.get("texte") or ""))), None)
    return Question(sujet, culture)
