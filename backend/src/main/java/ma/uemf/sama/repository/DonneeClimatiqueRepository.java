package ma.uemf.sama.repository;

import ma.uemf.sama.domain.DonneeClimatique;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;

public interface DonneeClimatiqueRepository extends JpaRepository<DonneeClimatique, Long> {
    List<DonneeClimatique> findByParcelleIdOrderByDateAsc(Long parcelleId);

    List<DonneeClimatique> findByParcelleIdAndDateBetweenOrderByDateAsc(Long parcelleId, LocalDate debut, LocalDate fin);

    long countByParcelleId(Long parcelleId);
}
