package ma.uemf.sama.service;

import ma.uemf.sama.domain.*;
import ma.uemf.sama.dto.QuestionDto;
import ma.uemf.sama.repository.*;
import ma.uemf.sama.web.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Service 3 : l'agriculteur pose une question (écrite ou vocale) et le modèle d'IA répond
 * directement, à l'écrit et à voix haute, dans la langue de la question.
 */
@Service
public class QuestionService {

    private static final Logger LOG = LoggerFactory.getLogger(QuestionService.class);
    /** Nombre de messages précédents envoyés au modèle pour garder le fil de la conversation. */
    private static final int MESSAGES_CONTEXTE = 6;

    private final AgriculteurRepository agriculteurs;
    private final ConversationRepository conversations;
    private final MessageRepository messages;
    private final DonneeClimatiqueRepository donnees;
    private final ActiviteRepository activites;
    private final ParcelleService parcelleService;
    private final IaClient ia;
    private final AudioStockage audio;

    public QuestionService(AgriculteurRepository agriculteurs, ConversationRepository conversations,
                           MessageRepository messages, DonneeClimatiqueRepository donnees, ActiviteRepository activites,
                           ParcelleService parcelleService, IaClient ia, AudioStockage audio) {
        this.agriculteurs = agriculteurs;
        this.conversations = conversations;
        this.messages = messages;
        this.donnees = donnees;
        this.activites = activites;
        this.parcelleService = parcelleService;
        this.ia = ia;
        this.audio = audio;
    }

    @Transactional
    public QuestionDto.Reponse poserEcrite(Long agriculteurId, QuestionDto.Ecrite dto) {
        Langue langue = iaOu503(() -> ia.detecterLangue(dto.texte()));
        return repondre(agriculteurId, dto.conversationId(), dto.texte().trim(), langue, null);
    }

