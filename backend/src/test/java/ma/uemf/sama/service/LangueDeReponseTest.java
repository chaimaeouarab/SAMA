package ma.uemf.sama.service;

import ma.uemf.sama.domain.Langue;
import org.junit.jupiter.api.Test;

import static ma.uemf.sama.service.QuestionService.langueDeReponse;
import static org.assertj.core.api.Assertions.assertThat;

class LangueDeReponseTest {

    private static final String ARABE = "شنو نزرع هاد العام؟";

    @Test
    void laLangueDetecteeGagneToujours() {
        assertThat(langueDeReponse("What should I plant?", Langue.ANGLAIS, Langue.DARIJA)).isEqualTo(Langue.ANGLAIS);
    }

    @Test
    void enLettresArabesOnPrendLaLangueDuCompteSinonLaDarija() {
        assertThat(langueDeReponse(ARABE, null, Langue.DARIJA)).isEqualTo(Langue.DARIJA);
        assertThat(langueDeReponse(ARABE, null, Langue.ARABE)).isEqualTo(Langue.ARABE);
        assertThat(langueDeReponse(ARABE, null, Langue.FRANCAIS)).isEqualTo(Langue.DARIJA);
        assertThat(langueDeReponse(ARABE, null, Langue.ANGLAIS)).isEqualTo(Langue.DARIJA);
    }

    @Test
    void enLettresLatinesLeDouteRevientALaLangueDuCompte() {
        assertThat(langueDeReponse("2026 ?", null, Langue.FRANCAIS)).isEqualTo(Langue.FRANCAIS);
    }
}
