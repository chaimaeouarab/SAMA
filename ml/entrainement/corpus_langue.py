"""Télécharge les corpus du classifieur de langue dans ml/corpus/ (hors de Git) et les lit.

Sources et licences : ml/README.md. DODa est en CC BY-NC : pas d'usage commercial du modèle sans accord.

Usage : python -m entrainement.corpus_langue
"""
import bz2
import csv
import hashlib
import json
import tarfile
import urllib.request
from pathlib import Path

DOSSIER = Path(__file__).resolve().parents[1] / "corpus"
FICHIERS = {
    "doda.csv": "https://raw.githubusercontent.com/darija-open-dataset/dataset/main/sentences/sentences.csv",
    "massive.tar.gz": "https://amazon-massive-nlu-dataset.s3.amazonaws.com/amazon-massive-dataset-1.1.tar.gz",
    "tatoeba_ara.tsv.bz2": "https://downloads.tatoeba.org/exports/per_language/ara/ara_sentences.tsv.bz2",
    "tatoeba_fra.tsv.bz2": "https://downloads.tatoeba.org/exports/per_language/fra/fra_sentences.tsv.bz2",
    "tatoeba_ary.tsv.bz2": "https://downloads.tatoeba.org/exports/per_language/ary/ary_sentences.tsv.bz2",
    "oldi_ary.jsonl": "https://huggingface.co/datasets/openlanguagedata/oldi_seed/resolve/main/seed/ary_Arab.jsonl",
    "oldi_fra.jsonl": "https://huggingface.co/datasets/openlanguagedata/oldi_seed/resolve/main/seed/fra_Latn.jsonl",
    "oldi_eng.jsonl": "https://huggingface.co/datasets/openlanguagedata/oldi_seed/resolve/main/seed/eng_Latn.jsonl",
}
MASSIVE = {"ARABE": "ar-SA", "FRANCAIS": "fr-FR", "ANGLAIS": "en-US"}


def telecharger():
    DOSSIER.mkdir(exist_ok=True)
    empreintes = {}
    for nom, url in FICHIERS.items():
        f = DOSSIER / nom
        if not f.exists():
            partiel = f.with_suffix(f.suffix + ".partiel")
            urllib.request.urlretrieve(url, partiel)
            partiel.rename(f)
        empreintes[nom] = hashlib.sha256(f.read_bytes()).hexdigest()
        print(f"{nom:22s} {f.stat().st_size / 1e6:6.1f} Mo  {empreintes[nom][:12]}")
    return empreintes


def doda():
    """[(darija en lettres latines, darija en lettres arabes, anglais)]"""
    with open(DOSSIER / "doda.csv", encoding="utf-8", newline="") as f:
        return [(r["darija"] or "", r["darija_ar"] or "", r["eng"] or "") for r in csv.DictReader(f)]


def massive(langue):
    # Lecture directe dans l'archive : rien n'est extrait sur le disque.
    with tarfile.open(DOSSIER / "massive.tar.gz") as t:
        m = next(m for m in t if m.name.endswith(f"/{MASSIVE[langue]}.jsonl") and "/._" not in m.name)
        return [json.loads(ligne)["utt"] for ligne in t.extractfile(m)]


def tatoeba(code):
    with bz2.open(DOSSIER / f"tatoeba_{code}.tsv.bz2", "rt", encoding="utf-8") as f:
        return [ligne.rstrip("\n").split("\t")[2] for ligne in f]


def oldi(code):
    with open(DOSSIER / f"oldi_{code}.jsonl", encoding="utf-8") as f:
        return [json.loads(ligne)["text"] for ligne in f]


if __name__ == "__main__":
    telecharger()
