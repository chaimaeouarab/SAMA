package ma.uemf.sama.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import ma.uemf.sama.domain.Langue;

public final class AuthDto {

    private AuthDto() {
    }

    public record Inscription(
            @NotBlank(message = "Le nom est obligatoire")
            @Size(max = 100, message = "Le nom ne doit pas dépasser 100 caractères")
            String nom,
            @NotBlank(message = "Le téléphone est obligatoire")
            @Pattern(regexp = "^\\+?[0-9]{9,15}$", message = "Numéro de téléphone invalide")
            String telephone,
            @NotBlank(message = "Le mot de passe est obligatoire")
            @Size(min = 6, max = 100, message = "Le mot de passe doit contenir au moins 6 caractères")
            String motDePasse,
            Langue langue) {
    }

    public record Connexion(
            @NotBlank(message = "Le téléphone est obligatoire") String telephone,
            @NotBlank(message = "Le mot de passe est obligatoire") String motDePasse) {
    }

    public record Jeton(String jeton, AgriculteurVue agriculteur, boolean aUneParcelle) {
    }

    public record AgriculteurVue(Long id, String nom, String telephone, Langue langue) {
    }
}
