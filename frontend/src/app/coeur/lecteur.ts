import { Injectable, effect, inject, signal } from '@angular/core';
import { Api } from './api';
import { HautParleur } from './haut-parleur';
import { Reglages } from './reglages';
import { Session } from './session';

/** [chemin] : la réponse concernée. Une seule voix à la fois. */
export interface Lecture {
  chemin: string;
  etat: 'charge' | 'joue' | 'panne';
}

@Injectable({ providedIn: 'root' })
export class Lecteur {
  private readonly api = inject(Api);
  private readonly hautParleur = inject(HautParleur);
  private readonly reglages = inject(Reglages);
  private readonly etat = signal<Lecture | null>(null);
  readonly lecture = this.etat.asReadonly();

  /** Change à chaque démarrage ou arrêt : un vieux téléchargement ne parle plus. */
  private tour = 0;
  /** Le dernier son, en mémoire seulement : réécouter ne le télécharge pas une deuxième fois. */
  private son: { chemin: string; adresse: string } | null = null;

  constructor() {
    const session = inject(Session);
    // Un autre compte n'entend jamais la voix du précédent.
    effect(() => {
      session.jeton();
      this.arreter();
      this.oublier();
    });
  }

  async lire(chemin: string): Promise<void> {
    this.arreter();
    const tour = this.tour;
    this.etat.set({ chemin, etat: 'charge' });
    try {
      if (this.son?.chemin !== chemin) {
        const blob = await this.api.audio(chemin);
        if (tour !== this.tour) return;
        this.oublier();
        this.son = { chemin, adresse: URL.createObjectURL(blob) };
      }
      this.etat.set({ chemin, etat: 'joue' });
      const { volume, vitesse } = this.reglages.voix();
      await this.hautParleur.jouer(this.son.adresse, volume, vitesse);
      if (tour === this.tour) this.etat.set(null);
    } catch (e) {
      if (tour !== this.tour) return;
      // Certains navigateurs refusent une voix qui démarre seule : « Écouter » reste proposé.
      const refus = e instanceof DOMException && e.name === 'NotAllowedError';
      this.etat.set(refus ? null : { chemin, etat: 'panne' });
    }
  }

  arreter(): void {
    this.tour++;
    this.etat.set(null);
    this.hautParleur.arreter();
  }

  private oublier(): void {
    if (this.son) URL.revokeObjectURL(this.son.adresse);
    this.son = null;
  }
}
