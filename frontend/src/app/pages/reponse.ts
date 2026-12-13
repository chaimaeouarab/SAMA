import { Component, computed, inject, input } from '@angular/core';
import { Message } from '../coeur/api';
import { nomCulture } from '../coeur/cultures';
import { dateLongue } from '../coeur/formats';
import { LANGUES, Langues } from '../coeur/langues';
import { Lecteur } from '../coeur/lecteur';
import { Avis } from './avis';

/** Texte de la réponse (toujours affiché), voix, puis conseil chiffré. */
@Component({
  selector: 'app-reponse',
  imports: [Avis],
  template: `
    <div class="carte pile">
      <!-- La réponse suit la langue de la question, pas celle du site. -->
      <p class="texte" [lang]="langue().html" [dir]="langue().rtl ? 'rtl' : 'ltr'">
        {{ message().texte }}
      </p>
      @if (message().audioUrl; as chemin) {
        @if (etatVoix() === 'panne') {
          <app-avis [alerte]="true">{{ i18n.t('audio_panne') }}</app-avis>
        }
        <button type="button" class="bouton voix" (click)="voix(chemin)">
          <span aria-hidden="true">{{ active() ? '⏹' : '🔊' }}</span>
          {{ i18n.t(active() ? 'arreter' : 'ecouter') }}
        </button>
      } @else {
        <app-avis>{{ i18n.t('sans_audio') }}</app-avis>
      }
      @if (message().recommandation; as c) {
        <section class="conseil">
          <h2>
            <span aria-hidden="true">🌱</span>
            {{
              c.cultureConseillee
                ? nomCulture(c.cultureConseillee, i18n.langue())
                : i18n.t('co_titre')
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
        </section>
      }
    </div>
  `,
  styles: `
    .texte {
      font-size: 1.15rem;
      white-space: pre-line;
      overflow-wrap: anywhere;
    }
    .voix {
      justify-self: start;
    }
    .conseil {
      padding: 1rem;
      border-radius: 16px;
      background: var(--teinte);
    }
    .conseil p {
      margin: 0.5rem 0 0;
    }
  `,
})
export class Reponse {
  readonly message = input.required<Message>();
  protected readonly i18n = inject(Langues);
  private readonly lecteur = inject(Lecteur);

  protected readonly nomCulture = nomCulture;
  protected readonly dateLongue = dateLongue;
  protected readonly arrondi = Math.round;

  protected readonly langue = computed(
    () => LANGUES.find((l) => l.api === this.message().langue) ?? this.i18n.langue(),
  );
  protected readonly etatVoix = computed(() => {
    const l = this.lecteur.lecture();
    return l && l.chemin === this.message().audioUrl ? l.etat : null;
  });
  protected readonly active = computed(
    () => this.etatVoix() === 'charge' || this.etatVoix() === 'joue',
  );

  protected voix(chemin: string): void {
    if (this.active()) this.lecteur.arreter();
    else void this.lecteur.lire(chemin);
  }
}
