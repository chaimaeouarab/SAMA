package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "agriculteur")
public class Agriculteur {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 100)
    private String nom;

    @Column(nullable = false, unique = true, length = 20)
    private String telephone;

    @Column(name = "mot_de_passe_hash", nullable = false)
    private String motDePasseHash;

    @Enumerated(EnumType.STRING)
    @Column(name = "langue_preferee", nullable = false, length = 10)
    private Langue languePreferee = Langue.DARIJA;

    @Column(name = "date_inscription", nullable = false)
    private Instant dateInscription = Instant.now();

    protected Agriculteur() {
    }

    public Agriculteur(String nom, String telephone, String motDePasseHash, Langue languePreferee) {
        this.nom = nom;
        this.telephone = telephone;
        this.motDePasseHash = motDePasseHash;
        if (languePreferee != null) {
            this.languePreferee = languePreferee;
        }
    }

    public Long getId() { return id; }
    public String getNom() { return nom; }
    public String getTelephone() { return telephone; }
    public String getMotDePasseHash() { return motDePasseHash; }
    public Langue getLanguePreferee() { return languePreferee; }
    public void setLanguePreferee(Langue languePreferee) { this.languePreferee = languePreferee; }
    public Instant getDateInscription() { return dateInscription; }
}
