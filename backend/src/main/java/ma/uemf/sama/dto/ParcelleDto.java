package ma.uemf.sama.dto;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

public final class ParcelleDto {

    private ParcelleDto() {
    }

    public record Creation(
            @Size(max = 100) String nom,
            @NotNull(message = "La latitude est obligatoire")
            @DecimalMin(value = "-90") @DecimalMax(value = "90") Double latitude,
            @NotNull(message = "La longitude est obligatoire")
            @DecimalMin(value = "-180") @DecimalMax(value = "180") Double longitude,
            @Positive(message = "La superficie doit être positive") Double superficie) {
    }

    public record Vue(Long id, String nom, double latitude, double longitude, Double superficie,
                      LocalDate donneesJusquAu, long joursDeDonnees) {
    }
}
