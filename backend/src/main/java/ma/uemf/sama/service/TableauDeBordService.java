package ma.uemf.sama.service;

import ma.uemf.sama.domain.DonneeClimatique;
import ma.uemf.sama.domain.Parcelle;
import ma.uemf.sama.dto.ActiviteDto;
import ma.uemf.sama.dto.AuthDto;
import ma.uemf.sama.dto.ParcelleDto;
import ma.uemf.sama.dto.QuestionDto;
import ma.uemf.sama.repository.ActiviteRepository;
import ma.uemf.sama.repository.AgriculteurRepository;
import ma.uemf.sama.repository.DonneeClimatiqueRepository;
import ma.uemf.sama.repository.RecommandationRepository;
import ma.uemf.sama.web.ApiException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

/** Service 4 : tableau de bord de l'agriculteur. */
@Service
public class TableauDeBordService {

    public record SaisonPluie(int anneeDebut, double pluie) {
    }

    public record Climat(Integer premiereSaison, Integer derniereSaison, int nombreSaisons,
                         Double pluieMoyenneSaison, List<SaisonPluie> saisons) {
    }

    public record TableauDeBord(AuthDto.AgriculteurVue agriculteur, ParcelleDto.Vue parcelle, Climat climat,
                                ClimatCalcul.SaisonEnCours saisonEnCours, List<ActiviteDto.Vue> activitesRecentes,
                                List<QuestionDto.RecommandationVue> dernieresRecommandations,
                                LocalDate donneesJusquAu) {
    }

    private final AgriculteurRepository agriculteurs;
    private final ParcelleService parcelleService;
    private final DonneeClimatiqueRepository donnees;
    private final ActiviteRepository activites;
    private final RecommandationRepository recommandations;

    public TableauDeBordService(AgriculteurRepository agriculteurs, ParcelleService parcelleService,
                                DonneeClimatiqueRepository donnees, ActiviteRepository activites,
                                RecommandationRepository recommandations) {
        this.agriculteurs = agriculteurs;
        this.parcelleService = parcelleService;
        this.donnees = donnees;
        this.activites = activites;
        this.recommandations = recommandations;
    }

    @Transactional(readOnly = true)
    public TableauDeBord pour(Long agriculteurId) {
        var agri = agriculteurs.findById(agriculteurId).orElseThrow(() -> ApiException.introuvable("Agriculteur"));
        Parcelle p = parcelleService.parcelleDe(agriculteurId, null);
        List<DonneeClimatique> jours = donnees.findByParcelleIdOrderByDateAsc(p.getId());
        List<ClimatCalcul.Saison> saisons = ClimatCalcul.saisons(jours, p.getDonneesJusquAu())
                .stream().filter(ClimatCalcul.Saison::complete).toList();

        Climat climat = new Climat(
                saisons.isEmpty() ? null : saisons.get(0).anneeDebut(),
                saisons.isEmpty() ? null : saisons.get(saisons.size() - 1).anneeDebut(),
                saisons.size(), ClimatCalcul.pluieMoyenne(saisons),
                saisons.stream().map(s -> new SaisonPluie(s.anneeDebut(), s.pluie())).toList());

        List<ActiviteDto.Vue> acts = activites.findTop10ByParcelleIdOrderByDateDescIdDesc(p.getId())
                .stream().map(Vues::activite).toList();
        List<QuestionDto.RecommandationVue> recos = recommandations.findTop5ByParcelleAgriculteurIdOrderByIdDesc(agriculteurId)
                .stream().map(r -> new QuestionDto.RecommandationVue(r.getCultureConseillee(), r.getDateSemis(),
                        r.getBesoinEau(), r.getRisques(), r.getConfiance(), r.isSaisonSuivante())).toList();

        ParcelleDto.Vue vueParcelle = new ParcelleDto.Vue(p.getId(), p.getNom(), p.getLatitude(), p.getLongitude(),
                p.getSuperficie(), p.getDonneesJusquAu(), jours.size());
        return new TableauDeBord(AuthService.vue(agri), vueParcelle, climat,
                ClimatCalcul.saisonEnCours(jours, p.getDonneesJusquAu()), acts, recos, p.getDonneesJusquAu());
    }
}
