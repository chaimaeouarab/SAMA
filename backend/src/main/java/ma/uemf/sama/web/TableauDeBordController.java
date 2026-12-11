package ma.uemf.sama.web;

import ma.uemf.sama.security.Courant;
import ma.uemf.sama.service.TableauDeBordService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class TableauDeBordController {

    private final TableauDeBordService tableau;

    public TableauDeBordController(TableauDeBordService tableau) {
        this.tableau = tableau;
    }

    @GetMapping("/api/v1/tableau-de-bord")
    public TableauDeBordService.TableauDeBord tableauDeBord() {
        return tableau.pour(Courant.agriculteurId());
    }
}
