import { Icone } from './icone';
import { Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { Langues } from '../coeur/langues';
import { Reglages } from '../coeur/reglages';
import { Session } from '../coeur/session';
import { Avis } from './avis';
import { Deconnexion } from './deconnexion';

/** Compte, langue, voix, déconnexion. */
@Component({
  selector: 'app-compte',
  imports: [Icone, Avis, Deconnexion, RouterLink],
  template: `
    @let voix = reglages.voix();
    <div class="profil pile">
      <h1 tabindex="-1">{{ i18n.t('n_reglages') }}</h1>
      @if (session.compte(); as c) {
        <section class="carte">
          <h2>
            <app-icone nom="personne" /> <bdi class="nom">{{ c.nom }}</bdi>
          </h2>
          <bdi dir="ltr">{{ c.telephone }}</bdi>
        </section>
      }
      <section class="carte pile">
        <h2>{{ i18n.t('language') }}</h2>
        <a routerLink="/langue" class="bouton clair">
          <app-icone nom="globe" /> {{ i18n.langue().nom }}
        </a>
        <p>{{ i18n.t('re_langue_note') }}</p>
      </section>
      <section class="carte pile">
        <div class="champ">
          <label for="volume">{{ i18n.t('volume') }}</label>
          <div class="ligne">
            <input
              id="volume"
              type="range"
              min="0"
              max="100"
              step="5"
              [value]="pourcent(voix.volume)"
              [attr.aria-valuetext]="pourcent(voix.volume) + ' %'"
              (input)="reglages.changer({ volume: valeur($event) / 100 })"
            />
            <span aria-hidden="true" dir="ltr">{{ pourcent(voix.volume) }} %</span>
          </div>
        </div>
        <div class="champ">
          <label for="vitesse">{{ i18n.t('speed') }}</label>
          <div class="ligne">
            <input
              id="vitesse"
              type="range"
              min="70"
              max="130"
              step="10"
              [value]="pourcent(voix.vitesse)"
              [attr.aria-valuetext]="pourcent(voix.vitesse) + ' %'"
              (input)="reglages.changer({ vitesse: valeur($event) / 100 })"
            />
            <span aria-hidden="true" dir="ltr">{{ pourcent(voix.vitesse) }} %</span>
          </div>
        </div>
      </section>
      <app-avis>{{ i18n.t('re_apropos') }}</app-avis>
      <app-avis>{{ i18n.t('tb_source') }}</app-avis>
      <app-deconnexion />
    </div>
  `,
  styles: `
    .profil {
      max-width: 56rem;
      margin: auto;
    }
    section:first-of-type {
      background: #205133;
    }
    section:first-of-type h2 {
      font-size: 1.75rem;
    }
    @media (min-width: 800px) {
      .profil {
        grid-template-columns: repeat(2, minmax(0, 1fr));
      }
      .profil > :not(section),
      section:first-of-type {
        grid-column: 1/-1;
      }
    }
    .ligne {
      display: flex;
      align-items: center;
      gap: 1rem;
    }
    .ligne span {
      min-width: 4rem;
      text-align: end;
    }
    .champ input {
      flex: 1;
      min-width: 0;
      padding: 0;
      border: 0;
      min-height: 56px;
      accent-color: var(--ink);
    }
  `,
})
export class Compte {
  protected readonly i18n = inject(Langues);
  protected readonly session = inject(Session);
  protected readonly reglages = inject(Reglages);
  protected readonly pourcent = (v: number) => Math.round(v * 100);
  protected readonly valeur = (e: Event) => Number((e.target as HTMLInputElement).value);
}
