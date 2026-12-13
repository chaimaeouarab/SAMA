import { Component, OnDestroy, computed, inject } from '@angular/core';
import { Api, MessageAncien } from '../coeur/api';
import { dateLongue, jourLocal } from '../coeur/formats';
import { Langues } from '../coeur/langues';
import { Lecteur } from '../coeur/lecteur';
import { Liste } from '../coeur/liste';
import { Avis } from './avis';
import { Reponse } from './reponse';
import { Suite } from './suite';

interface EchangeAncien {
  /** Le plus récent des deux messages : sa date et son numéro servent pour l'échange. */
  repere: MessageAncien;
  question?: MessageAncien;
  reponse?: MessageAncien;
}

/**
 * Le serveur donne les messages du plus récent au plus ancien : chaque réponse
 * arrive juste avant sa question. On les remet ensemble.
 */
export function echanges(messages: MessageAncien[]): EchangeAncien[] {
  const r: EchangeAncien[] = [];
  let reponse: MessageAncien | undefined;
  const seule = () => {
    if (reponse) r.push({ repere: reponse, reponse });
    reponse = undefined;
  };
  for (const m of messages) {
    if (m.auteur === 'IA') {
      seule();
      reponse = m;
    } else if (reponse?.conversationId === m.conversationId) {
      r.push({ repere: reponse ?? m, question: m, reponse });
      reponse = undefined;
    } else {
      seule();
      r.push({ repere: m, question: m });
    }
  }
  seule();
  return r;
}

/** Anciennes questions et réponses, en texte et en voix. */
@Component({
  selector: 'app-historique',
  imports: [Avis, Reponse, Suite],
  template: `
    <div class="pile">
      <h1 tabindex="-1">{{ i18n.t('hi_titre') }}</h1>
      @for (e of echanges(); track e.repere.id) {
        <section class="echange pile">
          <h2>{{ date(e.repere.date) }}</h2>
          @if (e.question; as q) {
            <p class="question" dir="auto">{{ q.texte }}</p>
          }
          @if (e.reponse; as r) {
            <app-reponse [message]="r" />
          }
        </section>
      }
      @if (liste.elements()?.length === 0) {
        <app-avis>{{ i18n.t('hi_vide') }}</app-avis>
      }
      <app-suite [liste]="liste" />
    </div>
  `,
  styles: `
    .echange {
      margin-bottom: 1rem;
    }
    h2 {
      margin: 0;
    }
  `,
})
export class Historique implements OnDestroy {
  protected readonly i18n = inject(Langues);
  private readonly api = inject(Api);
  private readonly lecteur = inject(Lecteur);
  protected readonly liste = new Liste((page) => this.api.historique(page));
  protected readonly echanges = computed(() => echanges(this.liste.elements() ?? []));

  ngOnDestroy(): void {
    this.lecteur.arreter();
  }

  protected date(instant: string): string {
    return dateLongue(jourLocal(new Date(instant)), this.i18n.langue());
  }
}
