package ma.uemf.sama.web;

import ma.uemf.sama.dto.QuestionDto;
import ma.uemf.sama.security.Courant;
import ma.uemf.sama.service.HistoriqueService;
import org.springframework.data.domain.Page;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class HistoriqueController {

    private final HistoriqueService historique;

    public HistoriqueController(HistoriqueService historique) {
        this.historique = historique;
    }

    /** Questions et réponses, des plus récentes aux plus anciennes. Les activités sont sur /activites. */
    @GetMapping("/historique")
    public Page<QuestionDto.MessageVue> messages(@RequestParam(defaultValue = "0") int page,
                                                 @RequestParam(defaultValue = "20") int taille) {
        return historique.messages(Courant.agriculteurId(), page, taille);
    }

    @GetMapping("/messages/{id}/audio")
    public ResponseEntity<byte[]> audio(@PathVariable Long id) {
        HistoriqueService.FichierAudio f = historique.audio(Courant.agriculteurId(), id);
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(f.typeMime())).body(f.octets());
    }
}
