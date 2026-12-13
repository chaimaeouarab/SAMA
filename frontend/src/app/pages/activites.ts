import { Component, computed, inject } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { Activite, Api } from '../coeur/api';
import { anneeAgricole, nomSaison } from '../coeur/formats';
import { Langues } from '../coeur/langues';
import { Liste } from '../coeur/liste';
import { ActiviteLigne } from './activite-ligne';
import { Avis } from './avis';
import { Suite } from './suite';

/** Semis, irrigation, traitement, récolte, rangés par saison. */
@Component({
  selector: 'app-activites',
  imports: [ActiviteLigne, Avis, RouterLink, Suite],
  template: `
    <div class="pile">
      <h1 tabindex="-1">{{ i18n.t('ac_titre') }}</h1>
      @if (enregistree) {
        <app-avis id="ok">{{ i18n.t('ac_ok') }}</app-avis>
      }
      <a id="ajouter" routerLink="/activites/ajouter" class="bouton">
        <span aria-hidden="true">＋</span> {{ i18n.t('ac_ajouter') }}
      </a>
      @for (s of saisons(); track s.annee) {
        <section>
          <h2>{{ i18n.t('ac_saison', nomSaison(s.annee, i18n.langue())) }}</h2>
          <div class="carte">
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
  `,
})
export class Activites {
  protected readonly i18n = inject(Langues);
  private readonly api = inject(Api);
  protected readonly nomSaison = nomSaison;
  protected readonly liste = new Liste((page) => this.api.activites(page));
  /** Vrai seulement en arrivant du formulaire, pas après un rechargement de la page. */
  protected readonly enregistree =
    inject(Router).currentNavigation()?.extras.state?.['enregistree'] === true;

  protected readonly saisons = computed(() => {
    const groupes = new Map<number, Activite[]>();
    for (const a of this.liste.elements() ?? []) {
      const annee = anneeAgricole(a.date);
      groupes.set(annee, [...(groupes.get(annee) ?? []), a]);
    }
    return [...groupes].map(([annee, activites]) => ({ annee, activites }));
  });
}
