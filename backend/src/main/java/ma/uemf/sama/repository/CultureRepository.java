package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Culture;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface CultureRepository extends JpaRepository<Culture, Long> {
    Optional<Culture> findByCode(String code);

    List<Culture> findAllByOrderByNomAsc();
}
