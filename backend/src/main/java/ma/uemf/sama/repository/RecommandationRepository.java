package ma.uemf.sama.repository;

import ma.uemf.sama.domain.Recommandation;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface RecommandationRepository extends JpaRepository<Recommandation, Long> {
    List<Recommandation> findTop5ByParcelleAgriculteurIdOrderByIdDesc(Long agriculteurId);
}
