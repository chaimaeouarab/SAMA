"""Phrases pour le classifieur de sujet : générées par une IA (phrases/*.txt) et écrites par de vraies personnes (DODa, MASSIVE).

Aucune de ces phrases ne vient d'un agriculteur.
"""
import itertools
import json
import random
import re
import tarfile
from collections import namedtuple
from pathlib import Path

from app.donnees import _json
from app.langue import ecriture, normaliser
from entrainement import corpus_langue as corpus
from entrainement.langue import _moitie, couper

DOSSIER = Path(__file__).parent / "phrases"
Phrase = namedtuple("Phrase", "texte sujet langue alphabet origine")  # origine : ia, ia-courante, doda ou massive
VARIANTES = 60  # par modèle de phrase

NOMS_LATINS = ("l9am7 lgm7 lgamh lgmh 9am7 ch3ir lch3ir lful lfoul btata lbtata batata matisha maticha matecha jelbana "
               "bsla lbsla della7 dellah lfssa ldra 3des l3des lhmms zitoun lkhizo lgr3a lkrom felfla nouar chems ltofa7 louz").split()
EN_PLUS = {"FRANCAIS": ["blé", "patates", "pastèque", "tomates", "oignons", "olives", "fèves"],
           "ANGLAIS": ["wheat", "corn", "potatoes", "tomatoes", "onions", "beans", "barley"],
           "DARIJA": ["القمح", "الزرع", "البطاطا", "الماطيشة"], "ARABE": ["القمح", "البطاطا"]}
CODE = {"FRANCAIS": "fr", "ANGLAIS": "en", "ARABE": "ar", "DARIJA": "dar"}


def lire(nom):
    """[(sujet, langue, alphabet, ligne)]"""
    res, cellule = [], None
    for ligne in (DOSSIER / nom).read_text(encoding="utf-8").splitlines():
        if ligne.startswith("== "):
            cellule = tuple(ligne[3:].split())
        elif ligne.strip() and not ligne.startswith("#"):
            res.append((*cellule, ligne.strip()))
    return res


def noms_cultures(langue, alphabet):
    if alphabet == "latin" and langue == "DARIJA":
        return NOMS_LATINS
    return [c["names"][CODE[langue]].lower() for c in _json("crops.json")] + EN_PLUS[langue]


def bruiter(t, alea, darija_latine):
    """Une petite faute de frappe ; en darija latine, aussi une autre façon d'écrire un son."""
    if darija_latine and alea.random() < 0.6:
        a, b = alea.choice([("9", "q"), ("9", "g"), ("9", "k"), ("7", "h"), ("3", "a"), ("3", ""), ("ch", "sh"), ("ch", "x"),
                            ("o", "ou"), ("e", ""), ("a", "e"), ("kh", "5"), ("kh", "x"), ("w", "ou"), ("i", "y"), ("th", "t")])
        t = t.replace(a, b) if alea.random() < 0.5 else t.replace(a, b, 1)
    if len(t) > 8 and alea.random() < 0.35:
        i = alea.randrange(1, len(t) - 2)
        t = alea.choice([t[:i] + t[i + 1:], t[:i] + t[i] + t[i:], t[:i] + t[i + 1] + t[i] + t[i + 2:]])
    return t


def developper(sujet, langue, alphabet, modele, alea, n=VARIANTES):
    """n phrases au plus à partir de « {quand|kan} semer C »."""
    parties = [p[1:-1].split("|") if p.startswith("{") else [p] for p in re.findall(r"\{[^}]*\}|[^{]+", modele)]
    possibles = list(itertools.islice(itertools.product(*parties), 20000))
    noms, res = noms_cultures(langue, alphabet), set()
    for choix in alea.sample(possibles, min(n, len(possibles))):
        t = re.sub(r"\bC\b", lambda _: alea.choice(noms), "".join(choix))
        res.add(" ".join(t.split()))
        res.add(" ".join(bruiter(t, alea, langue == "DARIJA" and alphabet == "latin").split()))
    return [Phrase(t, sujet, langue, alphabet, "ia") for t in sorted(res) if t]


