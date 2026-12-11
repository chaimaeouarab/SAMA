package ma.uemf.sama.config;

import org.springframework.boot.web.client.ClientHttpRequestFactories;
import org.springframework.boot.web.client.ClientHttpRequestFactorySettings;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.client.RestClient;

import java.time.Duration;

/**
 * Clients HTTP vers NASA POWER et vers le service IA, avec des délais adaptés.
 * On part du constructeur fourni par Spring Boot : il écrit les dates en ISO ("2026-12-08").
 * RestClient.builder() les écrirait sous forme de tableau ([2026,12,8]), illisible pour le service IA.
 */
@Configuration
public class HttpConfig {

    @Bean
    RestClient nasaRestClient(RestClient.Builder constructeur, SamaProperties props) {
        return constructeur
                .requestFactory(ClientHttpRequestFactories.get(ClientHttpRequestFactorySettings.DEFAULTS
                        .withConnectTimeout(Duration.ofSeconds(20))
                        .withReadTimeout(Duration.ofSeconds(props.nasa().timeoutSecondes()))))
                .build();
    }

    @Bean
    RestClient iaRestClient(RestClient.Builder constructeur, SamaProperties props) {
        return constructeur
                .baseUrl(props.ia().url())
                .requestFactory(ClientHttpRequestFactories.get(ClientHttpRequestFactorySettings.DEFAULTS
                        .withConnectTimeout(Duration.ofSeconds(10))
                        .withReadTimeout(Duration.ofSeconds(props.ia().timeoutSecondes()))))
                .build();
    }
}
