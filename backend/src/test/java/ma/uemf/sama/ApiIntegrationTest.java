package ma.uemf.sama;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import ma.uemf.sama.domain.Langue;
import ma.uemf.sama.service.IaClient;
import ma.uemf.sama.service.NasaPowerClient;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * Parcours complet de l'API avec une base H2 en mémoire.
 * NASA POWER et le service IA sont simulés : les tests ne dépendent pas d'Internet.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
class ApiIntegrationTest {

    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper json;

    @MockBean
    NasaPowerClient nasa;
    @MockBean
    IaClient ia;

    @BeforeEach
    void simulations() {
        // NASA : 2 mm de pluie par jour sur toute la période demandée, sauf les 3 derniers jours (-999, pas encore publiés).
        when(nasa.telecharger(anyDouble(), anyDouble(), any(), any())).thenAnswer(inv -> {
            LocalDate debut = inv.getArgument(2);
            LocalDate fin = inv.getArgument(3);
            List<NasaPowerClient.Jour> jours = new ArrayList<>();
            for (LocalDate d = debut; !d.isAfter(fin); d = d.plusDays(1)) {
                boolean recent = d.isAfter(fin.minusDays(3));
                jours.add(new NasaPowerClient.Jour(d, recent ? null : 2.0, 8.0, 20.0, 60.0, 2.0, 15.0));
            }
            return new NasaPowerClient.Releve(1377.0, jours);
        });
        when(ia.detecterLangue(anyString())).thenReturn(Langue.FRANCAIS);
        when(ia.transcrire(any(), any())).thenReturn(new IaClient.Transcription("wach nzra3 l9am7 had l3am?", Langue.DARIJA));
        when(ia.predire(any())).thenAnswer(inv -> {
            IaClient.DemandePrediction d = inv.getArgument(0);
            return new IaClient.Prediction("Réponse en " + d.langue() + " : semez du blé avant le 15 novembre.",
                    new IaClient.RecommandationIa("softwheat", LocalDate.of(2026, 11, 15), 450.0, "Sécheresse en mars", 0.8, true), null);
        });
        when(ia.synthese(anyString(), any())).thenReturn(new IaClient.Audio(new byte[]{1, 2, 3}, "audio/mpeg"));
    }

    private String inscrire() throws Exception {
        String tel = "06" + String.format("%08d", Math.abs(UUID.randomUUID().hashCode()) % 100_000_000);
        String corps = """
                {"nom":"Ahmed","telephone":"%s","motDePasse":"secret123","langue":"DARIJA"}""".formatted(tel);
        String r = mvc.perform(post("/api/v1/auth/inscription").contentType(MediaType.APPLICATION_JSON).content(corps))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.jeton").isNotEmpty())
                .andExpect(jsonPath("$.aUneParcelle").value(false))
                .andReturn().getResponse().getContentAsString();
        return json.readTree(r).get("jeton").asText();
    }

