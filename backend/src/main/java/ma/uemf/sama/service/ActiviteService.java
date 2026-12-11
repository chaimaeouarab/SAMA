package ma.uemf.sama.service;

import ma.uemf.sama.domain.Activite;
import ma.uemf.sama.domain.Culture;
import ma.uemf.sama.domain.Parcelle;
import ma.uemf.sama.dto.ActiviteDto;
import ma.uemf.sama.repository.ActiviteRepository;
import ma.uemf.sama.repository.CultureRepository;
import ma.uemf.sama.web.ApiException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Service 5 : enregistrer les activités réalisées sur la parcelle. */
@Service
public class ActiviteService {

    private final ActiviteRepository activites;
    private final CultureRepository cultures;
    private final ParcelleService parcelles;

    public ActiviteService(ActiviteRepository activites, CultureRepository cultures, ParcelleService parcelles) {
        this.activites = activites;
        this.cultures = cultures;
        this.parcelles = parcelles;
    }

    @Transactional
    public ActiviteDto.Vue creer(Long agriculteurId, ActiviteDto.Creation dto) {
        Parcelle p = parcelles.parcelleDe(agriculteurId, dto.parcelleId());
        Culture c = cultures.findByCode(dto.cultureCode())
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Culture inconnue : " + dto.cultureCode()));
        Activite a = activites.save(new Activite(p, c, dto.type(), dto.date(), dto.quantite(),
                dto.note() == null || dto.note().isBlank() ? null : dto.note().trim()));
        return Vues.activite(a);
    }

    @Transactional(readOnly = true)
    public Page<ActiviteDto.Vue> lister(Long agriculteurId, int page, int taille) {
        return activites.findByParcelleAgriculteurIdOrderByDateDescIdDesc(agriculteurId,
                PageRequest.of(Math.max(page, 0), Math.min(Math.max(taille, 1), 100))).map(Vues::activite);
    }
}
