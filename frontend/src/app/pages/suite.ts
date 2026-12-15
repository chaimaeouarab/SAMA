import { Component, inject, input } from '@angular/core';
import { Langues } from '../coeur/langues';
import type { Liste } from '../coeur/liste';
import { textePanne } from '../coeur/pannes';
import { Avis } from './avis';

/** Bas d'une liste : chargement, panne avec « réessayer », ou « voir plus ». */
@Component({
  selector: 'app-suite',
  host: { class: 'pile' },
  imports: [Avis],
  template: `
    @let l = liste();
    @if (l.enCours()) {
      <p role="status" class="carte">
        <span class="chargement" aria-hidden="true"></span> {{ i18n.t('attente') }}
      </p>
    } @else if (l.panne(); as p) {
      <app-avis [alerte]="true">{{ i18n.t(textePanne(p)) }}</app-avis>
      <button id="reessayer" type="button" class="bouton clair" (click)="l.suite()">
        {{ i18n.t('retry') }}
      </button>
    } @else if (!l.complete()) {
      <button id="suite" type="button" class="bouton clair" (click)="l.suite()">
        {{ i18n.t('voir_plus') }}
      </button>
    }
  `,
})
export class Suite {
  readonly liste =
    input.required<Pick<Liste<{ id: number }>, 'enCours' | 'panne' | 'complete' | 'suite'>>();
  protected readonly i18n = inject(Langues);
  protected readonly textePanne = textePanne;
}
