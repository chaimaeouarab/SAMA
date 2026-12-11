package ma.uemf.sama.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class NasaPowerClientLectureTest {

    private final ObjectMapper json = new ObjectMapper();

    @Test
    void laValeurMoins999EstUneDonneeManquante() throws Exception {
        String reponse = """
                {"properties":{"parameter":{
                  "PRECTOTCORR":{"20250102":-999.0,"20250101":3.5},
                  "T2M_MAX":{"20250101":18.2,"20250102":19.0},
                  "T2M_MIN":{"20250101":5.1,"20250102":-999},
                  "RH2M":{"20250101":70,"20250102":71},
                  "WS2M":{"20250101":2.1,"20250102":2.2},
                  "ALLSKY_SFC_SW_DWN":{"20250101":12.0,"20250102":11.0}}}}
                """;
        var jours = NasaPowerClient.lire(json.readTree(reponse));

        assertThat(jours).hasSize(2);
        assertThat(jours.get(0).date()).isEqualTo(LocalDate.of(2025, 1, 1)); // triés par date
        assertThat(jours.get(0).pluie()).isEqualTo(3.5);
        assertThat(jours.get(1).pluie()).isNull();
        assertThat(jours.get(1).tMin()).isNull();
        assertThat(jours.get(1).tMax()).isEqualTo(19.0);
    }

    @Test
    void lAltitudeDeLaMailleEstLue() throws Exception {
        assertThat(NasaPowerClient.altitude(json.readTree("{\"geometry\":{\"coordinates\":[-5.3,33.72,1377.16]}}")))
                .isEqualTo(1377.16);
        assertThat(NasaPowerClient.altitude(json.readTree("{}"))).isNull();
    }

    @Test
    void uneReponseInattendueEstRefusee() throws Exception {
        assertThatThrownBy(() -> NasaPowerClient.lire(json.readTree("{\"messages\":[\"erreur\"]}")))
                .isInstanceOf(NasaPowerClient.NasaIndisponibleException.class);
    }

    @Test
    void lesCoordonneesSontArrondiesADeuxDecimales() {
        assertThat(NasaPowerClient.arrondi(33.71894)).isEqualTo(33.72);
        assertThat(NasaPowerClient.arrondi(-5.30449)).isEqualTo(-5.30);
    }
}
