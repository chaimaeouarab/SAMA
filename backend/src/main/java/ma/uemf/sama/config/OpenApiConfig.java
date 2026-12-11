package ma.uemf.sama.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Documentation Swagger, disponible sur /swagger-ui.html. */
@Configuration
public class OpenApiConfig {

    @Bean
    OpenAPI samaOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("API SAMA")
                        .version("1.0.0")
                        .description("Comptes, parcelles, données NASA POWER, questions au modèle d'IA, activités et historique."))
                .components(new Components().addSecuritySchemes("jwt",
                        new SecurityScheme().type(SecurityScheme.Type.HTTP).scheme("bearer").bearerFormat("JWT")))
                .addSecurityItem(new SecurityRequirement().addList("jwt"));
    }
}
