package ma.uemf.sama.web;

import jakarta.validation.Valid;
import ma.uemf.sama.dto.ActiviteDto;
import ma.uemf.sama.security.Courant;
import ma.uemf.sama.service.ActiviteService;
import org.springframework.data.domain.Page;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/activites")
public class ActiviteController {

    private final ActiviteService activites;

    public ActiviteController(ActiviteService activites) {
        this.activites = activites;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ActiviteDto.Vue creer(@Valid @RequestBody ActiviteDto.Creation dto) {
        return activites.creer(Courant.agriculteurId(), dto);
    }

    @GetMapping
    public Page<ActiviteDto.Vue> lister(@RequestParam(defaultValue = "0") int page,
                                       @RequestParam(defaultValue = "20") int taille) {
        return activites.lister(Courant.agriculteurId(), page, taille);
    }
}
