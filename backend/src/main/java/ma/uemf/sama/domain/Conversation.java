package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "conversation")
public class Conversation {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "agriculteur_id")
    private Agriculteur agriculteur;

    @Column(name = "date_debut", nullable = false)
    private Instant dateDebut = Instant.now();

    @Enumerated(EnumType.STRING)
    @Column(length = 10)
    private Langue langue;

    @OneToMany(mappedBy = "conversation", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("date ASC")
    private List<Message> messages = new ArrayList<>();

    protected Conversation() {
    }

    public Conversation(Agriculteur agriculteur, Langue langue) {
        this.agriculteur = agriculteur;
        this.langue = langue;
    }

    public void ajouterMessage(Message m) {
        messages.add(m);
        m.setConversation(this);
    }

    /** Les derniers messages, utilisés comme contexte pour le modèle. */
    public List<Message> contexte(int max) {
        int from = Math.max(0, messages.size() - max);
        return messages.subList(from, messages.size());
    }

    public Long getId() { return id; }
    public Agriculteur getAgriculteur() { return agriculteur; }
    public Instant getDateDebut() { return dateDebut; }
    public Langue getLangue() { return langue; }
    public void setLangue(Langue langue) { this.langue = langue; }
    public List<Message> getMessages() { return messages; }
}
