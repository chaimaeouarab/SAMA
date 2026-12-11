package ma.uemf.sama.service;

import ma.uemf.sama.domain.Agriculteur;
import ma.uemf.sama.dto.AuthDto;
import ma.uemf.sama.repository.AgriculteurRepository;
import ma.uemf.sama.repository.ParcelleRepository;
import ma.uemf.sama.security.JwtService;
import ma.uemf.sama.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Service 1 : inscription et connexion. */
@Service
public class AuthService {

    private final AgriculteurRepository agriculteurs;
    private final ParcelleRepository parcelles;
    private final PasswordEncoder encodeur;
    private final JwtService jwt;

    public AuthService(AgriculteurRepository agriculteurs, ParcelleRepository parcelles,
                       PasswordEncoder encodeur, JwtService jwt) {
        this.agriculteurs = agriculteurs;
        this.parcelles = parcelles;
        this.encodeur = encodeur;
        this.jwt = jwt;
    }

    @Transactional
    public AuthDto.Jeton inscrire(AuthDto.Inscription dto) {
        String telephone = normaliserTelephone(dto.telephone());
        if (agriculteurs.existsByTelephone(telephone)) {
            throw new ApiException(HttpStatus.CONFLICT, "Un compte existe déjà avec ce numéro de téléphone");
        }
        Agriculteur a = agriculteurs.save(new Agriculteur(dto.nom().trim(), telephone,
                encodeur.encode(dto.motDePasse()), dto.langue()));
        return new AuthDto.Jeton(jwt.generer(a.getId()), vue(a), false);
    }

    @Transactional(readOnly = true)
    public AuthDto.Jeton connecter(AuthDto.Connexion dto) {
        Agriculteur a = agriculteurs.findByTelephone(normaliserTelephone(dto.telephone()))
                .filter(x -> encodeur.matches(dto.motDePasse(), x.getMotDePasseHash()))
                // Même message dans les deux cas : on ne révèle pas si le numéro existe.
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Téléphone ou mot de passe incorrect"));
        boolean aUneParcelle = parcelles.findFirstByAgriculteurIdOrderByIdAsc(a.getId()).isPresent();
        return new AuthDto.Jeton(jwt.generer(a.getId()), vue(a), aUneParcelle);
    }

    @Transactional(readOnly = true)
    public AuthDto.AgriculteurVue moi(Long agriculteurId) {
        return vue(agriculteurs.findById(agriculteurId).orElseThrow(() -> ApiException.introuvable("Agriculteur")));
    }

    static AuthDto.AgriculteurVue vue(Agriculteur a) {
        return new AuthDto.AgriculteurVue(a.getId(), a.getNom(), a.getTelephone(), a.getLanguePreferee());
    }

    /** Supprime espaces et tirets pour que "06 12-34" et "061234" soient le même numéro. */
    static String normaliserTelephone(String t) {
        return t == null ? null : t.replaceAll("[\\s-]", "");
    }
}
