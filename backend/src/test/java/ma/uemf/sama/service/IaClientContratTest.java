package ma.uemf.sama.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import ma.uemf.sama.config.HttpConfig;
import ma.uemf.sama.config.SamaProperties;
import ma.uemf.sama.domain.DonneeClimatique;
import ma.uemf.sama.domain.Langue;
import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.http.HttpMessageConvertersAutoConfiguration;
import org.springframework.boot.autoconfigure.jackson.JacksonAutoConfiguration;
import org.springframework.boot.autoconfigure.web.client.RestClientAutoConfiguration;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;

/** Vérifie le JSON réellement envoyé au service IA, avec un vrai échange HTTP (ml/app/contrat.py le lit). */
class IaClientContratTest {

    @Test
    void lesDatesSontEnIsoEtLesJoursManquantsRestentVides() throws Exception {
        AtomicReference<String> recu = new AtomicReference<>();
        HttpServer serveur = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
        serveur.createContext("/predire", e -> {
            recu.set(new String(e.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            byte[] r = """
                    {"reponse":"ok","recommandation":{"culture":"softwheat","dateSemis":"2026-11-15",
                     "besoinEau":400.1,"risques":null,"confiance":0.6,"saisonSuivante":true},
                     "suggestions":["Quand semer ?"]}""".getBytes(StandardCharsets.UTF_8);
            e.getResponseHeaders().add("Content-Type", "application/json");
            e.sendResponseHeaders(200, r.length);
            e.getResponseBody().write(r);
            e.close();
        });
        serveur.start();
        try {
            SamaProperties props = new SamaProperties(null, new SamaProperties.Nasa("http://inutile", 1984, 5),
                    new SamaProperties.Ia("http://localhost:" + serveur.getAddress().getPort(), 5), null, null);
            // Le 2 janvier manque dans la base : il doit arriver vide, pas à 0.
            SerieClimat climat = SerieClimat.depuis(List.of(
                    new DonneeClimatique(null, LocalDate.of(2026, 1, 1), 3.5, 5.0, 15.0, 70.0, 2.0, 10.0),
                    new DonneeClimatique(null, LocalDate.of(2026, 1, 3), 0.0, 6.0, 16.0, null, 2.5, 11.0)));

            new ApplicationContextRunner()
                    .withConfiguration(AutoConfigurations.of(JacksonAutoConfiguration.class,
                            HttpMessageConvertersAutoConfiguration.class, RestClientAutoConfiguration.class))
                    .withBean(SamaProperties.class, () -> props)
                    .withUserConfiguration(HttpConfig.class)
                    .run(ctx -> {
                        IaClient client = new IaClient(ctx.getBean("iaRestClient",
                                org.springframework.web.client.RestClient.class));
                        IaClient.Prediction p = client.predire(new IaClient.DemandePrediction("Quoi planter ?",
                                Langue.DARIJA, Map.of("donneesJusquAu", LocalDate.of(2026, 12, 8), "climat", climat)));
                        assertThat(p.recommandation().dateSemis()).isEqualTo(LocalDate.of(2026, 11, 15));
                        assertThat(p.recommandation().saisonSuivante()).isTrue();
                        assertThat(p.suggestions()).containsExactly("Quand semer ?");
                    });
        } finally {
            serveur.stop(0);
        }

        JsonNode c = new ObjectMapper().readTree(recu.get()).get("contexte");
        assertThat(c.get("donneesJusquAu").asText()).isEqualTo("2026-12-08");
        assertThat(c.get("climat").get("debut").asText()).isEqualTo("2026-01-01");
        assertThat(c.get("climat").get("pluie").toString()).isEqualTo("[3.5,null,0.0]");
        assertThat(c.get("climat").get("tMax").toString()).isEqualTo("[15.0,null,16.0]");
        assertThat(c.get("climat").get("humidite").toString()).isEqualTo("[70.0,null,null]");
    }
}
