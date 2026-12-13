import { Component, computed, inject, input } from '@angular/core';
import { Message } from '../coeur/api';
import { LANGUES, Langues } from '../coeur/langues';
import { Lecteur } from '../coeur/lecteur';
import { Avis } from './avis';
import { Conseil } from './conseil';

/** Texte de la réponse (toujours affiché), voix, puis conseil chiffré. */
@Component({
  selector: 'app-reponse',
  imports: [Avis, Conseil],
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
        <app-conseil [conseil]="c" />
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
  `,
})
export class Reponse {
  readonly message = input.required<Message>();
  protected readonly i18n = inject(Langues);
  private readonly lecteur = inject(Lecteur);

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
