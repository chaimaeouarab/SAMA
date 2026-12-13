package ma.uemf.sama.service;

import ma.uemf.sama.domain.Activite;
import ma.uemf.sama.domain.Message;
import ma.uemf.sama.domain.Recommandation;
import ma.uemf.sama.dto.ActiviteDto;
import ma.uemf.sama.dto.QuestionDto;

/** Conversion des entités en objets renvoyés par l'API. */
public final class Vues {

    private Vues() {
    }

    public static QuestionDto.MessageVue message(Message m) {
        Recommandation r = m.getRecommandation();
        return new QuestionDto.MessageVue(m.getId(),
                m.getConversation() == null ? null : m.getConversation().getId(),
                m.getAuteur(), m.getTexte(), m.getLangue(),
                m.getAudioFichier() == null || m.getId() == null ? null : "/api/v1/messages/" + m.getId() + "/audio",
                m.getDate(),
                r == null ? null : new QuestionDto.RecommandationVue(r.getCultureConseillee(), r.getDateSemis(),
                        r.getBesoinEau(), r.getRisques(), r.getConfiance(), r.isSaisonSuivante()));
    }

    public static ActiviteDto.Vue activite(Activite a) {
        return new ActiviteDto.Vue(a.getId(), a.getParcelle().getId(), a.getType(), a.getCulture().getCode(),
                a.getCulture().getNom(), a.getDate(), a.getQuantite(), a.getNote());
    }
}
