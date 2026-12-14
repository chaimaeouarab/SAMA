"""Questions sur le passé : quelles saisons l'agriculteur demande, et quelles ont été les extrêmes.

Saison = pluie du 1er octobre au 31 mai, comme le tableau de bord.
"""
import re

from app.langue import normaliser

# « L'année dernière », dans les 4 langues (textes normalisés). À relire par un locuteur natif.
DERNIERE = re.compile(r"\b(l ?an(nee)? (derniere?|passee?)|saison (derniere|passee)|last (year|season)|previous (year|season)|"
                      r"l?(3am|mossim) (li|lli) (fat|daz)|3am nawal)\b|"
                      r"(العام|الموسم) (اللي|لي) (فات|داز)|(السنة|سنة) الماضية|(العام|الموسم) الماضي|عام نول")
# « Depuis 1984 » donne une période, pas une saison.
DEPUIS = re.compile(r"\b(?:depuis|since|mn|men|من|منذ)\s+(?:19|20)\d\d", re.I)
EXTREMES = 3


def saisons_demandees(texte: str, derniere: int) -> list[int]:
    """Années de début des saisons citées. « 2015 » seul touche deux saisons : on donne les deux plutôt que de deviner."""
    res, texte = [], DEPUIS.sub(" ", texte)
    for a, b in re.findall(r"(?<!\d)((?:19|20)\d\d)(?:\s*[-/]\s*((?:19|20)?\d\d))?(?!\d)", texte):
        a = int(a)
        res += [a] if b and int(b) % 100 == (a + 1) % 100 else [a - 1, a]
    if not res and DERNIERE.search(normaliser(texte)):
        res = [derniere]
    return sorted(set(res))[:4]


def annees_citees(texte: str) -> str:
    return ", ".join(dict.fromkeys(re.findall(r"(?<!\d)(?:19|20)\d\d(?!\d)", texte)))


def extremes(pluies: dict[int, float]) -> tuple[list[int], list[int]]:
    """(les plus sèches, les plus humides), la plus marquée d'abord."""
    ordre = sorted(pluies, key=pluies.get)
    return ordre[:EXTREMES], ordre[::-1][:EXTREMES]
