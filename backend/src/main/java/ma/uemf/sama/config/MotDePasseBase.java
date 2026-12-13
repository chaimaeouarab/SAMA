package ma.uemf.sama.config;

import org.springframework.beans.factory.config.BeanFactoryPostProcessor;
import org.springframework.beans.factory.config.ConfigurableListableBeanFactory;
import org.springframework.context.EnvironmentAware;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/** Vérifié avant toute connexion : sinon PostgreSQL donnerait une erreur peu claire, ou accepterait un accès sans mot de passe. */
@Component
public class MotDePasseBase implements BeanFactoryPostProcessor, EnvironmentAware {

    private Environment environnement;

    @Override
    public void setEnvironment(Environment environnement) {
        this.environnement = environnement;
    }

    @Override
    public void postProcessBeanFactory(ConfigurableListableBeanFactory fabrique) {
        if (!StringUtils.hasText(environnement.getProperty("spring.datasource.password"))) {
            throw new IllegalStateException("DB_PASSWORD n'est pas défini : l'application refuse de démarrer.");
        }
    }
}
