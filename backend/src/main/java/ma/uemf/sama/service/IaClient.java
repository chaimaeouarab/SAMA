package ma.uemf.sama.service;

import ma.uemf.sama.domain.Langue;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

/**
 * Client du service IA Python (dossier ml/). Contrat :
 * <ul>
 *   <li>POST /transcrire (multipart "audio") → {texte, langue}</li>
 *   <li>POST /detecter-langue {texte} → {langue} ; langue null = doute, ou lettres arabes</li>
 *   <li>POST /predire {question, langue, contexte} → {reponse, recommandation, suggestions}</li>
 *   <li>POST /synthese {texte, langue} → audio (audio/mpeg ou audio/wav)</li>
 * </ul>
 */
@Component
public class IaClient {

    public record Transcription(String texte, Langue langue) {
    }

    public record LangueDetectee(Langue langue) {
    }

    /** saisonSuivante : la date habituelle de cette saison est passée, le conseil vaut pour la prochaine. */
    public record RecommandationIa(String culture, LocalDate dateSemis, Double besoinEau,
                                   String risques, Double confiance, boolean saisonSuivante) {
    }

    /** suggestions : questions à proposer en boutons quand le modèle doute ou ne sait pas répondre ; sinon vide. */
    public record Prediction(String reponse, RecommandationIa recommandation, List<String> suggestions) {
        public Prediction {
            suggestions = suggestions == null ? List.of() : List.copyOf(suggestions);
        }
    }

    /** Ce que le modèle reçoit pour répondre : la question et tout le contexte de la parcelle. */
    public record DemandePrediction(String question, Langue langue, Map<String, Object> contexte) {
    }

    public record Audio(byte[] octets, String typeMime) {
    }

    private final RestClient client;

    public IaClient(RestClient iaRestClient) {
        this.client = iaRestClient;
    }

    public Transcription transcrire(byte[] audio, String nomFichier) {
        MultiValueMap<String, Object> corps = new LinkedMultiValueMap<>();
        corps.add("audio", new ByteArrayResource(audio) {
            @Override
            public String getFilename() {
                return nomFichier == null ? "question.webm" : nomFichier;
            }
        });
        return appel(() -> client.post().uri("/transcrire").contentType(MediaType.MULTIPART_FORM_DATA)
                .body(corps).retrieve().body(Transcription.class));
    }

    public Langue detecterLangue(String texte) {
        LangueDetectee r = appel(() -> client.post().uri("/detecter-langue").contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("texte", texte)).retrieve().body(LangueDetectee.class));
        return r == null ? null : r.langue();
    }

    public Prediction predire(DemandePrediction demande) {
        return appel(() -> client.post().uri("/predire").contentType(MediaType.APPLICATION_JSON)
                .body(demande).retrieve().body(Prediction.class));
    }

    public Audio synthese(String texte, Langue langue) {
        return appel(() -> client.post().uri("/synthese").contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("texte", texte, "langue", langue.name()))
                .exchange((req, res) -> {
                    if (!res.getStatusCode().is2xxSuccessful()) {
                        throw new IaIndisponibleException("Synthèse vocale refusée : " + res.getStatusCode(), null);
                    }
                    MediaType type = res.getHeaders().getContentType();
                    return new Audio(res.getBody().readAllBytes(),
                            type == null ? "audio/mpeg" : type.toString());
                }));
    }

    private static <T> T appel(java.util.function.Supplier<T> s) {
        try {
            return s.get();
        } catch (RestClientException e) {
            throw new IaIndisponibleException("Service IA indisponible : " + e.getMessage(), e);
        }
    }

    public static class IaIndisponibleException extends RuntimeException {
        public IaIndisponibleException(String message, Throwable cause) {
            super(message, cause);
        }
    }
}
