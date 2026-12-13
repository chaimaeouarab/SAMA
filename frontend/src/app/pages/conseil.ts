import { Component, inject, input } from '@angular/core';
import { Recommandation } from '../coeur/api';
import { nomCulture } from '../coeur/cultures';
import { dateLongue } from '../coeur/formats';
import { Langues } from '../coeur/langues';

/** Le conseil chiffré, toujours avec son étiquette « provisoire ». */
@Component({
  selector: 'app-conseil',
  template: `
    @let c = conseil();
    <h2>
      <span aria-hidden="true">🌱</span>
      {{
        c.cultureConseillee ? nomCulture(c.cultureConseillee, i18n.langue()) : i18n.t('co_titre')
      }}
    </h2>
    @if (c.saisonSuivante) {
      <p><span aria-hidden="true">⏭</span> {{ i18n.t('co_saison_suivante') }}</p>
    }
    @if (c.dateSemis; as jour) {
      <p>
        <span aria-hidden="true">📅</span> <strong>{{ i18n.t('co_semis') }} :</strong>
        {{ i18n.t('co_vers', dateLongue(jour, i18n.langue())) }}
      </p>
    }
    @if (c.besoinEau !== null) {
      <p>
        <span aria-hidden="true">💧</span> <strong>{{ i18n.t('co_eau') }} :</strong>
        {{ i18n.t('co_eau_val', arrondi(c.besoinEau)) }}
      </p>
    }
    @if (c.confiance !== null) {
      <p>
        <span aria-hidden="true">📊</span> <strong>{{ i18n.t('co_saisons') }} :</strong>
        {{ i18n.t('co_saisons_val', arrondi(c.confiance * 10)) }}
      </p>
    }
    <p>
      <span aria-hidden="true">🧪</span> <strong>{{ i18n.t('provisoire') }}</strong>
    </p>
  `,
  styles: `
    :host {
      display: block;
      padding: 1rem;
      border-radius: 16px;
      background: var(--teinte);
    }
    p {
      margin: 0.5rem 0 0;
    }
  `,
})
export class Conseil {
  readonly conseil = input.required<Recommandation>();
  protected readonly i18n = inject(Langues);
  protected readonly nomCulture = nomCulture;
  protected readonly dateLongue = dateLongue;
  protected readonly arrondi = Math.round;
}
