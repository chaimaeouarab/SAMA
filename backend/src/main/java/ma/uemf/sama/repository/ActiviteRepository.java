package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Activite;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface ActiviteRepository extends JpaRepository<Activite, Long> {
    Page<Activite> findByParcelleAgriculteurIdOrderByDateDescIdDesc(Long agriculteurId, Pageable pageable);

    List<Activite> findTop10ByParcelleIdOrderByDateDescIdDesc(Long parcelleId);
}
