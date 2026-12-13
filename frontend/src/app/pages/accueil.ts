import { Component, inject, signal } from '@angular/core';
import { Api, Parcelle } from '../coeur/api';
import { dateLongue } from '../coeur/formats';
import { Langues } from '../coeur/langues';
import { Panne, panneDe, textePanne } from '../coeur/pannes';
import { Session } from '../coeur/session';
import { Avis } from './avis';
import { Deconnexion } from './deconnexion';

/** Compte et parcelle. Le tableau de bord complet arrive à l'étape 4.4. */
@Component({
  selector: 'app-accueil',
  imports: [Avis, Deconnexion],
  template: `
    <div class="pile">
      <h1 tabindex="-1">{{ i18n.t('tb_bonjour', session.compte()?.nom ?? '') }}</h1>
      @if (panne(); as p) {
        <app-avis [alerte]="true">{{ i18n.t(texte(p)) }}</app-avis>
        <button id="reessayer" type="button" class="bouton" (click)="charger()">
          {{ i18n.t('retry') }}
        </button>
      } @else if (parcelle(); as p) {
        <div class="carte">
          <h2>{{ i18n.t('tb_parcelle') }}</h2>
          <p>
            <bdi dir="ltr">{{ p.latitude.toFixed(2) }}, {{ p.longitude.toFixed(2) }}</bdi>
          </p>
          @if (p.donneesJusquAu; as jour) {
            <p>{{ i18n.t('tb_jusquau', date(jour)) }}</p>
          }
        </div>
      } @else {
        <p role="status">{{ i18n.t('attente') }}</p>
      }
      <app-avis>{{ i18n.t('tb_source') }}</app-avis>
      <app-deconnexion />
    </div>
  `,
  styles: `
    .carte p {
      margin: 0.25rem 0;
    }
  `,
})
export class Accueil {
  protected readonly i18n = inject(Langues);
  protected readonly session = inject(Session);
  private readonly api = inject(Api);

  protected readonly parcelle = signal<Parcelle | null>(null);
  protected readonly panne = signal<Panne | null>(null);
  protected readonly texte = textePanne;

  constructor() {
    void this.charger();
  }

  protected date(iso: string): string {
    return dateLongue(iso, this.i18n.langue());
  }

  protected async charger(): Promise<void> {
    this.panne.set(null);
    try {
      this.parcelle.set((await this.api.parcelles())[0] ?? null);
    } catch (e) {
      this.panne.set(panneDe(e));
    }
  }
}
