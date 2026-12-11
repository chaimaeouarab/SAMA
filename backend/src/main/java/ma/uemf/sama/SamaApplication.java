package ma.uemf.sama;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Point d'entrée de l'API SAMA. */
@SpringBootApplication
@ConfigurationPropertiesScan
@EnableScheduling
public class SamaApplication {
    public static void main(String[] args) {
        SpringApplication.run(SamaApplication.class, args);
    }
}
