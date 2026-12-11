package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.LocalDate;

@Entity
@Table(name = "activite")
public class Activite {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "parcelle_id")
    private Parcelle parcelle;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "culture_id")
    private Culture culture;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 12)
    private TypeActivite type;

    @Column(nullable = false)
    private LocalDate date;

    /** Quantité libre selon le type : kg de semences, mm ou m³ d'eau, tonnes récoltées... */
    private Double quantite;

    @Column(length = 500)
    private String note;

    protected Activite() {
    }

    public Activite(Parcelle parcelle, Culture culture, TypeActivite type, LocalDate date, Double quantite, String note) {
        this.parcelle = parcelle;
        this.culture = culture;
        this.type = type;
        this.date = date;
        this.quantite = quantite;
        this.note = note;
    }

    public Long getId() { return id; }
    public Parcelle getParcelle() { return parcelle; }
    public Culture getCulture() { return culture; }
    public TypeActivite getType() { return type; }
    public LocalDate getDate() { return date; }
    public Double getQuantite() { return quantite; }
    public String getNote() { return note; }
}