    @Transactional
    public QuestionDto.Reponse poserVocale(Long agriculteurId, byte[] octets, String nomFichier,
                                           String typeMime, Long conversationId) {
        if (octets == null || octets.length == 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Le message vocal est vide");
        }
        IaClient.Transcription t = iaOu503(() -> ia.transcrire(octets, nomFichier));
        if (t == null || t.texte() == null || t.texte().isBlank()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                    "Je n'ai pas compris le message vocal. Parlez plus près du téléphone ou écrivez votre question.");
        }
        // On garde l'enregistrement de la question pour pouvoir le réécouter dans l'historique.
        String fichierQuestion = audio.enregistrer(octets, typeMime);
        return repondre(agriculteurId, conversationId, t.texte().trim(), t.langue(), fichierQuestion);
    }

    private QuestionDto.Reponse repondre(Long agriculteurId, Long conversationId, String texte,
                                         Langue langueDetectee, String fichierQuestion) {
        Agriculteur agri = agriculteurs.findById(agriculteurId)
                .orElseThrow(() -> ApiException.introuvable("Agriculteur"));
        Parcelle parcelle = parcelleService.parcelleDe(agriculteurId, null);
        Langue langue = langueDeReponse(texte, langueDetectee, agri.getLanguePreferee());

        Conversation conv = conversationId == null
                ? conversations.save(new Conversation(agri, langue))
                : conversations.findByIdAndAgriculteurId(conversationId, agriculteurId)
                        .orElseThrow(() -> ApiException.introuvable("Conversation"));
        conv.setLangue(langue);

        Map<String, Object> contexte = contexte(parcelle, conv);

        Message question = new Message(Auteur.AGRICULTEUR, texte, langue);
        question.setAudioFichier(fichierQuestion);
        conv.ajouterMessage(question);
        messages.save(question);

        IaClient.Prediction p = iaOu503(() -> ia.predire(new IaClient.DemandePrediction(texte, langue, contexte)));
        if (p == null || p.reponse() == null || p.reponse().isBlank()) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "Le modèle n'a pas pu répondre. Réessayez.");
        }

        Message reponse = new Message(Auteur.IA, p.reponse(), langue);
        if (p.recommandation() != null) {
            IaClient.RecommandationIa r = p.recommandation();
            reponse.setRecommandation(new Recommandation(parcelle, r.culture(), r.dateSemis(),
                    r.besoinEau(), r.risques(), r.confiance(), r.saisonSuivante()));
        }
        reponse.setAudioFichier(syntheseOuRien(p.reponse(), langue));
        conv.ajouterMessage(reponse);
        messages.save(reponse);

        return new QuestionDto.Reponse(conv.getId(), langue, Vues.message(question), Vues.message(reponse),
                p.suggestions());
    }

    /**
     * Le modèle ne sépare pas la darija et l'arabe standard de façon fiable en lettres arabes : il renvoie null.
     * On prend alors la langue du compte, ou la darija si le compte est en français ou en anglais.
     */
    static Langue langueDeReponse(String texte, Langue detectee, Langue preferee) {
        if (detectee != null) {
            return detectee;
        }
        boolean lettresArabes = texte.chars().anyMatch(c -> c >= 0x0600 && c <= 0x06FF);
        return lettresArabes && preferee != Langue.DARIJA && preferee != Langue.ARABE ? Langue.DARIJA : preferee;
    }

    /** Si la voix échoue, la réponse écrite reste disponible : l'application ne reste jamais muette sans texte. */
    private String syntheseOuRien(String texte, Langue langue) {
        try {
            IaClient.Audio a = ia.synthese(texte, langue);
            return a == null || a.octets().length == 0 ? null : audio.enregistrer(a.octets(), a.typeMime());
        } catch (RuntimeException e) {
            LOG.warn("Synthèse vocale indisponible, réponse en texte seulement : {}", e.getMessage());
            return null;
        }
    }

    /** Contexte envoyé au modèle : position, saisons passées, saison en cours, activités, conversation. */
    Map<String, Object> contexte(Parcelle parcelle, Conversation conv) {
        List<DonneeClimatique> jours = donnees.findByParcelleIdOrderByDateAsc(parcelle.getId());
        List<ClimatCalcul.Saison> saisons = ClimatCalcul.saisons(jours, parcelle.getDonneesJusquAu());

        Map<String, Object> c = new LinkedHashMap<>();
        Map<String, Object> lieu = new LinkedHashMap<>();
        lieu.put("latitude", parcelle.getLatitude());
        lieu.put("longitude", parcelle.getLongitude());
        lieu.put("altitude", parcelle.getAltitude());
        lieu.put("superficie", parcelle.getSuperficie());
        c.put("parcelle", lieu);
        c.put("donneesJusquAu", parcelle.getDonneesJusquAu());
        c.put("saisons", saisons.stream().filter(ClimatCalcul.Saison::complete).toList());
        c.put("saisonEnCours", ClimatCalcul.saisonEnCours(jours, parcelle.getDonneesJusquAu()));

        c.put("climat", SerieClimat.depuis(jours));

        List<Map<String, Object>> acts = new ArrayList<>();
        for (Activite a : activites.findTop10ByParcelleIdOrderByDateDescIdDesc(parcelle.getId())) {
            acts.add(Map.of("type", a.getType(), "culture", a.getCulture().getCode(), "date", a.getDate()));
        }
        c.put("activites", acts);

        List<Map<String, Object>> historique = new ArrayList<>();
        for (Message m : conv.contexte(MESSAGES_CONTEXTE)) {
            historique.add(Map.of("auteur", m.getAuteur(), "texte", m.getTexte()));
        }
        c.put("historique", historique);
        return c;
    }

    private static <T> T iaOu503(java.util.function.Supplier<T> appel) {
        try {
            return appel.get();
        } catch (IaClient.IaIndisponibleException e) {
            LOG.warn(e.getMessage());
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Le service d'intelligence artificielle est indisponible. Réessayez dans un instant.");
        }
    }
}
