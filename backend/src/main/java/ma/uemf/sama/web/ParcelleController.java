package ma.uemf.sama.web;

import jakarta.validation.Valid;
import ma.uemf.sama.dto.ParcelleDto;
import ma.uemf.sama.security.Courant;
import ma.uemf.sama.service.ParcelleService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/v1/parcelles")
public class ParcelleController {

    private final ParcelleService parcelles;

    public ParcelleController(ParcelleService parcelles) {
        this.parcelles = parcelles;
    }

    /** Première utilisation : la position GPS de la parcelle. Charge aussi les données NASA. */
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ParcelleDto.Vue creer(@Valid @RequestBody ParcelleDto.Creation dto) {
        return parcelles.creer(Courant.agriculteurId(), dto);
    }

    @GetMapping
    public List<ParcelleDto.Vue> lister() {
        return parcelles.lister(Courant.agriculteurId());
    }
}
