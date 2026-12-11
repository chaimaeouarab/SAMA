package ma.uemf.sama.service;

import ma.uemf.sama.config.SamaProperties;
import ma.uemf.sama.domain.Agriculteur;
import ma.uemf.sama.domain.DonneeClimatique;
import ma.uemf.sama.domain.Parcelle;
import ma.uemf.sama.dto.ParcelleDto;
import ma.uemf.sama.repository.AgriculteurRepository;
import ma.uemf.sama.repository.DonneeClimatiqueRepository;
import ma.uemf.sama.repository.ParcelleRepository;
import ma.uemf.sama.web.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/** Service 2 (localisation + données NASA) et service 7 (mise à jour quotidienne). */
@Service
public class ParcelleService {

    private static final Logger LOG = LoggerFactory.getLogger(ParcelleService.class);

    private final ParcelleRepository parcelles;
    private final AgriculteurRepository agriculteurs;
    private final DonneeClimatiqueRepository donnees;
    private final NasaPowerClient nasa;
    private final int premiereAnnee;
    private final Clock horloge;

    public ParcelleService(ParcelleRepository parcelles, AgriculteurRepository agriculteurs,
                           DonneeClimatiqueRepository donnees, NasaPowerClient nasa,
                           SamaProperties props, Clock horloge) {
        this.parcelles = parcelles;
        this.agriculteurs = agriculteurs;
        this.donnees = donnees;
        this.nasa = nasa;
        this.premiereAnnee = props.nasa().premiereAnnee();
        this.horloge = horloge;
    }

    /** Enregistre la parcelle à la position GPS et charge les données NASA de 1984 à aujourd'hui. */
    @Transactional
    public ParcelleDto.Vue creer(Long agriculteurId, ParcelleDto.Creation dto) {
        Agriculteur a = agriculteurs.findById(agriculteurId)
                .orElseThrow(() -> ApiException.introuvable("Agriculteur"));
        Parcelle p = parcelles.save(new Parcelle(a,
                dto.nom() == null || dto.nom().isBlank() ? "Ma parcelle" : dto.nom().trim(),
                dto.latitude(), dto.longitude(), dto.superficie()));
        try {
            charger(p, LocalDate.of(premiereAnnee, 1, 1));
        } catch (NasaPowerClient.NasaIndisponibleException e) {
            LOG.warn("Chargement NASA impossible pour la parcelle {} : {}", p.getId(), e.getMessage());
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Les données NASA ne sont pas disponibles pour le moment. Réessayez dans quelques minutes.");
        }
        return vue(p);
    }

    @Transactional(readOnly = true)
    public List<ParcelleDto.Vue> lister(Long agriculteurId) {
        return parcelles.findByAgriculteurIdOrderByIdAsc(agriculteurId).stream().map(this::vue).toList();
    }

    /** Parcelle choisie, ou la parcelle principale si aucun identifiant n'est donné. */
    @Transactional(readOnly = true)
    public Parcelle parcelleDe(Long agriculteurId, Long parcelleId) {
        if (parcelleId != null) {
            return parcelles.findByIdAndAgriculteurId(parcelleId, agriculteurId)
                    .orElseThrow(() -> ApiException.introuvable("Parcelle"));
        }
        return parcelles.findFirstByAgriculteurIdOrderByIdAsc(agriculteurId)
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT,
                        "Activez d'abord votre localisation pour enregistrer votre parcelle"));
    }

    /** Ajoute les jours manquants depuis la dernière date connue (tâche de nuit). */
    @Transactional
    public int mettreAJour(Parcelle p) {
        LocalDate debut = p.getDonneesJusquAu() == null
                ? LocalDate.of(premiereAnnee, 1, 1)
                : p.getDonneesJusquAu().plusDays(1);
        return charger(p, debut);
    }

    @Transactional(readOnly = true)
    public List<Parcelle> toutes() {
        return parcelles.findAll();
    }

    /**
     * Télécharge [debut, hier] et enregistre les jours qui ont une valeur de pluie.
     * NASA publie avec quelques jours de retard : les derniers jours sont souvent "-999".
     * On ne les enregistre pas, ils seront repris à la prochaine mise à jour.
     */
    private int charger(Parcelle p, LocalDate debut) {
        LocalDate hier = LocalDate.now(horloge).minusDays(1);
        if (debut.isAfter(hier)) {
            return 0;
        }
        NasaPowerClient.Releve releve = nasa.telecharger(p.getLatitude(), p.getLongitude(), debut, hier);
        List<NasaPowerClient.Jour> jours = releve.jours();
        if (releve.altitude() != null) {
            p.setAltitude(releve.altitude());
        }
        LocalDate dernier = dernierJourComplet(jours);
        List<DonneeClimatique> aSauver = new ArrayList<>();
        for (NasaPowerClient.Jour j : jours) {
            if (dernier == null || j.date().isAfter(dernier)) {
                continue;
            }
            aSauver.add(new DonneeClimatique(p, j.date(), j.pluie(), j.tMin(), j.tMax(),
                    j.humidite(), j.vent(), j.rayonnement()));
        }
        donnees.saveAll(aSauver);
        if (dernier != null) {
            p.setDonneesJusquAu(dernier);
            parcelles.save(p);
        }
        return aSauver.size();
    }

    /** Dernier jour avec une pluie connue. Les jours manquants au milieu de la série sont gardés (null). */
    static LocalDate dernierJourComplet(List<NasaPowerClient.Jour> jours) {
        for (int i = jours.size() - 1; i >= 0; i--) {
            if (jours.get(i).pluie() != null) {
                return jours.get(i).date();
            }
        }
        return null;
    }

    private ParcelleDto.Vue vue(Parcelle p) {
        return new ParcelleDto.Vue(p.getId(), p.getNom(), p.getLatitude(), p.getLongitude(),
                p.getSuperficie(), p.getDonneesJusquAu(), donnees.countByParcelleId(p.getId()));
    }
}
