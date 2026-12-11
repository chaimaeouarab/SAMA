package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Message;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface MessageRepository extends JpaRepository<Message, Long> {
    Page<Message> findByConversationAgriculteurIdOrderByDateDescIdDesc(Long agriculteurId, Pageable pageable);

    Optional<Message> findByIdAndConversationAgriculteurId(Long id, Long agriculteurId);
}
