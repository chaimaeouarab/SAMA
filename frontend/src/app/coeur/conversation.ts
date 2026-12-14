import { Injectable, computed, effect, inject, signal } from '@angular/core';
import { Api, Message } from './api';
import { Panne, panneDe } from './pannes';
import { Session } from './session';

/** Une question, puis sa réponse ou la panne qui l'a empêchée. */
export interface Echange {
  question: string;
  reponse?: Message;
  panne?: Panne;
  /** Questions proposées en boutons quand SAMA n’a pas compris ou ne sait pas répondre. */
  suggestions?: string[];
}

interface Etat {
  /** Donné par le serveur : c'est lui qui garde le contexte. */
  id: number | null;
  echanges: Echange[];
}

const VIDE: Etat = { id: null, echanges: [] };

/** La conversation en cours, gardée quand on change de page. */
@Injectable({ providedIn: 'root' })
export class Conversation {
  private readonly api = inject(Api);
  private readonly session = inject(Session);
  private readonly etat = signal<Etat>(VIDE);

  readonly echanges = computed(() => this.etat().echanges);
  readonly enCours = computed(() => {
    const e = this.echanges().at(-1);
    return !!e && !e.reponse && !e.panne;
  });

  constructor() {
    // Un autre compte ne voit jamais les questions du précédent.
    effect(() => {
      this.session.jeton();
      this.nouvelle();
    });
  }

  /** Rend la réponse, ou null en cas de panne ou d'abandon. */
  async demander(texte: string): Promise<Message | null> {
    const question = texte.trim();
    if (!question || this.enCours()) return null;
    const { id } = this.etat();
    // Une question restée sans réponse est remplacée, pas répétée.
    const avant = this.echanges().filter((e) => !e.panne);
    const attendu: Etat = { id, echanges: [...avant, { question }] };
    this.etat.set(attendu);
    // « Nouvelle conversation » ou un autre compte pendant l'attente : la réponse est ignorée.
    const abandonne = () => this.etat() !== attendu;
    try {
      const { conversationId, reponse, suggestions } = await this.api.demander(question, id);
      if (abandonne()) return null;
      this.etat.set({
        id: conversationId,
        echanges: [...avant, { question, reponse, suggestions }],
      });
      return reponse;
    } catch (e) {
      if (abandonne()) return null;
      const panne = panneDe(e);
      this.etat.set({ id, echanges: [...avant, { question, panne }] });
      // 409 : le serveur n'a pas de parcelle pour ce compte ; il faut redonner la position.
      if (panne === 'conflit') this.session.marquerParcelle(false);
      return null;
    }
  }

  nouvelle(): void {
    this.etat.set(VIDE);
  }
}
