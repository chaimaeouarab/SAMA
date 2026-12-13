package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.LocalDate;

@Entity
@Table(name = "recommandation")
public class Recommandation {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @OneToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "message_id")
    private Message message;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "parcelle_id")
    private Parcelle parcelle;

    /** Code de la culture conseillée (ex. softwheat). */
    @Column(name = "culture_conseillee", length = 40)
    private String cultureConseillee;

    @Column(name = "date_semis")
    private LocalDate dateSemis;

    /** Besoin en eau estimé (mm sur la saison). */
    @Column(name = "besoin_eau")
    private Double besoinEau;

    @Column(length = 1000)
    private String risques;

    /** Confiance du modèle entre 0 et 1. */
    private Double confiance;

    /** Vrai si la date habituelle de la saison était passée. Vide pour les conseils enregistrés avant ce champ. */
    @Column(name = "saison_suivante")
    private Boolean saisonSuivante;

    protected Recommandation() {
    }

    public Recommandation(Parcelle parcelle, String cultureConseillee, LocalDate dateSemis,
                          Double besoinEau, String risques, Double confiance, boolean saisonSuivante) {
        this.parcelle = parcelle;
        this.cultureConseillee = cultureConseillee;
        this.dateSemis = dateSemis;
        this.besoinEau = besoinEau;
        this.risques = risques;
        this.confiance = confiance;
        this.saisonSuivante = saisonSuivante;
    }

    public Long getId() { return id; }
    public Message getMessage() { return message; }
    void setMessage(Message m) { this.message = m; }
    public Parcelle getParcelle() { return parcelle; }
    public String getCultureConseillee() { return cultureConseillee; }
    public LocalDate getDateSemis() { return dateSemis; }
    public Double getBesoinEau() { return besoinEau; }
    public String getRisques() { return risques; }
    public Double getConfiance() { return confiance; }
    public boolean isSaisonSuivante() { return Boolean.TRUE.equals(saisonSuivante); }
}
