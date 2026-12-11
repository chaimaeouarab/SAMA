package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Parcelle;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface ParcelleRepository extends JpaRepository<Parcelle, Long> {
    List<Parcelle> findByAgriculteurIdOrderByIdAsc(Long agriculteurId);

    Optional<Parcelle> findByIdAndAgriculteurId(Long id, Long agriculteurId);

    /** La parcelle principale = la première enregistrée. */
    Optional<Parcelle> findFirstByAgriculteurIdOrderByIdAsc(Long agriculteurId);
}
