import { Component, inject, input } from '@angular/core';
import { Recommandation } from '../coeur/api';
import { imageCulture, nomCulture } from '../coeur/cultures';
import { dateLongue } from '../coeur/formats';
import { Langues } from '../coeur/langues';
import { Icone } from './icone';

/** Le conseil chiffré, toujours avec son étiquette « provisoire ». */
@Component({
  selector: 'app-conseil',
  imports: [Icone],
  template: `
    @let c = conseil();
    <h2>
      <img [src]="imageCulture(c.cultureConseillee)" alt="" width="56" height="56" />
      {{
        c.cultureConseillee ? nomCulture(c.cultureConseillee, i18n.langue()) : i18n.t('co_titre')
      }}
    </h2>
    @if (c.saisonSuivante) {
      <p class="ligne">
        <app-icone nom="info" /> <span>{{ i18n.t('co_saison_suivante') }}</span>
      </p>
    }
    @if (c.dateSemis; as jour) {
      <p class="ligne">
        <img src="images/calendar.webp" alt="" width="40" height="40" />
        <span
          ><strong>{{ i18n.t('co_semis') }} :</strong>
          {{ i18n.t('co_vers', dateLongue(jour, i18n.langue())) }}</span
        >
      </p>
    }
    @if (c.besoinEau !== null) {
      <p class="ligne">
        <img src="images/water-drop.webp" alt="" width="40" height="40" />
        <span
          ><strong>{{ i18n.t('co_eau') }} :</strong>
          {{ i18n.t('co_eau_val', arrondi(c.besoinEau)) }}</span
        >
      </p>
    }
    @if (c.confiance !== null) {
      <p class="ligne">
        <img src="images/seedling.webp" alt="" width="40" height="40" />
        <span
          ><strong>{{ i18n.t('co_saisons') }} :</strong>
          {{ i18n.t('co_saisons_val', arrondi(c.confiance * 10)) }}</span
        >
      </p>
    }
    <p class="pastille"><app-icone nom="info" [taille]="18" /> {{ i18n.t('provisoire') }}</p>
  `,
  styles: `
    :host {
      display: grid;
      gap: 0.6rem;
      padding: 1.1rem 1.25rem;
      border: 1px solid var(--ligne);
      border-radius: 20px;
      background: var(--surface);
    }
    h2 {
      display: flex;
      align-items: center;
      gap: 0.75rem;
      margin: 0;
    }
    img {
      flex: none;
      object-fit: contain;
    }
    p {
      margin: 0;
    }
    .ligne {
      display: flex;
      align-items: center;
      gap: 0.75rem;
    }
    .pastille {
      justify-self: start;
      border-color: var(--lime);
      background: #f4fdd0;
    }
  `,
})
export class Conseil {
  readonly conseil = input.required<Recommandation>();
  protected readonly i18n = inject(Langues);
  protected readonly nomCulture = nomCulture;
  protected readonly imageCulture = imageCulture;
  protected readonly dateLongue = dateLongue;
  protected readonly arrondi = Math.round;
}
