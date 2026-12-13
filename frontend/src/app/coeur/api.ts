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

  private async compte(chemin: string, corps: object): Promise<Compte> {
    const j = await firstValueFrom(
      this.http.post<Jeton>(`${V1}/auth/${chemin}`, corps, { timeout: 60_000 }),
    );
    const { nom, telephone } = j.agriculteur;
    return { jeton: j.jeton, nom, telephone, aUneParcelle: j.aUneParcelle };
  }
}
