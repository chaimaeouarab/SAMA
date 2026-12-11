package ma.uemf.sama.web;

import ma.uemf.sama.repository.CultureRepository;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
public class CultureController {

    public record CultureVue(String code, String nom, String categorie, Integer dureeCycle) {
    }

    private final CultureRepository cultures;

    public CultureController(CultureRepository cultures) {
        this.cultures = cultures;
    }

    @GetMapping("/api/v1/cultures")
    @Transactional(readOnly = true)
    public List<CultureVue> lister() {
        return cultures.findAllByOrderByNomAsc().stream()
                .map(c -> new CultureVue(c.getCode(), c.getNom(), c.getCategorie(), c.getDureeCycle()))
                .toList();
    }
}
