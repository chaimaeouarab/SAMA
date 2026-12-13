package ma.uemf.sama.config;

import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.io.ClassPathResource;
import org.springframework.mock.env.MockEnvironment;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class MotDePasseBaseTest {

    private static void demarrer(MockEnvironment env) {
        MotDePasseBase verification = new MotDePasseBase();
        verification.setEnvironment(env);
        verification.postProcessBeanFactory(null);
    }

    /** Lit le vrai application.yml, sans les variables d'environnement du PC. */
    private static MockEnvironment configuration() throws Exception {
        MockEnvironment env = new MockEnvironment();
        new YamlPropertySourceLoader().load("application", new ClassPathResource("application.yml"))
                .forEach(env.getPropertySources()::addLast);
        return env;
    }

    @Test
    void sansMotDePasseLApplicationRefuseDeDemarrer() throws Exception {
        MockEnvironment env = configuration();
        assertThatThrownBy(() -> demarrer(env))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("DB_PASSWORD n'est pas défini");
        env.setProperty("DB_PASSWORD", "  ");
        assertThatThrownBy(() -> demarrer(env)).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void avecUnMotDePasseLApplicationDemarre() throws Exception {
        MockEnvironment env = configuration();
        env.setProperty("DB_PASSWORD", "valeur-de-test");
        assertThatCode(() -> demarrer(env)).doesNotThrowAnyException();
    }
}
