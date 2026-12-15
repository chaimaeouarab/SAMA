import { Icone, NomIcone } from './icone';
import { Component, computed, inject, input } from '@angular/core';
import { Activite, TypeActivite } from '../coeur/api';
import { nomCulture } from '../coeur/cultures';
import { dateLongue } from '../coeur/formats';
import { CleTexte, Langues } from '../coeur/langues';

export const ICONES: Record<TypeActivite, NomIcone> = {
  SEMIS: 'pousse',
  IRRIGATION: 'eau',
  TRAITEMENT: 'couches',
  RECOLTE: 'recolte',
};

/**
 * Le backend garde un nombre sans unité : une unité fixe par type, la même que sur le mobile.
 * Pas de quantité pour un traitement (litres, kilos ou sachets : à écrire dans la note).
 */
export const UNITES: Record<TypeActivite, CleTexte | null> = {
  SEMIS: 'u_kg',
  IRRIGATION: 'u_m3',
  TRAITEMENT: null,
  RECOLTE: 'u_t',
};

@Component({
  selector: 'app-activite-ligne',
  imports: [Icone],
  template: `
    @let a = activite();
    <app-icone [nom]="icones[a.type]" />
    <div>
      <strong>{{ i18n.t(cle()) }} · {{ nomCulture(a.cultureCode, i18n.langue()) }}</strong>
      <p>{{ dateLongue(a.date, i18n.langue()) }}{{ quantite() }}</p>
      @if (a.note) {
        <p dir="auto">{{ a.note }}</p>
      }
    </div>
  `,
  styles: `
    :host {
      display: flex;
      align-items: flex-start;
      gap: 0.75rem;
      min-height: 88px;
      padding: 0 0 1.25rem 1.25rem;
      border: 0;
      border-inline-start: 2px solid #76bd8a80;
    }
    :host:last-child {
      min-height: auto;
      padding-bottom: 0;
      border-inline-start-color: transparent;
    }
    div {
      min-width: 0;
      overflow-wrap: anywhere;
    }
    p {
      margin: 0;
    }
  `,
})
export class ActiviteLigne {
  readonly activite = input.required<Activite>();
  protected readonly i18n = inject(Langues);
  protected readonly icones = ICONES;
  protected readonly nomCulture = nomCulture;
  protected readonly dateLongue = dateLongue;
  protected readonly cle = computed<CleTexte>(() => `ac_${this.activite().type}`);
  protected readonly quantite = computed(() => {
    const { quantite, type } = this.activite();
    const unite = UNITES[type];
    return quantite === null ? '' : ` · ${quantite} ${unite ? this.i18n.t(unite) : ''}`;
  });
}
