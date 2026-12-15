import { Component, computed, inject, signal } from '@angular/core';
import { Router } from '@angular/router';
import { Activite, Api } from '../coeur/api';
import { anneeAgricole, nomSaison } from '../coeur/formats';
import { Langues } from '../coeur/langues';
import { Liste } from '../coeur/liste';
import { AjoutActivite } from './ajout-activite';
import { ActiviteLigne } from './activite-ligne';
import { Avis } from './avis';
import { Suite } from './suite';

/** Semis, irrigation, traitement, récolte, rangés par saison. */
@Component({
  selector: 'app-activites',
  imports: [AjoutActivite, ActiviteLigne, Avis, Suite],
  template: `
    <div class="pile">
      <h1 tabindex="-1">{{ i18n.t('ac_titre') }}</h1>
      @if (enregistree) {
        <app-avis id="ok">{{ i18n.t('ac_ok') }}</app-avis>
      }
      <button id="ajouter" type="button" class="bouton" (click)="ajoutOuvert.set(true)">
        <span aria-hidden="true">＋</span> {{ i18n.t('ac_ajouter') }}
      </button>
      <label class="filtre-saison" for="filtre-saison">
        {{ i18n.t('tb_col_saison') }}
        <select id="filtre-saison" [value]="anneeFiltre()" (change)="filtrerSaison($event)">
          <option value="">{{ i18n.t('tb_col_saison') }}</option>
          @for (s of saisons(); track s.annee) {
            <option [value]="s.annee">{{ nomSaison(s.annee, i18n.langue()) }}</option>
          }
        </select>
      </label>
      @for (s of saisonsVisibles(); track s.annee) {
        <section class="saison">
          <h2>{{ i18n.t('ac_saison', nomSaison(s.annee, i18n.langue())) }}</h2>
          <div class="carte frise">
            @for (a of s.activites; track a.id) {
              <app-activite-ligne [activite]="a" />
            }
          </div>
        </section>
      }
      @if (liste.elements()?.length === 0) {
        <app-avis>{{ i18n.t('ac_vide') }}</app-avis>
      }
      <app-suite [liste]="liste" />
    </div>
    @if (ajoutOuvert()) {
      <div
        class="voile"
        role="presentation"
        (click)="fermerAjout()"
        (keydown.escape)="fermerAjout()"
      >
        <section
          class="tiroir"
          role="dialog"
          aria-modal="true"
          aria-labelledby="titre-ajout"
          (click)="$event.stopPropagation()"
        >
          <div class="tiroir-entete">
            <h2 id="titre-ajout">{{ i18n.t('ac_ajouter') }}</h2>
            <button class="bouton clair fermer" type="button" autofocus (click)="fermerAjout()">
              {{ i18n.t('cancel') }}
            </button>
          </div>
          <app-ajout-activite [integre]="true" (ajoute)="actualiser()" />
        </section>
      </div>
    }
  `,
  styles: `
    :host {
      display: block;
      width: 100%;
    }
    .pile {
      width: 100%;
    }
    .frise {
      display: grid;
      grid-template-columns: 1fr;
    }
    .filtre-saison {
      display: flex;
      align-items: center;
      gap: 0.75rem;
      width: fit-content;
    }
    .filtre-saison select {
      min-height: 56px;
      min-width: 180px;
    }
    .voile {
      position: fixed;
      inset: 0;
      z-index: 30;
      display: flex;
      justify-content: flex-end;
      background: #020a06c9;
      backdrop-filter: blur(8px);
    }
    .tiroir {
      width: min(720px, 100%);
      height: 100%;
      overflow: auto;
      padding: clamp(18px, 4vw, 36px);
      border-inline-start: 1px solid var(--ligne);
      background: radial-gradient(ellipse at 90% 0, #20513366, transparent 48%), #07180f;
      box-shadow: -24px 0 70px #0009;
      animation: entrer 220ms ease-out;
    }
    .tiroir-entete {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 1rem;
      margin-bottom: 1.25rem;
    }
    .tiroir-entete h2 {
      margin: 0;
    }
    .fermer {
      min-width: 56px;
    }
    @keyframes entrer {
      from {
        transform: translateX(24px);
        opacity: 0.5;
      }
    }
    @media (prefers-reduced-motion: reduce) {
      .tiroir {
        animation: none;
      }
    }
  `,
})
export class Activites {
  protected readonly i18n = inject(Langues);
  private readonly api = inject(Api);
  protected readonly nomSaison = nomSaison;
  protected readonly ajoutOuvert = signal(false);
  protected readonly anneeFiltre = signal('');
  private readonly pages = signal(this.charger());
  private charger() {
    return new Liste((page) => this.api.activites(page));
  }
  protected get liste() {
    return this.pages();
  }
  protected actualiser(): void {
    this.enregistree = true;
    this.ajoutOuvert.set(false);
    this.pages.set(this.charger());
  }
  protected fermerAjout(): void {
    this.ajoutOuvert.set(false);
  }
  protected filtrerSaison(event: Event): void {
    this.anneeFiltre.set((event.target as HTMLSelectElement).value);
  }
  /** Vrai seulement en arrivant du formulaire, pas après un rechargement de la page. */
  protected enregistree =
    inject(Router).currentNavigation()?.extras.state?.['enregistree'] === true;

  protected readonly saisons = computed(() => {
    const groupes = new Map<number, Activite[]>();
    for (const a of this.liste.elements() ?? []) {
      const annee = anneeAgricole(a.date);
      groupes.set(annee, [...(groupes.get(annee) ?? []), a]);
    }
    return [...groupes].map(([annee, activites]) => ({ annee, activites }));
  });
  protected readonly saisonsVisibles = computed(() => {
    const annee = this.anneeFiltre();
    return annee ? this.saisons().filter((s) => String(s.annee) === annee) : this.saisons();
  });
}
