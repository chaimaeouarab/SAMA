package ma.uemf.sama.service;

import ma.uemf.sama.domain.DonneeClimatique;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/**
 * Calculs climatiques simples sur les données journalières d'une parcelle.
 * Une saison agricole va du 1er octobre au 31 mai (8 mois de pluie utile).
 * Les jours manquants (null) ne sont jamais comptés comme 0 dans les moyennes de température.
 */
public final class ClimatCalcul {

    private ClimatCalcul() {
    }

    /** Une saison : année de début (octobre), pluie totale, pluie par mois (oct → mai) et températures moyennes. */
    public record Saison(int anneeDebut, double pluie, double[] pluieParMois, Double tMaxMoyenne,
                         Double tMinMoyenne, int joursManquants, boolean complete) {
    }

    /** Situation de la saison en cours comparée à la normale des saisons passées, à la même date. */
    public record SaisonEnCours(int anneeDebut, LocalDate jusquAu, int jours, double pluieCumulee,
                                Double normale, Double ecartPourcent) {
    }

    public static LocalDate debutSaison(int anneeDebut) {
        return LocalDate.of(anneeDebut, 10, 1);
    }

    public static LocalDate finSaison(int anneeDebut) {
        return LocalDate.of(anneeDebut + 1, 5, 31);
    }

    /** Année de début de la saison qui contient la date (ex. 15 janvier 2026 → saison 2025). */
    public static int anneeSaison(LocalDate d) {
        return d.getMonthValue() >= 10 ? d.getYear() : d.getYear() - 1;
    }

    /** Regroupe les jours par saison (1er octobre → 31 mai). Les jours de juin à septembre sont ignorés. */
    public static List<Saison> saisons(Collection<DonneeClimatique> jours, LocalDate derniereDate) {
        Map<Integer, List<DonneeClimatique>> parSaison = new TreeMap<>();
        for (DonneeClimatique j : jours) {
            int m = j.getDate().getMonthValue();
            if (m >= 6 && m <= 9) {
                continue;
            }
            parSaison.computeIfAbsent(anneeSaison(j.getDate()), k -> new ArrayList<>()).add(j);
        }
        List<Saison> resultat = new ArrayList<>();
        for (var e : parSaison.entrySet()) {
            int annee = e.getKey();
            double total = 0;
            double[] parMois = new double[8];
            double sommeTMax = 0;
            double sommeTMin = 0;
            int nTMax = 0;
            int nTMin = 0;
            int manquants = 0;
            for (DonneeClimatique j : e.getValue()) {
                if (j.getPluie() == null) {
                    manquants++;
                } else {
                    total += j.getPluie();
                    parMois[indexMois(j.getDate())] += j.getPluie();
                }
                if (j.getTMax() != null) {
                    sommeTMax += j.getTMax();
                    nTMax++;
                }
                if (j.getTMin() != null) {
                    sommeTMin += j.getTMin();
                    nTMin++;
                }
            }
            boolean complete = derniereDate != null && !derniereDate.isBefore(finSaison(annee))
                    && !e.getValue().get(0).getDate().isAfter(debutSaison(annee));
            resultat.add(new Saison(annee, arrondi1(total), arrondirTout(parMois),
                    nTMax == 0 ? null : arrondi1(sommeTMax / nTMax),
                    nTMin == 0 ? null : arrondi1(sommeTMin / nTMin), manquants, complete));
        }
        return resultat;
    }

    /**
     * Compare la pluie tombée depuis le 1er octobre avec la moyenne des saisons complètes
     * sur la même période (même nombre de jours depuis le 1er octobre).
     */
    public static SaisonEnCours saisonEnCours(Collection<DonneeClimatique> jours, LocalDate derniereDate) {
        if (derniereDate == null) {
            return null;
        }
        int annee = anneeSaison(derniereDate);
        LocalDate debut = debutSaison(annee);
        LocalDate fin = derniereDate.isAfter(finSaison(annee)) ? finSaison(annee) : derniereDate;
        long nbJours = ChronoUnit.DAYS.between(debut, fin) + 1;

        double cumul = 0;
        Map<Integer, Double> cumulsPasses = new TreeMap<>();
        for (DonneeClimatique j : jours) {
            if (j.getPluie() == null) {
                continue;
            }
            int a = anneeSaison(j.getDate());
            long rang = ChronoUnit.DAYS.between(debutSaison(a), j.getDate());
            if (rang < 0 || rang >= nbJours) {
                continue;
            }
            if (a == annee) {
                cumul += j.getPluie();
            } else if (a < annee) {
                cumulsPasses.merge(a, j.getPluie(), Double::sum);
            }
        }
        Double normale = cumulsPasses.isEmpty() ? null
                : arrondi1(cumulsPasses.values().stream().mapToDouble(Double::doubleValue).average().orElse(0));
        Double ecart = (normale == null || normale == 0) ? null : arrondi1((cumul - normale) / normale * 100.0);
        return new SaisonEnCours(annee, fin, (int) nbJours, arrondi1(cumul), normale, ecart);
    }

    /** Pluie moyenne d'une saison complète. */
    public static Double pluieMoyenne(List<Saison> saisons) {
        return saisons.stream().filter(Saison::complete).mapToDouble(Saison::pluie).average()
                .stream().boxed().map(ClimatCalcul::arrondi1).findFirst().orElse(null);
    }

    /** octobre=0, novembre=1, ..., mai=7. */
    static int indexMois(LocalDate d) {
        int m = d.getMonthValue();
        return m >= 10 ? m - 10 : m + 2;
    }

    static double arrondi1(double x) {
        return Math.round(x * 10.0) / 10.0;
    }

    private static double[] arrondirTout(double[] t) {
        double[] r = new double[t.length];
        for (int i = 0; i < t.length; i++) {
            r[i] = arrondi1(t[i]);
        }
        return r;
    }

    /** Nombre de jours entre deux dates, utile pour les tests. */
    static long jours(LocalDate a, LocalDate b) {
        return ChronoUnit.DAYS.between(a, b);
    }
}
