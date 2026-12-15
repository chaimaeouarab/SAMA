import { Icone } from './icone';
import { Component, ElementRef, computed, inject } from '@angular/core';
import { Router } from '@angular/router';
import { Message } from '../coeur/api';
import { Conversation } from '../coeur/conversation';
import { LANGUES, Langues } from '../coeur/langues';
import { Lecteur } from '../coeur/lecteur';
import { textePanne } from '../coeur/pannes';
import { Session } from '../coeur/session';
import { Avis } from './avis';
import { Reponse } from './reponse';

/** Question écrite, réponse en texte et en voix. */
@Component({
  selector: 'app-assistant',
  imports: [Icone, Avis, Reponse],
  template: `
    <div class="titre">
      <h1 tabindex="-1">{{ i18n.t('n_assistant') }}</h1>
      @if (conversation.echanges().length) {
        <button id="nouvelle" type="button" class="bouton clair" (click)="nouvelle()">
          <span aria-hidden="true">＋</span> {{ i18n.t('q_nouvelle') }}
        </button>
      }
    </div>
    <div class="discussion">
      <aside [class.reduit]="conversation.echanges().length">
        <div class="pile">
          <p>{{ i18n.t('q_bienvenue') }}</p>
          @for (cle of exemples; track cle) {
            <button
              type="button"
              class="bouton clair exemple"
              [disabled]="conversation.enCours()"
              (click)="envoyer(i18n.t(cle))"
            >
              <app-icone [nom]="images[$index]" /> {{ i18n.t(cle) }}
            </button>
          }
        </div>
      </aside>
      <div class="fil carte">
        <div role="log" class="pile">
          @for (e of conversation.echanges(); track $index) {
            <section class="echange pile">
              <p class="question" dir="auto">{{ e.question }}</p>
              @if (e.reponse; as r) {
                <app-reponse [message]="r" />
                <!-- Sous la dernière réponse seulement : plus haut, ces questions n’ont plus de sens. -->
                @if ($last) {
                  @for (s of e.suggestions; track s) {
                    <button
                      type="button"
                      class="bouton clair exemple suggestion"
                      (click)="envoyer(s)"
                    >
                      <app-icone nom="bulle" /> <bdi [lang]="langueDe(r)">{{ s }}</bdi>
                    </button>
                  }
                }
              } @else if (e.panne) {
                <app-avis [alerte]="true">{{ i18n.t(textePanne(e.panne)) }}</app-avis>
                <button
                  id="reessayer"
                  type="button"
                  class="bouton clair"
                  (click)="envoyer(e.question)"
                >
                  {{ i18n.t('retry') }}
                </button>
              } @else {
                <p class="carte">
                  <span class="chargement" aria-hidden="true"></span> {{ i18n.t('q_calcul') }}
                </p>
              }
            </section>
          }
        </div>
        <div class="barre">
          <!-- La voix démarre seule : ce bouton reste visible même quand la réponse défile. -->
          @if (voixActive()) {
            <button id="stop" type="button" class="bouton stop" (click)="lecteur.arreter()">
              <span aria-hidden="true">⏹</span> {{ i18n.t('arreter') }}
            </button>
          }
          <form (submit)="ecrite($event)">
            <textarea
              id="question"
              name="question"
              rows="1"
              maxlength="1000"
              dir="auto"
              [attr.aria-label]="i18n.t('q_champ')"
              [placeholder]="i18n.t('q_champ')"
              (keydown.enter)="ecrite($event)"
            ></textarea>
            <button id="envoyer" class="bouton" [disabled]="conversation.enCours()">
              {{ i18n.t('q_envoyer') }}
            </button>
          </form>
        </div>
      </div>
    </div>
  `,
  styles: `
    .discussion {
      display: grid;
      grid-template-columns: minmax(0, 1fr);
      gap: 24px;
    }
    .fil {
      background: #081e13cf;
      display: flex;
      flex-direction: column;
    }
    .fil > .pile {
      flex: 1;
      align-content: start;
    }
    .exemple:hover {
      box-shadow: 0 0 0 3px var(--lime);
    }
    @media (max-width: 1099px) {
      .discussion {
        grid-template-columns: minmax(0, 1fr);
      }
      .reduit {
        display: none;
      }
      .fil .barre {
        bottom: calc(100px + env(safe-area-inset-bottom));
      }
      #envoyer {
        padding-inline: 0.75rem;
      }
    }
    @media (max-width: 380px) {
      .barre form {
        grid-template-columns: 1fr;
      }
    }
    .titre {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: center;
      gap: 0.5rem 1rem;
      margin-bottom: 1rem;
    }
    h1 {
      margin: 0;
    }
    .exemple {
      justify-content: start;
      text-align: start;
      border-radius: 16px;
    }
    .echange {
      margin-bottom: 1rem;
      scroll-margin-top: 1rem;
    }
    .barre {
      border-radius: 20px;
      position: sticky;
      bottom: 0;
      display: grid;
      gap: 0.75rem;
      margin: 1.5rem -1rem 0;
      padding: 0.75rem 1rem;
      background: #102c20;
      border-top: 2px solid var(--ligne);
    }
    .stop {
      min-height: 60px;
      border-color: var(--ink);
      background: #102c20;
      font-size: 1.15rem;
    }
    form {
      grid-template-columns: 1fr auto;
      align-items: end;
      gap: 0.75rem;
    }
    textarea {
      width: 100%;
      min-height: 56px;
      max-height: 9rem;
      padding: 0.8rem 1rem;
      border: 2px solid var(--secondary);
      border-radius: 16px;
      background: #102c20;
      color: inherit;
      font: inherit;
      resize: none;
      field-sizing: content;
    }
    textarea::placeholder {
      color: #d2e5d8;
      opacity: 1;
    }
  `,
})
export class Assistant {
  protected readonly i18n = inject(Langues);
  protected readonly conversation = inject(Conversation);
  protected readonly lecteur = inject(Lecteur);
  private readonly session = inject(Session);
  private readonly routeur = inject(Router);
  private readonly racine: HTMLElement = inject(ElementRef).nativeElement;

