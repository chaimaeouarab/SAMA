package ma.uemf.sama.service;

import ma.uemf.sama.domain.Parcelle;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Service 7 : chaque nuit, ajoute les nouvelles données NASA de chaque parcelle. */
@Component
public class MiseAJourNasaJob {

    private static final Logger LOG = LoggerFactory.getLogger(MiseAJourNasaJob.class);

    private final ParcelleService parcelles;

    public MiseAJourNasaJob(ParcelleService parcelles) {
        this.parcelles = parcelles;
    }

    @Scheduled(cron = "${sama.mise-a-jour-nasa.cron}")
    public void executer() {
        int total = 0;
        int erreurs = 0;
        for (Parcelle p : parcelles.toutes()) {
            try {
                total += parcelles.mettreAJour(p);
            } catch (RuntimeException e) {
                // Une parcelle en échec n'empêche pas les autres ; elle sera reprise la nuit suivante.
                erreurs++;
                LOG.warn("Mise à jour NASA échouée pour la parcelle {} : {}", p.getId(), e.getMessage());
            }
        }
        LOG.info("Mise à jour NASA terminée : {} jours ajoutés, {} parcelle(s) en erreur", total, erreurs);
    }
}
