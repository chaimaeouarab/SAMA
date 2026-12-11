package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "parcelle")
public class Parcelle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "agriculteur_id")
    private Agriculteur agriculteur;

    @Column(length = 100)
    private String nom;

    @Column(nullable = false)
    private double latitude;

    @Column(nullable = false)
    private double longitude;

    /** Altitude (m) de la maille NASA, pas du champ. Null si NASA ne l'a pas donnée. */
    private Double altitude;

    /** Surface en hectares, facultative. */
    private Double superficie;

    @Column(name = "date_localisation", nullable = false)
    private Instant dateLocalisation = Instant.now();

    /** Dernière date pour laquelle les données NASA ont été chargées (null = jamais). */
    @Column(name = "donnees_jusqu_au")
    private LocalDate donneesJusquAu;

    protected Parcelle() {
    }

    public Parcelle(Agriculteur agriculteur, String nom, double latitude, double longitude, Double superficie) {
        this.agriculteur = agriculteur;
        this.nom = nom;
        this.latitude = latitude;
        this.longitude = longitude;
        this.superficie = superficie;
    }

    public Long getId() { return id; }
    public Agriculteur getAgriculteur() { return agriculteur; }
    public String getNom() { return nom; }
    public double getLatitude() { return latitude; }
    public double getLongitude() { return longitude; }
    public Double getAltitude() { return altitude; }
    public void setAltitude(Double a) { this.altitude = a; }
    public Double getSuperficie() { return superficie; }
    public Instant getDateLocalisation() { return dateLocalisation; }
    public LocalDate getDonneesJusquAu() { return donneesJusquAu; }
    public void setDonneesJusquAu(LocalDate d) { this.donneesJusquAu = d; }
}
