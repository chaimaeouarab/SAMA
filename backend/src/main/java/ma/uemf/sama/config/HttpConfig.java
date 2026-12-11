package ma.uemf.sama.config;

import org.springframework.boot.web.client.ClientHttpRequestFactories;
import org.springframework.boot.web.client.ClientHttpRequestFactorySettings;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.client.RestClient;

import java.time.Duration;

/** Clients HTTP vers NASA POWER et vers le service IA, avec des délais adaptés. */
@Configuration
public class HttpConfig {

    @Bean
    RestClient nasaRestClient(SamaProperties props) {
        return RestClient.builder()
                .requestFactory(ClientHttpRequestFactories.get(ClientHttpRequestFactorySettings.DEFAULTS
                        .withConnectTimeout(Duration.ofSeconds(20))
                        .withReadTimeout(Duration.ofSeconds(props.nasa().timeoutSecondes()))))
                .build();
    }

    @Bean
    RestClient iaRestClient(SamaProperties props) {
        return RestClient.builder()
                .baseUrl(props.ia().url())
                .requestFactory(ClientHttpRequestFactories.get(ClientHttpRequestFactorySettings.DEFAULTS
                        .withConnectTimeout(Duration.ofSeconds(10))
                        .withReadTimeout(Duration.ofSeconds(props.ia().timeoutSecondes()))))
                .build();
    }
}
