"""Compare des modèles de reconnaissance vocale sur de la darija jamais vue. Protocole fixé AVANT les résultats.

Les scores annoncés par les auteurs viennent de leurs propres données : on ne les croit pas sans vérifier. On mesure
tous les modèles sur le même corpus extérieur, la partie marocaine de Casablanca (UBC-NLP, CC BY-NC-ND 4.0,
évaluation seulement), qui n'est citée dans les données d'entraînement d'aucun candidat.
ATTENTION, découvert après la mesure : deux corpus d'entraînement du modèle medium contiennent Casablanca sans le dire.
Son score est annulé (rapport/voix_choix.md).

1. Choix : 60 extraits de 2 à 12 secondes du fichier « validation », tirés avec une graine fixe.
2. Mesures : WER (part de mots faux) et CER (part de lettres fausses), après la même normalisation que le détecteur
   de langue ; temps de calcul médian par extrait, sur ce PC, sans carte graphique ; mémoire utilisée.
3. Règle : le plus petit CER parmi les modèles qui répondent en 20 s au plus (temps médian). Le CER passe avant le WER
   car la darija n'a pas d'orthographe fixe : « لقمح » et « القمح » comptent comme un mot faux mais peu de lettres.
   Modifié avant de voir un taux d'erreur : la limite était « 2 fois la durée du son », sans intérêt pour des
   extraits de 4 s, car Whisper traite toujours une fenêtre de 30 s. Une seule tentative et 100 jetons au plus,
   pour tous les modèles : sinon quelques extraits tournent en boucle.
   Écarté avant mesure : amineouaki/whisper-small-darija-combined, dont le fichier publié est un Wav2Vec2.
4. Le fichier « test » de Casablanca reste fermé, pour une seule mesure du modèle retenu.

Casablanca vient de séries télévisées : ce n'est ni un champ, ni le vocabulaire agricole. Seuls de vrais
enregistrements d'agriculteurs diront si la reconnaissance suffit.

Usage (environnement voix) : python -m entrainement.tester_voix nom=dossier_du_modele [...]
"""
import io
import json
import os
import random
import statistics
import sys
import time
from pathlib import Path

import psutil
import pyarrow.parquet as pq
from faster_whisper import WhisperModel, decode_audio
from huggingface_hub import hf_hub_download

from app.langue import normaliser

RAPPORT = Path(__file__).resolve().parents[1] / "rapport" / "voix_choix.json"
N = 60


def distance(a, b):
    """Distance d'édition entre deux suites (mots ou lettres)."""
    ligne = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        prec, ligne[0] = ligne[0], i
        for j, y in enumerate(b, 1):
            prec, ligne[j] = ligne[j], min(ligne[j] + 1, ligne[j - 1] + 1, prec + (x != y))
    return ligne[-1]


def taux(paires):
    """(WER, CER) sur l'ensemble des extraits : les longs pèsent plus que les courts."""
    p = [(normaliser(v), normaliser(t)) for v, t in paires]
    return (sum(distance(v.split(), t.split()) for v, t in p) / sum(len(v.split()) for v, _ in p),
            sum(distance(v, t) for v, t in p) / sum(len(v) for v, _ in p))


def extraits(n=N, partie="validation"):
    f = hf_hub_download("UBC-NLP/Casablanca", f"Morocco/{partie}-00000-of-00002.parquet", repo_type="dataset")
    table = pq.ParquetFile(f)
    colonne = next(c for c in ("transcription", "text", "sentence") if c in table.schema_arrow.names)
    total = table.metadata.num_rows
    voulus, res, i = set(random.Random(42).sample(range(total), min(total, 6 * n))), [], 0
    for lot in table.iter_batches(batch_size=64, columns=["audio", colonne]):
        for r in lot.to_pylist():
            if i in voulus and normaliser(r[colonne] or ""):
                son = decode_audio(io.BytesIO(r["audio"]["bytes"]), sampling_rate=16000)
                if 2 <= len(son) / 16000 <= 12:
                    res.append((son, r[colonne]))
            i += 1
    # Tirage dans tout le fichier : les premières lignes peuvent venir du même épisode.
    random.Random(42).shuffle(res)
    return res[:n]


def mesurer(dossier, sons):
    moi = psutil.Process(os.getpid())
    avant = moi.memory_info().rss
    m = WhisperModel(dossier, device="cpu", compute_type="int8", cpu_threads=4)
    paires, temps = [], []
    for son, vrai in sons:
        debut = time.time()
        segments, _ = m.transcribe(son, language="ar", beam_size=1, condition_on_previous_text=False,
                                  temperature=0, max_new_tokens=100)
        paires.append((vrai, " ".join(s.text for s in segments)))
        temps.append(time.time() - debut)
    wer, cer = taux(paires)
    return {"wer": round(wer, 4), "cer": round(cer, 4), "secondes_par_extrait": round(statistics.median(temps), 1),
            "secondes_max": round(max(temps), 1),
            "memoire_mo": round((moi.memory_info().rss - avant) / 1e6)}, paires


def main():
    sons = extraits()
    print(f"{len(sons)} extraits, {sum(len(s) for s, _ in sons) / 16000:.0f} s de son", flush=True)
    res = {}
    for arg in sys.argv[1:]:
        nom, dossier = arg.split("=", 1)
        res[nom], paires = mesurer(dossier, sons)
        print(nom, res[nom], flush=True)
        for vrai, trouve in paires[:3]:
            print("   vrai  :", vrai, "\n   trouvé:", trouve, flush=True)
    rapides = [n for n in res if res[n]["secondes_par_extrait"] <= 20]
    choix = min(rapides, key=lambda n: res[n]["cer"]) if rapides else None
    print("Choix :", choix)
    RAPPORT.write_text(json.dumps({"corpus": "Casablanca, Maroc, validation", "extraits": len(sons), "modeles": res,
                                   "choix": choix}, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