    private void creerParcelle(String jeton) throws Exception {
        mvc.perform(post("/api/v1/parcelles").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"latitude\":33.72,\"longitude\":-5.30}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.joursDeDonnees").isNumber());
    }

    @Test
    void sansJetonLAccesEstRefuse() throws Exception {
        mvc.perform(get("/api/v1/tableau-de-bord")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/auth/moi").header("Authorization", "Bearer faux")).andExpect(status().isUnauthorized());
    }

    @Test
    void inscriptionInvalideRenvoieDesMessagesClairs() throws Exception {
        mvc.perform(post("/api/v1/auth/inscription").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"nom\":\"\",\"telephone\":\"abc\",\"motDePasse\":\"1\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.erreur").value("Données invalides"))
                .andExpect(jsonPath("$.details.telephone").value("Numéro de téléphone invalide"));
    }

    @Test
    void inscriptionPuisConnexion() throws Exception {
        String corps = """
                {"nom":"Fatima","telephone":"0611223344","motDePasse":"motdepasse","langue":"FRANCAIS"}""";
        mvc.perform(post("/api/v1/auth/inscription").contentType(MediaType.APPLICATION_JSON).content(corps))
                .andExpect(status().isCreated());
        // Même numéro : refusé.
        mvc.perform(post("/api/v1/auth/inscription").contentType(MediaType.APPLICATION_JSON).content(corps))
                .andExpect(status().isConflict());
        // Bon mot de passe (avec espaces dans le numéro).
        mvc.perform(post("/api/v1/auth/connexion").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"telephone\":\"06 11 22 33 44\",\"motDePasse\":\"motdepasse\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.agriculteur.nom").value("Fatima"));
        // Mauvais mot de passe.
        mvc.perform(post("/api/v1/auth/connexion").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"telephone\":\"0611223344\",\"motDePasse\":\"faux\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void sansParcelleOnDemandeDActiverLaLocalisation() throws Exception {
        String jeton = inscrire();
        mvc.perform(get("/api/v1/tableau-de-bord").header("Authorization", "Bearer " + jeton))
                .andExpect(status().isConflict());
    }

    @Test
    void parcoursCompletQuestionTableauDeBordHistorique() throws Exception {
        String jeton = inscrire();
        creerParcelle(jeton);

        // Tableau de bord : 40 saisons complètes ou plus, à 2 mm/jour.
        mvc.perform(get("/api/v1/tableau-de-bord").header("Authorization", "Bearer " + jeton))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.climat.premiereSaison").value(1984))
                .andExpect(jsonPath("$.climat.nombreSaisons").value(org.hamcrest.Matchers.greaterThanOrEqualTo(40)))
                .andExpect(jsonPath("$.saisonEnCours").exists());

        // Question écrite.
        String r = mvc.perform(post("/api/v1/questions").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"texte\":\"Est-ce que je plante du blé cette année ?\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.langue").value("FRANCAIS"))
                .andExpect(jsonPath("$.reponse.auteur").value("IA"))
                .andExpect(jsonPath("$.reponse.recommandation.cultureConseillee").value("softwheat"))
                .andExpect(jsonPath("$.reponse.recommandation.saisonSuivante").value(true))
                .andExpect(jsonPath("$.reponse.audioUrl").isNotEmpty())
                .andReturn().getResponse().getContentAsString();
        JsonNode rep = json.readTree(r);
        long conversationId = rep.get("conversationId").asLong();

        // Question vocale dans la même conversation : la langue détectée (darija) est utilisée pour la réponse.
        MockMultipartFile audio = new MockMultipartFile("audio", "q.webm", "audio/webm", new byte[]{9, 9, 9});
        mvc.perform(multipart("/api/v1/questions/vocale").file(audio)
                        .param("conversationId", String.valueOf(conversationId))
                        .header("Authorization", "Bearer " + jeton))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.conversationId").value(conversationId))
                .andExpect(jsonPath("$.langue").value("DARIJA"))
                .andExpect(jsonPath("$.question.texte").value("wach nzra3 l9am7 had l3am?"))
                .andExpect(jsonPath("$.reponse.texte").value(org.hamcrest.Matchers.startsWith("Réponse en DARIJA")));

        // Historique : 4 messages ; l'audio de la dernière réponse se réécoute.
        String h = mvc.perform(get("/api/v1/historique").header("Authorization", "Bearer " + jeton))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(4))
                .andReturn().getResponse().getContentAsString();
        String audioUrl = json.readTree(h).get("content").get(0).get("audioUrl").asText();
        mvc.perform(get(audioUrl).header("Authorization", "Bearer " + jeton))
                .andExpect(status().isOk())
                .andExpect(content().contentType("audio/mpeg"));

        // Un autre agriculteur ne peut pas écouter cet audio.
        String autre = inscrire();
        mvc.perform(get(audioUrl).header("Authorization", "Bearer " + autre)).andExpect(status().isNotFound());
    }

    @Test
    void siLaLangueEstDouteuseOnPrendLaLanguePreferee() throws Exception {
        when(ia.detecterLangue(anyString())).thenReturn(null);
        String jeton = inscrire();
        creerParcelle(jeton);
        mvc.perform(post("/api/v1/questions").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"texte\":\"ok ?\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reponse.texte").value(org.hamcrest.Matchers.startsWith("Réponse en DARIJA")));
    }

    @Test
    void lesSuggestionsArriventAvecLaReponseMaisPasDansLHistorique() throws Exception {
        String jeton = inscrire();
        creerParcelle(jeton);
        org.mockito.Mockito.doReturn(new IaClient.Prediction("Je n'ai pas compris.", null, List.of("Quand semer ?", "Quoi planter ?")))
                .when(ia).predire(any());
        mvc.perform(post("/api/v1/questions").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"texte\":\"euh\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.suggestions[0]").value("Quand semer ?"))
                .andExpect(jsonPath("$.suggestions.length()").value(2))
                .andExpect(jsonPath("$.reponse.recommandation").doesNotExist());
        String h = mvc.perform(get("/api/v1/historique").header("Authorization", "Bearer " + jeton))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        org.assertj.core.api.Assertions.assertThat(h).contains("pas compris").doesNotContain("Quand semer ?");
    }

    @Test
    void siLIaEstIndisponibleOnRenvoie503() throws Exception {
        String jeton = inscrire();
        creerParcelle(jeton);
        // doThrow, et non when(...) : when(...) exécuterait la simulation déjà posée, avec un argument null.
        doThrow(new IaClient.IaIndisponibleException("panne", null)).when(ia).predire(any());
        mvc.perform(post("/api/v1/questions").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"texte\":\"Quoi planter ?\"}"))
                .andExpect(status().isServiceUnavailable());
    }

    @Test
    void siLaVoixEchoueLaReponseEcriteResteDisponible() throws Exception {
        String jeton = inscrire();
        creerParcelle(jeton);
        when(ia.synthese(anyString(), any())).thenThrow(new IaClient.IaIndisponibleException("tts en panne", null));
        mvc.perform(post("/api/v1/questions").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"texte\":\"Quoi planter ?\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reponse.texte").isNotEmpty())
                .andExpect(jsonPath("$.reponse.audioUrl").doesNotExist());
    }

    @Test
    void activites() throws Exception {
        String jeton = inscrire();
        creerParcelle(jeton);
        // Date future : refusée.
        mvc.perform(post("/api/v1/activites").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"SEMIS\",\"cultureCode\":\"softwheat\",\"date\":\"%s\"}"
                                .formatted(LocalDate.now().plusDays(5))))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.details.date").exists());
        // Culture inconnue : refusée.
        mvc.perform(post("/api/v1/activites").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"SEMIS\",\"cultureCode\":\"banane\",\"date\":\"2025-11-15\"}"))
                .andExpect(status().isBadRequest());
        // Valide.
        mvc.perform(post("/api/v1/activites").header("Authorization", "Bearer " + jeton)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\":\"SEMIS\",\"cultureCode\":\"softwheat\",\"date\":\"2025-11-15\",\"quantite\":180}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.cultureNom").value("Blé tendre"));
        mvc.perform(get("/api/v1/tableau-de-bord").header("Authorization", "Bearer " + jeton))
                .andExpect(jsonPath("$.activitesRecentes[0].type").value("SEMIS"));
    }
}
