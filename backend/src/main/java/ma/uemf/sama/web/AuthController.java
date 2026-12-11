package ma.uemf.sama.web;

import jakarta.validation.Valid;
import ma.uemf.sama.dto.AuthDto;
import ma.uemf.sama.security.Courant;
import ma.uemf.sama.service.AuthService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService auth;

    public AuthController(AuthService auth) {
        this.auth = auth;
    }

    @PostMapping("/inscription")
    @ResponseStatus(HttpStatus.CREATED)
    public AuthDto.Jeton inscription(@Valid @RequestBody AuthDto.Inscription dto) {
        return auth.inscrire(dto);
    }

    @PostMapping("/connexion")
    public AuthDto.Jeton connexion(@Valid @RequestBody AuthDto.Connexion dto) {
        return auth.connecter(dto);
    }

    @GetMapping("/moi")
    public AuthDto.AgriculteurVue moi() {
        return auth.moi(Courant.agriculteurId());
    }
}