  protected readonly images = ['pousse', 'calendrier', 'eau', 'alerte'] as const;
  protected readonly exemples = ['q_ex1', 'q_ex2', 'q_ex3', 'q_ex4'] as const;
  protected readonly textePanne = textePanne;
  protected readonly voixActive = computed(() => {
    const l = this.lecteur.lecture();
    return l !== null && l.etat !== 'panne';
  });
  private quittee = false;

  /** Les suggestions suivent la langue de la réponse, pas celle du site. */
  protected langueDe(m: Message): string {
    return (LANGUES.find((l) => l.api === m.langue) ?? this.i18n.langue()).html;
  }

  ngOnDestroy(): void {
    // Le bouton « Arrêter » est sur cette page : la voix ne continue pas ailleurs.
    this.quittee = true;
    this.lecteur.arreter();
  }

  protected async envoyer(question: string): Promise<void> {
    if (!question.trim() || this.conversation.enCours()) return;
    this.lecteur.arreter();
    const attente = this.conversation.demander(question);
    this.montrerDernier();
    const reponse = await attente;
    if (this.quittee) return;
    this.montrerDernier();
    if (reponse?.audioUrl) void this.lecteur.lire(reponse.audioUrl);
    // Le compte n'a plus de parcelle : la page de position l'explique.
    if (this.session.compte()?.aUneParcelle === false) {
      await this.routeur.navigateByUrl('/position');
    }
  }

  /** Entrée envoie ; Maj + Entrée va à la ligne. */
  protected ecrite(e: Event): void {
    if (e instanceof KeyboardEvent && e.isComposing) return;
    e.preventDefault();
    if (this.conversation.enCours()) return;
    // Vidé directement : avec ngModel, coller puis Entrée aussitôt laissait le texte dans le champ.
    const champ = this.racine.querySelector<HTMLTextAreaElement>('#question')!;
    void this.envoyer(champ.value);
    champ.value = '';
  }

  protected nouvelle(): void {
    this.lecteur.arreter();
    this.conversation.nouvelle();
    this.racine.querySelector<HTMLElement>('#question')?.focus();
  }

  /** Montre le début du dernier échange : la réponse se lit depuis sa première ligne. */
  private montrerDernier(): void {
    setTimeout(() =>
      [...this.racine.querySelectorAll('.echange')].at(-1)?.scrollIntoView?.({ block: 'start' }),
    );
  }
}
