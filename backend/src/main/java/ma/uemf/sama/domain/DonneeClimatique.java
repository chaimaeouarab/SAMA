package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.LocalDate;

/** Valeurs journalières NASA POWER pour une parcelle. Une valeur null = donnée manquante (-999 chez NASA). */
@Entity
@Table(name = "donnee_climatique",
        uniqueConstraints = @UniqueConstraint(columnNames = {"parcelle_id", "date"}),
        indexes = @Index(columnList = "parcelle_id, date"))
public class DonneeClimatique {

    @Id
    @GeneratedValue(strategy = GenerationType.SEQUENCE, generator = "donnee_seq")
    @SequenceGenerator(name = "donnee_seq", sequenceName = "donnee_seq", allocationSize = 500)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "parcelle_id")
    private Parcelle parcelle;

    @Column(nullable = false)
    private LocalDate date;

    /** Pluie (mm/jour). */
    private Double pluie;
    /** Températures (°C). */
    private Double tMin;
    private Double tMax;
    /** Humidité relative à 2 m (%). */
    private Double humidite;
    /** Vent à 2 m (m/s). */
    private Double vent;
    /** Rayonnement solaire (MJ/m²/jour). */
    private Double rayonnement;

    protected DonneeClimatique() {
    }

    public DonneeClimatique(Parcelle parcelle, LocalDate date, Double pluie, Double tMin, Double tMax,
                            Double humidite, Double vent, Double rayonnement) {
        this.parcelle = parcelle;
        this.date = date;
        this.pluie = pluie;
        this.tMin = tMin;
        this.tMax = tMax;
        this.humidite = humidite;
        this.vent = vent;
        this.rayonnement = rayonnement;
    }

    public boolean estManquante() {
        return pluie == null;
    }

    public Long getId() { return id; }
    public Parcelle getParcelle() { return parcelle; }
    public LocalDate getDate() { return date; }
    public Double getPluie() { return pluie; }
    public Double getTMin() { return tMin; }
    public Double getTMax() { return tMax; }
    public Double getHumidite() { return humidite; }
    public Double getVent() { return vent; }
    public Double getRayonnement() { return rayonnement; }
}
