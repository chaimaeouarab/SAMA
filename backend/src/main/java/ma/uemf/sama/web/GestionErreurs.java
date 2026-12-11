package ma.uemf.sama.web;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

/** Toutes les erreurs de l'API ont le même format JSON : timestamp, status, erreur, details. */
@RestControllerAdvice
public class GestionErreurs {

    public record Erreur(Instant timestamp, int status, String erreur, Map<String, String> details) {
    }

    @ExceptionHandler(ApiException.class)
    ResponseEntity<Erreur> metier(ApiException e) {
        return reponse(e.getStatut(), e.getMessage(), Map.of());
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    ResponseEntity<Erreur> validation(MethodArgumentNotValidException e) {
        Map<String, String> details = new LinkedHashMap<>();
        for (FieldError f : e.getBindingResult().getFieldErrors()) {
            details.putIfAbsent(f.getField(), f.getDefaultMessage());
        }
        return reponse(HttpStatus.BAD_REQUEST, "Données invalides", details);
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    ResponseEntity<Erreur> illisible(HttpMessageNotReadableException e) {
        return reponse(HttpStatus.BAD_REQUEST, "Requête illisible : vérifiez le format JSON", Map.of());
    }

    private ResponseEntity<Erreur> reponse(HttpStatus statut, String message, Map<String, String> details) {
        return ResponseEntity.status(statut).body(new Erreur(Instant.now(), statut.value(), message, details));
    }
}
