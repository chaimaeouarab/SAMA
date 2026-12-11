package ma.uemf.sama.domain;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "message")
public class Message {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false, fetch = FetchType.LAZY)
    @JoinColumn(name = "conversation_id")
    private Conversation conversation;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 12)
    private Auteur auteur;

    @Column(nullable = false, length = 4000)
    private String texte;

    @Enumerated(EnumType.STRING)
    @Column(length = 10)
    private Langue langue;

    /** Nom du fichier audio stocké sur le serveur (null si pas d'audio). */
    @Column(name = "audio_fichier")
    private String audioFichier;

    @Column(nullable = false)
    private Instant date = Instant.now();

    @OneToOne(mappedBy = "message", cascade = CascadeType.ALL, orphanRemoval = true)
    private Recommandation recommandation;

    protected Message() {
    }

    public Message(Auteur auteur, String texte, Langue langue) {
        this.auteur = auteur;
        this.texte = texte;
        this.langue = langue;
    }

    public void setRecommandation(Recommandation r) {
        this.recommandation = r;
        if (r != null) {
            r.setMessage(this);
        }
    }

    public Long getId() { return id; }
    public Conversation getConversation() { return conversation; }
    void setConversation(Conversation c) { this.conversation = c; }
    public Auteur getAuteur() { return auteur; }
    public String getTexte() { return texte; }
    public Langue getLangue() { return langue; }
    public String getAudioFichier() { return audioFichier; }
    public void setAudioFichier(String f) { this.audioFichier = f; }
    public Instant getDate() { return date; }
    public Recommandation getRecommandation() { return recommandation; }
}