def massive():
    """Vraies phrases dites à un assistant vocal : météo, saluts, et tout le reste comme hors sujet."""
    res, alea = [], random.Random(5)
    ecarter = {"general_quirky", "datetime_query", "datetime_convert"}
    with tarfile.open(corpus.DOSSIER / "massive.tar.gz") as t:
        for m in t:
            langue = next((la for la, c in corpus.MASSIVE.items() if m.name.endswith(f"/{c}.jsonl")), None)
            if langue is None or "/._" in m.name:
                continue
            groupes = {"pluie": set(), "aide": set(), "hors_sujet": set()}
            for x in map(json.loads, t.extractfile(m)):
                if x["intent"] not in ecarter:
                    s = {"weather_query": "pluie", "general_greet": "aide"}.get(x["intent"], "hors_sujet")
                    groupes[s].add(x["utt"])
            alphabet = "arabe" if langue == "ARABE" else "latin"
            for s, textes in groupes.items():
                garder = [x for x in sorted(textes) if ecriture(normaliser(x)) == alphabet]
                for x in alea.sample(garder, min(400, len(garder))):
                    res.append(Phrase(x, s, langue, alphabet, "massive"))
    return res


PLUIE = re.compile(r"\brain", re.I)
QUESTION_PLUIE = re.compile(r"\?|going to rain|will rain|supposed to rain|rain this year|it's raining|check the weather", re.I)
# Certaines traductions de DODa sont fausses : la phrase darija doit elle-même parler de pluie.
PLUIE_DARIJA = re.compile(r"ch+[ea]?t|sht|xt|شت|شات", re.I)
# Phrases DODa trop proches d'un autre sujet pour être étiquetées « hors sujet » sans les relire une par une.
PROCHES = re.compile(r"\b(rain\w*|weather|sun\w*|hot|cold|snow|wind\w*|storm|years?|seasons?|water\w*|months?|plants?|crops?|seeds?|sow|"
                     r"farm\w*|hello|hi|hey|thank\w*|how are you|help|good (morning|night|evening)|who are you|welcome|bye|goodbye|"
                     r"peace|when|risk\w*|danger\w*|afraid|advice|grow\w*)\b", re.I)


def doda(role):
    """Vraies phrases en darija. Pluie : validation seulement. Hors sujet : une moitié pour chaque rôle."""
    alea, pluie, autres = random.Random(6), [], []
    for latin, arabe, anglais in corpus.doda():
        if PLUIE.search(anglais) and QUESTION_PLUIE.search(anglais) and PLUIE_DARIJA.search(latin):
            pluie.append((latin, arabe))
        elif len(anglais.split()) >= 3 and not PROCHES.search(anglais):
            if _moitie(normaliser(anglais)) == (0 if role == "entrainement" else 1):
                autres.append((latin, arabe))
    autres = alea.sample(autres, 500 if role == "entrainement" else 150)
    res = []
    for sujet, paires in (("hors_sujet", autres), *([("pluie", pluie)] if role == "validation" else [])):
        for i, alphabet in enumerate(("latin", "arabe")):
            res += [Phrase(couper(p[i], 12), sujet, "DARIJA", alphabet, "doda") for p in paires
                    if normaliser(p[i]) and ecriture(normaliser(p[i])) == alphabet]
    return res


def sans_doublon(phrases):
    return list({(normaliser(p.texte), p.sujet): p for p in phrases}.values())


def suggestions():
    """Les questions proposées en boutons (app/textes.json) : l'assistant doit toujours comprendre les siennes."""
    res = []
    for la, t in json.loads((Path(__file__).parents[1] / "app" / "textes.json").read_text(encoding="utf-8")).items():
        alphabet = "latin" if la in ("FRANCAIS", "ANGLAIS") else "arabe"
        for cle, texte in t.items():
            if cle.startswith(("q_", "qc_")):
                sujet = cle.split("_", 1)[1]
                res += [Phrase(texte.format(culture=nom), sujet, la, alphabet, "ia") for nom in noms_cultures(la, alphabet)]
    return res


def entrainement():
    alea = random.Random(4)
    ia = [p for c in [*lire("entrainement.txt"), *lire("entrainement_2.txt")] for p in developper(*c, alea)]
    return sans_doublon([*ia, *suggestions(), *massive(), *doda("entrainement")])


def validation():
    ia = [Phrase(t, s, la, a, o) for f, o in (("validation.txt", "ia"), ("validation_courante.txt", "ia-courante"))
          for s, la, a, t in lire(f)]
    return sans_doublon([*ia, *doda("validation")])
