package ma.uemf.sama.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.uemf.sama.domain.Culture;
import ma.uemf.sama.repository.CultureRepository;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.io.IOException;
import java.io.InputStream;
import java.util.List;

/** Au démarrage, ajoute les cultures du fichier cultures.json qui ne sont pas encore en base. */
@Component
public class CultureInitialisation implements ApplicationRunner {

    public record Ligne(String code, String nom, String categorie, Integer dureeCycle) {
    }

    private final CultureRepository cultures;
    private final ObjectMapper json;

    public CultureInitialisation(CultureRepository cultures, ObjectMapper json) {
        this.cultures = cultures;
        this.json = json;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) throws IOException {
        try (InputStream in = new ClassPathResource("cultures.json").getInputStream()) {
            List<Ligne> lignes = json.readValue(in, new TypeReference<>() {
            });
            for (Ligne l : lignes) {
                if (cultures.findByCode(l.code()).isEmpty()) {
                    // besoinEauMoyen reste vide : il sera calculé à partir de la FAO, jamais inventé.
                    cultures.save(new Culture(l.code(), l.nom(), l.categorie(), l.dureeCycle(), null));
                }
            }
        }
    }
}
