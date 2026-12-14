"""Comprend la question : un sujet, prédit par le classifieur (app/intention.py), et une culture, dans une liste fermée.

Les mots darija et arabes sont des brouillons à faire relire par un locuteur natif.
"""
import re
import unicodedata
from dataclasses import dataclass
from difflib import SequenceMatcher

from app.donnees import _json
from app.intention import classer, plier

# Noms courants, en plus des noms de crops.json.
SYNONYMES = {
    "softwheat": ["blé", "wheat", "قمح", "9am7", "gem7"], "durumwheat": ["durum"], "barley": ["ch3ir"],
    "maize": ["corn", "dra"], "fava": ["fève", "broad bean", "foul"], "chickpea": ["pois chiches"],
    "lentil": ["3des"], "pea": ["petit pois", "pea", "jelbana"], "onion": ["bsla"], "potato": ["patate", "batata"],
    "tomato": ["maticha"], "watermelon": ["della7"], "olive": ["zitoun"], "apple": ["pommes", "pomme"],
    "grape": ["raisin"], "almond": ["amande"], "fig": ["figue"], "citrus": ["orange"], "plum": ["prune"],
    "sunflower": ["nwar chems", "nouar chems"],
}
# Darija en lettres latines. Les voyelles et les variantes 9/q/g, 7/h, ch/sh sont gérées par `_cle_darija`.
DARIJA_LATINE = {
    "softwheat": "9am7 gamh", "barley": "ch3ir cha3ir", "oats": "khortal", "maize": "dra ladra", "fava": "foul",
    "chickpea": "7ommes", "lentil": "3des", "pea": "jelbana jalbana", "onion": "besla basla", "garlic": "touma",
    "potato": "btata batata", "carrot": "khizzo khizo", "tomato": "maticha matisha matecha", "pepper": "felfla",
    "courgette": "gar3a 9ar3a", "cabbage": "kromb lkrom", "watermelon": "della7 dellah",
    "alfalfa": "fessa fassa", "olive": "zitoun zaytoun", "almond": "louz", "grape": "3neb", "fig": "karmous",
    "apple": "teffa7 tofa7", "pomegranate": "remman romman", "plum": "ber9ou9",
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
        elif len(m) > 4 and m[-1] in "sx" and not re.search(r"\d", m):  # « 7ommes » n'est pas un pluriel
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


def _cle_darija(mot: str) -> str:
    """« gmh », « 9am7 » et « lgm7 » donnent la même clé : sans article, sans voyelle, lettres rapprochées.

    Une voyelle finale compte : « ch3ir » (orge) n'est pas « ch3ri » (mes cheveux)."""
    m = plier(re.sub(r"^(?:el|al|l)(?=[^aeiouy])", "", mot))
    return re.sub(r"[aeiouy]", "", m) + ("+" if m[-1:] in tuple("aeiouy") else "")


def _cles_darija():
    exacts, cles = {}, {}
    for code, noms in DARIJA_LATINE.items():
        for nom in noms.split():
            # `mots` enlève un « s » final, comme à un pluriel français : « karmous » arrive ici en « karmou ».
            for forme in (nom, plier(nom), *mots(nom)):
                exacts[forme] = exacts["l" + forme] = code
            # « lmatch » et « lkarama » auraient la même clé que « maticha » et « kromb » : écritures exactes seulement.
            if len(_cle_darija(nom).rstrip("+")) >= 3 and code not in ("tomato", "cabbage"):
                cles[_cle_darija(nom)] = code
    return exacts, cles


EXACTS, CLES = _cles_darija()


def _culture_darija(mot: str) -> str | None:
    if mot in EXACTS:
        return EXACTS[mot]
    # La clé sans voyelle est vague : seulement pour un mot écrit à la façon darija (chiffre, article « l » collé,
    # ou aucune voyelle), sinon des mots français ou anglais seraient pris pour des cultures.
    if re.search(r"\d|^l[^aeiouy]", mot) or not re.search(r"[aeiouy]", mot):
        return CLES.get(_cle_darija(mot))
    return None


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
        if code := _culture_darija(ms[i]):
            return code
    return None


@dataclass(frozen=True)
class Question:
    sujet: str | None  # None = le classifieur doute
    culture: str | None
    proches: tuple[str, ...] = ()  # sujets du plus au moins probable, pour proposer des questions


def comprendre(texte: str, historique: list[dict] = ()) -> Question:
    sujet, proches = classer(texte)
    culture = trouver_culture(texte)
    if culture is None and sujet in ("eau", "date", "risque"):
        # « Et combien d'eau ? » : on reprend la dernière culture de la conversation.
        culture = next((c for m in reversed(historique) if (c := trouver_culture(m.get("texte") or ""))), None)
    return Question(sujet, culture, tuple(proches))
