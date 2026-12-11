package ma.uemf.sama.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import ma.uemf.sama.config.SamaProperties;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.Optional;

/** Création et vérification des jetons JWT. Le sujet du jeton est l'identifiant de l'agriculteur. */
@Service
public class JwtService {

    private final SecretKey cle;
    private final int dureeHeures;

    public JwtService(SamaProperties props) {
        String secret = props.jwt().secret();
        if (secret == null || secret.isBlank()) {
            throw new IllegalStateException("JWT_SECRET n'est pas défini : l'application refuse de démarrer. "
                    + "Générez une clé avec : openssl rand -base64 48");
        }
        byte[] octets = secret.getBytes(StandardCharsets.UTF_8);
        if (octets.length < 32) {
            throw new IllegalStateException("JWT_SECRET doit contenir au moins 32 caractères");
        }
        this.cle = Keys.hmacShaKeyFor(octets);
        this.dureeHeures = props.jwt().dureeHeures();
    }

    public String generer(Long agriculteurId) {
        Instant maintenant = Instant.now();
        return Jwts.builder()
                .subject(String.valueOf(agriculteurId))
                .issuedAt(Date.from(maintenant))
                .expiration(Date.from(maintenant.plus(dureeHeures, ChronoUnit.HOURS)))
                .signWith(cle)
                .compact();
    }

    /** Renvoie l'identifiant de l'agriculteur si le jeton est valide et non expiré. */
    public Optional<Long> verifier(String jeton) {
        try {
            Claims claims = Jwts.parser().verifyWith(cle).build().parseSignedClaims(jeton).getPayload();
            return Optional.of(Long.parseLong(claims.getSubject()));
        } catch (JwtException | IllegalArgumentException e) {
            return Optional.empty();
        }
    }
}
