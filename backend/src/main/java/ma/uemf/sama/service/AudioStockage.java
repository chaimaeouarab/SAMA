package ma.uemf.sama.service;

import ma.uemf.sama.config.SamaProperties;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;

/** Range les fichiers audio (réponses vocales) sur le disque du serveur. */
@Component
public class AudioStockage {

    private final Path dossier;

    public AudioStockage(SamaProperties props) {
        this.dossier = Path.of(props.audio().dossier()).toAbsolutePath().normalize();
    }

    public String enregistrer(byte[] octets, String typeMime) {
        String extension = typeMime != null && typeMime.contains("wav") ? ".wav" : ".mp3";
        String nom = UUID.randomUUID() + extension;
        try {
            Files.createDirectories(dossier);
            Files.write(dossier.resolve(nom), octets);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        return nom;
    }

    public byte[] lire(String nom) {
        Path f = dossier.resolve(nom).normalize();
        // Protection : le fichier doit rester dans le dossier audio.
        if (!f.startsWith(dossier)) {
            throw new IllegalArgumentException("Nom de fichier invalide");
        }
        try {
            return Files.readAllBytes(f);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    public static String typeMime(String nom) {
        return nom.endsWith(".wav") ? "audio/wav" : "audio/mpeg";
    }
}
