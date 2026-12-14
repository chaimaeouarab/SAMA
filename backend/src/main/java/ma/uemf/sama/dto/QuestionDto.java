package ma.uemf.sama.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import ma.uemf.sama.domain.Auteur;
import ma.uemf.sama.domain.Langue;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

public final class QuestionDto {

    private QuestionDto() {
    }

    public record Ecrite(
            @NotBlank(message = "La question est vide")
            @Size(max = 1000, message = "La question ne doit pas dépasser 1000 caractères") String texte,
            Long conversationId) {
    }

    public record RecommandationVue(String cultureConseillee, LocalDate dateSemis, Double besoinEau,
                                    String risques, Double confiance, boolean saisonSuivante) {
    }

    public record MessageVue(Long id, Long conversationId, Auteur auteur, String texte, Langue langue,
                             String audioUrl, Instant date, RecommandationVue recommandation) {
    }

    /**
     * Réponse complète : la question (transcrite si vocale) et la réponse de l'IA.
     * suggestions : questions à proposer en boutons, jamais enregistrées (absentes de l'historique).
     */
    public record Reponse(Long conversationId, Langue langue, MessageVue question, MessageVue reponse,
                          List<String> suggestions) {
    }
}
