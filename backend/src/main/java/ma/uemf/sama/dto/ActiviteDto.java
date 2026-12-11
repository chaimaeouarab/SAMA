package ma.uemf.sama.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PastOrPresent;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import ma.uemf.sama.domain.TypeActivite;

import java.time.LocalDate;

public final class ActiviteDto {

    private ActiviteDto() {
    }

    public record Creation(
            Long parcelleId,
            @NotNull(message = "Le type d'activité est obligatoire") TypeActivite type,
            @NotBlank(message = "La culture est obligatoire") String cultureCode,
            @NotNull(message = "La date est obligatoire")
            @PastOrPresent(message = "La date ne peut pas être dans le futur") LocalDate date,
            @PositiveOrZero(message = "La quantité doit être positive") Double quantite,
            @Size(max = 500, message = "La note ne doit pas dépasser 500 caractères") String note) {
    }

    public record Vue(Long id, Long parcelleId, TypeActivite type, String cultureCode, String cultureNom,
                      LocalDate date, Double quantite, String note) {
    }
}
