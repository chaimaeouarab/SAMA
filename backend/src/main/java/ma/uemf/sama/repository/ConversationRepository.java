package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Conversation;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface ConversationRepository extends JpaRepository<Conversation, Long> {
    Optional<Conversation> findByIdAndAgriculteurId(Long id, Long agriculteurId);
}
