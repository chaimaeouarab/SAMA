package ma.uemf.sama;

import ma.uemf.sama.domain.DonneeClimatique;
import ma.uemf.sama.service.ClimatCalcul;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class ClimatCalculTest {

    /** Crée des jours avec une pluie constante entre deux dates (incluses). */
    private static List<DonneeClimatique> jours(LocalDate debut, LocalDate fin, Double pluie) {
        List<DonneeClimatique> l = new ArrayList<>();
        for (LocalDate d = debut; !d.isAfter(fin); d = d.plusDays(1)) {
            l.add(new DonneeClimatique(null, d, pluie, 10.0, 20.0, 60.0, 2.0, 15.0));
        }
        return l;
    }

    @Test
    void anneeDeSaison() {
        assertThat(ClimatCalcul.anneeSaison(LocalDate.of(2026, 1, 15))).isEqualTo(2025);
        assertThat(ClimatCalcul.anneeSaison(LocalDate.of(2025, 10, 1))).isEqualTo(2025);
        assertThat(ClimatCalcul.anneeSaison(LocalDate.of(2025, 9, 30))).isEqualTo(2024);
    }

    @Test
    void uneSaisonCompteDuPremierOctobreAuTrenteEtUnMai() {
        // Saison 2020 : 1er oct 2020 -> 31 mai 2021 = 243 jours, 1 mm par jour.
        var donnees = jours(LocalDate.of(2020, 10, 1), LocalDate.of(2021, 9, 30), 1.0);
        var saisons = ClimatCalcul.saisons(donnees, LocalDate.of(2021, 9, 30));

        assertThat(saisons).hasSize(1);
        assertThat(saisons.get(0).anneeDebut()).isEqualTo(2020);
        assertThat(saisons.get(0).pluie()).isEqualTo(243.0);
        assertThat(saisons.get(0).complete()).isTrue();
        assertThat(saisons.get(0).pluieParMois()[0]).isEqualTo(31.0); // octobre
    }

    @Test
    void lesJoursManquantsNeSontPasComptesCommeZeroEnSilence() {
        var donnees = jours(LocalDate.of(2020, 10, 1), LocalDate.of(2021, 5, 31), 2.0);
        donnees.add(new DonneeClimatique(null, LocalDate.of(2021, 6, 1), 5.0, null, null, null, null, null));
        donnees.set(0, new DonneeClimatique(null, LocalDate.of(2020, 10, 1), null, null, null, null, null, null));

        var s = ClimatCalcul.saisons(donnees, LocalDate.of(2021, 6, 1)).get(0);
        assertThat(s.joursManquants()).isEqualTo(1);
        assertThat(s.pluie()).isEqualTo(242 * 2.0);
    }

    @Test
    void uneSaisonCommenceeEnJanvierNestPasComplete() {
        var donnees = jours(LocalDate.of(1984, 1, 1), LocalDate.of(1985, 5, 31), 1.0);
        var saisons = ClimatCalcul.saisons(donnees, LocalDate.of(1985, 5, 31));
        assertThat(saisons).extracting(ClimatCalcul.Saison::anneeDebut).containsExactly(1983, 1984);
        assertThat(saisons.get(0).complete()).isFalse();
        assertThat(saisons.get(1).complete()).isTrue();
    }

    @Test
    void saisonEnCoursCompareeALaNormaleALaMemeDate() {
        // Deux saisons passées à 2 mm/jour, saison en cours à 1 mm/jour : 50 % de moins que la normale.
        var donnees = new ArrayList<DonneeClimatique>();
        donnees.addAll(jours(LocalDate.of(2023, 10, 1), LocalDate.of(2024, 5, 31), 2.0));
        donnees.addAll(jours(LocalDate.of(2024, 10, 1), LocalDate.of(2025, 5, 31), 2.0));
        donnees.addAll(jours(LocalDate.of(2025, 10, 1), LocalDate.of(2025, 10, 10), 1.0));

        var e = ClimatCalcul.saisonEnCours(donnees, LocalDate.of(2025, 10, 10));
        assertThat(e.anneeDebut()).isEqualTo(2025);
        assertThat(e.jours()).isEqualTo(10);
        assertThat(e.pluieCumulee()).isEqualTo(10.0);
        assertThat(e.normale()).isEqualTo(20.0);
        assertThat(e.ecartPourcent()).isEqualTo(-50.0);
    }
}
