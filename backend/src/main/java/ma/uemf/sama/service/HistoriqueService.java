package ma.uemf.sama.service;

import ma.uemf.sama.domain.Message;
import ma.uemf.sama.dto.QuestionDto;
import ma.uemf.sama.repository.MessageRepository;
import ma.uemf.sama.web.ApiException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Service 6 : historique des questions/réponses et réécoute des messages vocaux. */
@Service
public class HistoriqueService {

    public record FichierAudio(byte[] octets, String typeMime) {
    }

    private final MessageRepository messages;
    private final AudioStockage audio;

    public HistoriqueService(MessageRepository messages, AudioStockage audio) {
        this.messages = messages;
        this.audio = audio;
    }

    @Transactional(readOnly = true)
    public Page<QuestionDto.MessageVue> messages(Long agriculteurId, int page, int taille) {
        return messages.findByConversationAgriculteurIdOrderByDateDescIdDesc(agriculteurId,
                PageRequest.of(Math.max(page, 0), Math.min(Math.max(taille, 1), 100))).map(Vues::message);
    }

    @Transactional(readOnly = true)
    public FichierAudio audio(Long agriculteurId, Long messageId) {
        // On ne cherche que parmi les messages de l'agriculteur connecté.
        Message m = messages.findByIdAndConversationAgriculteurId(messageId, agriculteurId)
                .orElseThrow(() -> ApiException.introuvable("Message"));
        if (m.getAudioFichier() == null) {
            throw ApiException.introuvable("Audio");
        }
        return new FichierAudio(audio.lire(m.getAudioFichier()), AudioStockage.typeMime(m.getAudioFichier()));
    }
}
