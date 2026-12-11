package ma.uemf.sama.security;

import ma.uemf.sama.config.SamaProperties;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MutablePropertySources;
import org.springframework.core.env.PropertySourcesPropertyResolver;
import org.springframework.core.io.ClassPathResource;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class JwtServiceTest {

    private static JwtService avecCle(String secret) {
        return new JwtService(new SamaProperties(new SamaProperties.Jwt(secret, 1), null, null, null, null));
    }

    @ParameterizedTest
    @NullSource
    @ValueSource(strings = {"", "   "})
    void sansCleLApplicationRefuseDeDemarrer(String secret) {
        assertThatThrownBy(() -> avecCle(secret))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("JWT_SECRET n'est pas défini");
    }

    @Test
    void uneCleTropCourteEstRefusee() {
        assertThatThrownBy(() -> avecCle("trop-courte"))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("32 caractères");
    }

    @Test
    void unJetonSigneAvecUneAutreCleEstRefuse() {
        JwtService service = avecCle("a".repeat(32));
        assertThat(service.verifier(service.generer(7L))).contains(7L);
        assertThat(service.verifier(avecCle("b".repeat(32)).generer(7L))).isEmpty();
    }

    /** Lit application.yml sans variables d'environnement : une clé par défaut ne doit jamais y revenir. */
    @Test
    void laConfigurationNeContientAucuneCleParDefaut() throws Exception {
        MutablePropertySources sources = new MutablePropertySources();
        new YamlPropertySourceLoader().load("application", new ClassPathResource("application.yml"))
                .forEach(sources::addLast);
        assertThat(new PropertySourcesPropertyResolver(sources).getProperty("sama.jwt.secret")).isEmpty();
    }
}
