import { Component, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { Api, Tableau } from '../coeur/api';
import { dateLongue } from '../coeur/formats';
import { CleTexte, Langues } from '../coeur/langues';
import { Panne, panneDe, textePanne } from '../coeur/pannes';
import { Session } from '../coeur/session';
import { ActiviteLigne } from './activite-ligne';
import { Avis } from './avis';
import { Climat } from './climat';
import { Conseil } from './conseil';

/** Tableau de bord : parcelle, saison en cours, climat depuis 1984, conseils, activités. */
@Component({
  selector: 'app-accueil',
  imports: [ActiviteLigne, Avis, Climat, Conseil, RouterLink],
  template: `
    <div class="pile">
      <h1 tabindex="-1">{{ i18n.t('tb_bonjour', session.compte()?.nom ?? '') }}</h1>
      <a routerLink="/assistant" class="bouton">
        <span aria-hidden="true">💬</span> {{ i18n.t('tb_question') }}
      </a>
      @if (panne(); as p) {
        <app-avis [alerte]="true">{{ i18n.t(textePanne(p)) }}</app-avis>
        <button id="reessayer" type="button" class="bouton clair" (click)="charger()">
          {{ i18n.t('retry') }}
        </button>
      } @else if (tableau(); as t) {
        <div class="grille">
          <div class="pile">
            <section class="carte">
              <h2><span aria-hidden="true">📍</span> {{ i18n.t('tb_parcelle') }}</h2>
              <p>
                <bdi dir="ltr"
                  >{{ t.parcelle.latitude.toFixed(2) }}, {{ t.parcelle.longitude.toFixed(2) }}</bdi
                >
              </p>
              @if (t.donneesJusquAu; as jour) {
                <p>{{ i18n.t('tb_jusquau', dateLongue(jour, i18n.langue())) }}</p>
              }
            </section>
            @if (t.saisonEnCours; as s) {
              <section class="carte" id="saison">
                <h2><span aria-hidden="true">💧</span> {{ i18n.t('tb_saison') }}</h2>
                <p class="grand">{{ arrondi(s.pluieCumulee) }} {{ i18n.t('mm') }}</p>
                @if (s.normale !== null) {
                  <p>{{ i18n.t('tb_normale', arrondi(s.normale)) }}</p>
                }
                @if (ecart(); as e) {
                  <p>
                    <span aria-hidden="true">{{ e.icone }}</span>
                    <strong> {{ i18n.t(e.cle, e.valeur) }}</strong>
                  </p>
                }
              </section>
            } @else {
              <app-avis>{{ i18n.t('tb_pas_saison') }}</app-avis>
            }
          </div>
          @if (t.climat.saisons.length) {
            <app-climat [saisons]="t.climat.saisons" [moyenne]="t.climat.pluieMoyenneSaison" />
          }
          <section>
            <h2>{{ i18n.t('tb_conseils') }}</h2>
            <div class="pile">
              @for (c of t.dernieresRecommandations.slice(0, 3); track $index) {
                <app-conseil [conseil]="c" />
              } @empty {
                <app-avis>{{ i18n.t('tb_conseils_vide') }}</app-avis>
              }
            </div>
          </section>
          <section>
            <h2>{{ i18n.t('ac_titre') }}</h2>
            @if (t.activitesRecentes.length) {
              <div class="carte">
                @for (a of t.activitesRecentes.slice(0, 3); track a.id) {
                  <app-activite-ligne [activite]="a" />
                }
              </div>
            } @else {
              <app-avis>{{ i18n.t('ac_vide') }}</app-avis>
            }
          </section>
        </div>
      } @else {
        <p role="status" class="carte">
          <span aria-hidden="true">⏳</span> {{ i18n.t('attente') }}
        </p>
      }
      <app-avis>{{ i18n.t('tb_source') }}</app-avis>
    </div>
  `,
  styles: `
    .grille {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 24rem), 1fr));
      align-items: start;
      gap: 1.25rem;
    }
    .carte p {
      margin: 0.25rem 0;
    }
    .carte .grand {
      font-size: 2.25rem;
      font-weight: 800;
      line-height: 1.2;
    }
  `,
})
export class Accueil {
  protected readonly i18n = inject(Langues);
  protected readonly session = inject(Session);
  private readonly api = inject(Api);
  private readonly routeur = inject(Router);

  protected readonly tableau = signal<Tableau | null>(null);
  protected readonly panne = signal<Panne | null>(null);
  protected readonly textePanne = textePanne;
  protected readonly dateLongue = dateLongue;
  protected readonly arrondi = Math.round;

  protected readonly ecart = computed<{ icone: string; cle: CleTexte; valeur: number } | null>(
    () => {
      const brut = this.tableau()?.saisonEnCours?.ecartPourcent ?? null;
      if (brut === null) return null;
      const valeur = Math.round(Math.abs(brut));
      if (valeur === 0) return { icone: '＝', cle: 'tb_pareil', valeur };
      return brut < 0
        ? { icone: '▼', cle: 'tb_moins', valeur }
        : { icone: '▲', cle: 'tb_plus', valeur };
    },
  );

  constructor() {
    void this.charger();
  }

  protected async charger(): Promise<void> {
    this.panne.set(null);
    try {
      this.tableau.set(await this.api.tableau());
    } catch (e) {
      const panne = panneDe(e);
      this.panne.set(panne);
      // 409 : le serveur n'a pas de parcelle pour ce compte ; il faut redonner la position.
      if (panne === 'conflit') {
        this.session.marquerParcelle(false);
        await this.routeur.navigateByUrl('/position');
      }
    }
  }
}
