package ma.uemf.sama.security;

import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

/** Donne l'identifiant de l'agriculteur connecté (mis par JwtFilter). */
public final class Courant {

    private Courant() {
    }

    public static Long agriculteurId() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof Long id)) {
            throw new IllegalStateException("Aucun agriculteur connecté");
        }
        return id;
    }
}
