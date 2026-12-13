import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import { Langues } from './langues';
import { Compte } from './session';

interface Jeton {
  jeton: string;
  agriculteur: { nom: string; telephone: string };
  aUneParcelle: boolean;
}

export interface Parcelle {
  id: number;
  nom: string;
  latitude: number;
  longitude: number;
  /** AAAA-MM-JJ, ou null sans aucune donnée NASA. */
  donneesJusquAu: string | null;
}

export interface Recommandation {
  /** Un code de culture (assets/data/crops.json). */
  cultureConseillee: string | null;
  dateSemis: string | null;
  /** mm sur toute la saison. */
  besoinEau: number | null;
  /** Part des saisons passées qui auraient été bonnes (simulation), de 0 à 1. */
  confiance: number | null;
  /** La date habituelle de cette saison est passée : le conseil vaut pour la prochaine. */
  saisonSuivante: boolean;
}

export interface Message {
  id: number;
  texte: string;
  /** DARIJA, ARABE, FRANCAIS ou ANGLAIS. */
  langue: string | null;
  audioUrl: string | null;
  recommandation: Recommandation | null;
}

const V1 = '/api/v1';

/** Le contrat est celui du backend (backend/…/dto). */
@Injectable({ providedIn: 'root' })
export class Api {
  private readonly http = inject(HttpClient);
  private readonly langues = inject(Langues);

  inscrire(nom: string, telephone: string, motDePasse: string): Promise<Compte> {
    const langue = this.langues.langue().api;
    return this.compte('inscription', { nom, telephone, motDePasse, langue });
  }

  connecter(telephone: string, motDePasse: string): Promise<Compte> {
    return this.compte('connexion', { telephone, motDePasse });
  }

  parcelles(): Promise<Parcelle[]> {
    return firstValueFrom(this.http.get<Parcelle[]>(`${V1}/parcelles`, { timeout: 60_000 }));
  }

  /** Charge aussi les données NASA depuis 1984 : le serveur peut attendre NASA 3 minutes. */
  creerParcelle(latitude: number, longitude: number): Promise<Parcelle> {
    const corps = { latitude, longitude };
    return firstValueFrom(this.http.post<Parcelle>(`${V1}/parcelles`, corps, { timeout: 190_000 }));
  }

  demander(
    texte: string,
    conversationId: number | null,
  ): Promise<{ conversationId: number; reponse: Message }> {
    return firstValueFrom(
      this.http.post<{ conversationId: number; reponse: Message }>(
        `${V1}/questions`,
        { texte, conversationId },
        // Le serveur attend le service IA 120 secondes au plus.
        { timeout: 130_000 },
      ),
    );
  }

  /** [chemin] : l'adresse « audioUrl » donnée par le serveur. Elle demande le jeton. */
  audio(chemin: string): Promise<Blob> {
    return firstValueFrom(this.http.get(chemin, { responseType: 'blob', timeout: 60_000 }));
  }

  private async compte(chemin: string, corps: object): Promise<Compte> {
    const j = await firstValueFrom(
      this.http.post<Jeton>(`${V1}/auth/${chemin}`, corps, { timeout: 60_000 }),
    );
    const { nom, telephone } = j.agriculteur;
    return { jeton: j.jeton, nom, telephone, aUneParcelle: j.aUneParcelle };
  }
}
