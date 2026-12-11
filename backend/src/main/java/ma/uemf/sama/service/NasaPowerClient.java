package ma.uemf.sama.service;

import com.fasterxml.jackson.databind.JsonNode;
import ma.uemf.sama.config.SamaProperties;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Map;

/**
 * Appelle l'API NASA POWER (données journalières, communauté AG) pour un point.
 * Les coordonnées sont arrondies à 2 décimales (environ 1 km) avant l'envoi.
 */
@Component
public class NasaPowerClient {

    static final String PARAMETRES = "PRECTOTCORR,T2M_MAX,T2M_MIN,RH2M,WS2M,ALLSKY_SFC_SW_DWN";
    static final double VALEUR_MANQUANTE = -999.0;
    private static final DateTimeFormatter FORMAT = DateTimeFormatter.BASIC_ISO_DATE;

    /** Une journée de données NASA. Une valeur null = manquante. */
    public record Jour(LocalDate date, Double pluie, Double tMin, Double tMax, Double humidite,
                       Double vent, Double rayonnement) {
    }

    /** Réponse NASA : altitude de la maille (m, null si absente) et journées triées par date. */
    public record Releve(Double altitude, List<Jour> jours) {
    }

    private final RestClient client;
    private final String url;

    public NasaPowerClient(RestClient nasaRestClient, SamaProperties props) {
        this.client = nasaRestClient;
        this.url = props.nasa().url();
    }

    public Releve telecharger(double lat, double lon, LocalDate debut, LocalDate fin) {
        String adresse = url + "?parameters=" + PARAMETRES + "&community=AG"
                + "&longitude=" + arrondi(lon) + "&latitude=" + arrondi(lat)
                + "&start=" + debut.format(FORMAT) + "&end=" + fin.format(FORMAT) + "&format=JSON";
        JsonNode racine;
        try {
            racine = client.get().uri(adresse).retrieve().body(JsonNode.class);
        } catch (RestClientException e) {
            throw new NasaIndisponibleException("NASA POWER ne répond pas : " + e.getMessage(), e);
        }
        return new Releve(altitude(racine), lire(racine));
    }

    /** Transforme la réponse JSON de NASA en une liste de jours triée. Séparé pour être testé. */
    static List<Jour> lire(JsonNode racine) {
        JsonNode p = racine == null ? null : racine.path("properties").path("parameter");
        if (p == null || p.isMissingNode() || !p.has("PRECTOTCORR")) {
            throw new NasaIndisponibleException("Réponse NASA POWER inattendue", null);
        }
        List<Jour> jours = new ArrayList<>();
        Iterator<Map.Entry<String, JsonNode>> it = p.get("PRECTOTCORR").fields();
        while (it.hasNext()) {
            String cle = it.next().getKey();
            jours.add(new Jour(LocalDate.parse(cle, FORMAT),
                    valeur(p, "PRECTOTCORR", cle), valeur(p, "T2M_MIN", cle), valeur(p, "T2M_MAX", cle),
                    valeur(p, "RH2M", cle), valeur(p, "WS2M", cle), valeur(p, "ALLSKY_SFC_SW_DWN", cle)));
        }
        jours.sort((a, b) -> a.date().compareTo(b.date()));
        return jours;
    }

    /** NASA renvoie geometry.coordinates = [longitude, latitude, altitude]. */
    static Double altitude(JsonNode racine) {
        JsonNode z = racine.path("geometry").path("coordinates").path(2);
        return z.isNumber() && z.asDouble() > VALEUR_MANQUANTE ? z.asDouble() : null;
    }

    private static Double valeur(JsonNode p, String parametre, String cle) {
        JsonNode n = p.path(parametre).path(cle);
        if (!n.isNumber()) {
            return null;
        }
        double v = n.asDouble();
        return v <= VALEUR_MANQUANTE ? null : v;
    }

    static double arrondi(double x) {
        return Math.round(x * 100.0) / 100.0;
    }

    public static class NasaIndisponibleException extends RuntimeException {
        public NasaIndisponibleException(String message, Throwable cause) {
            super(message, cause);
        }
    }
}
