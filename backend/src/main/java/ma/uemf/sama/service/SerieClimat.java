package ma.uemf.sama.service;

import ma.uemf.sama.domain.DonneeClimatique;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.function.Function;

/**
 * Séries journalières envoyées au service IA : une valeur par jour à partir de {@code debut}, sans trou.
 * Le service en a besoin pour le bilan hydrique (FAO-56) à la position exacte de la parcelle.
 * Une valeur null = donnée manquante, jamais 0.
 */
public record SerieClimat(LocalDate debut, Double[] pluie, Double[] tMin, Double[] tMax,
                          Double[] humidite, Double[] vent, Double[] rayonnement) {

    /** Les jours doivent être triés par date. Renvoie null s'il n'y a aucune donnée. */
    public static SerieClimat depuis(List<DonneeClimatique> jours) {
        if (jours.isEmpty()) {
            return null;
        }
        LocalDate debut = jours.get(0).getDate();
        int n = (int) ChronoUnit.DAYS.between(debut, jours.get(jours.size() - 1).getDate()) + 1;
        return new SerieClimat(debut,
                serie(jours, debut, n, DonneeClimatique::getPluie),
                serie(jours, debut, n, DonneeClimatique::getTMin),
                serie(jours, debut, n, DonneeClimatique::getTMax),
                serie(jours, debut, n, DonneeClimatique::getHumidite),
                serie(jours, debut, n, DonneeClimatique::getVent),
                serie(jours, debut, n, DonneeClimatique::getRayonnement));
    }

    private static Double[] serie(List<DonneeClimatique> jours, LocalDate debut, int n,
                                  Function<DonneeClimatique, Double> champ) {
        Double[] valeurs = new Double[n];
        for (DonneeClimatique j : jours) {
            valeurs[(int) ChronoUnit.DAYS.between(debut, j.getDate())] = champ.apply(j);
        }
        return valeurs;
    }
}
