package ma.uemf.sama.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;

/** Horloge injectable : les tests peuvent fixer la date du jour. */
@Configuration
public class HorlogeConfig {

    @Bean
    Clock horloge() {
        return Clock.systemDefaultZone();
    }
}
