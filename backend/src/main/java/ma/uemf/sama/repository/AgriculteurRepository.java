package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Agriculteur;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface AgriculteurRepository extends JpaRepository<Agriculteur, Long> {
    Optional<Agriculteur> findByTelephone(String telephone);

    boolean existsByTelephone(String telephone);
}
