import { Component, OnDestroy, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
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
  imports: [RouterLink, Avis, Reponse, Suite],
  template: `
    <div class="pile">
      <h1 tabindex="-1">{{ i18n.t('hi_titre') }}</h1>
      @if (echanges().length) {
        <div class="archives">
          <div class="pile carte">
            @for (e of echanges(); track e.repere.id) {
              <button
                type="button"
                class="bouton clair"
                [class.lime]="detail() === e"
                [attr.aria-pressed]="detail() === e"
                (click)="ouvrir(e)"
              >
                <bdi>{{ e.question?.texte ?? e.reponse?.texte }}</bdi>
                <small>{{ date(e.repere.date) }}</small>
              </button>
            }
            <app-suite [liste]="liste" />
          </div>
          @if (detail(); as e) {
            <section class="echange pile" id="detail" tabindex="-1">
              <h2>{{ date(e.repere.date) }}</h2>
              @if (e.question; as q) {
                <p class="question" dir="auto">{{ q.texte }}</p>
              }
              @if (e.reponse; as r) {
                <app-reponse [message]="r" />
              }
              <a routerLink="/assistant" class="bouton">{{ i18n.t('q_nouvelle') }}</a>
            </section>
          }
        </div>
      } @else {
        <app-suite [liste]="liste" />
      }
      @if (liste.elements()?.length === 0) {
        <app-avis>{{ i18n.t('hi_vide') }}</app-avis>
        <a routerLink="/assistant" class="bouton">{{ i18n.t('q_nouvelle') }}</a>
      }
    </div>
  `,
  styles: `
    .archives {
      display: grid;
      gap: 24px;
      align-items: start;
      grid-template-columns: minmax(0, 4fr) minmax(0, 8fr);
    }
    .carte {
      max-height: 68vh;
      overflow: auto;
    }
    button {
      border-radius: 16px;
      display: grid;
      text-align: start;
      justify-content: stretch;
      padding: 0.75rem;
    }
    bdi {
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    @media (max-width: 760px) {
      .archives {
        grid-template-columns: minmax(0, 1fr);
      }
      .carte {
        max-height: 40vh;
      }
    }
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

  private readonly choix = signal<number | null>(null);
  protected readonly detail = computed(
    () => this.echanges().find((e) => e.repere.id === this.choix()) ?? this.echanges()[0],
  );
  protected ouvrir(e: EchangeAncien): void {
    this.lecteur.arreter();
    this.choix.set(e.repere.id);
    setTimeout(() => document.getElementById('detail')?.focus());
  }

  ngOnDestroy(): void {
    this.lecteur.arreter();
  }

  protected date(instant: string): string {
    return dateLongue(jourLocal(new Date(instant)), this.i18n.langue());
  }
}
