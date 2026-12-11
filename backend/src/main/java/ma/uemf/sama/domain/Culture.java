package ma.uemf.sama.domain;

import jakarta.persistence.*;

@Entity
@Table(name = "culture")
public class Culture {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** Identifiant stable (ex. softwheat), partagé avec l'app mobile et le service IA. */
    @Column(nullable = false, unique = true, length = 40)
    private String code;

    @Column(nullable = false, length = 80)
    private String nom;

    @Column(length = 20)
    private String categorie;

    /** Durée du cycle en jours (somme des stades FAO-56), null si non documentée. */
    private Integer dureeCycle;

    /** Besoin en eau moyen (mm/saison). Null tant qu'il n'est pas calculé à partir de la FAO. */
    private Double besoinEauMoyen;

    protected Culture() {
    }

    public Culture(String code, String nom, String categorie, Integer dureeCycle, Double besoinEauMoyen) {
        this.code = code;
        this.nom = nom;
        this.categorie = categorie;
        this.dureeCycle = dureeCycle;
        this.besoinEauMoyen = besoinEauMoyen;
    }

    public Long getId() { return id; }
    public String getCode() { return code; }
    public String getNom() { return nom; }
    public String getCategorie() { return categorie; }
    public Integer getDureeCycle() { return dureeCycle; }
    public Double getBesoinEauMoyen() { return besoinEauMoyen; }
}
