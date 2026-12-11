package ma.uemf.sama.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

/** Paramètres de l'application, lus depuis application.yml (préfixe "sama"). */
@ConfigurationProperties(prefix = "sama")
public record SamaProperties(Jwt jwt, Nasa nasa, Ia ia, Audio audio, Cors cors) {

    public record Jwt(String secret, int dureeHeures) {
    }

    public record Nasa(String url, int premiereAnnee, int timeoutSecondes) {
    }

    public record Ia(String url, int timeoutSecondes) {
    }

    public record Audio(String dossier) {
    }

    public record Cors(List<String> origines) {
    }
}
