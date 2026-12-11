package ma.uemf.sama.web;

import org.springframework.http.HttpStatus;

/** Erreur métier transformée en réponse HTTP par GestionErreurs. */
public class ApiException extends RuntimeException {

    private final HttpStatus statut;

    public ApiException(HttpStatus statut, String message) {
        super(message);
        this.statut = statut;
    }

    public HttpStatus getStatut() {
        return statut;
    }

    public static ApiException introuvable(String quoi) {
        return new ApiException(HttpStatus.NOT_FOUND, quoi + " introuvable");
    }
}
