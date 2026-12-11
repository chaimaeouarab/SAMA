package ma.uemf.sama.web;

import jakarta.validation.Valid;
import ma.uemf.sama.dto.QuestionDto;
import ma.uemf.sama.security.Courant;
import ma.uemf.sama.service.QuestionService;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;

@RestController
@RequestMapping("/api/v1/questions")
public class QuestionController {

    private final QuestionService questions;

    public QuestionController(QuestionService questions) {
        this.questions = questions;
    }

    /** Question écrite. */
    @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
    public QuestionDto.Reponse ecrite(@Valid @RequestBody QuestionDto.Ecrite dto) {
        return questions.poserEcrite(Courant.agriculteurId(), dto);
    }

    /** Question vocale : fichier audio enregistré par l'application. */
    @PostMapping(value = "/vocale", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public QuestionDto.Reponse vocale(@RequestPart("audio") MultipartFile audio,
                                      @RequestParam(value = "conversationId", required = false) Long conversationId)
            throws IOException {
        return questions.poserVocale(Courant.agriculteurId(), audio.getBytes(), audio.getOriginalFilename(),
                audio.getContentType(), conversationId);
    }
}
