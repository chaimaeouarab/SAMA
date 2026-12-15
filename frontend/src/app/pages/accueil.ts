import { Component, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { Api, Tableau } from '../coeur/api';
import { imageCulture, nomCulture } from '../coeur/cultures';
import { dateLongue } from '../coeur/formats';
import { CleTexte, Langues } from '../coeur/langues';
import { Panne, panneDe, textePanne } from '../coeur/pannes';
import { Session } from '../coeur/session';
import { ActiviteLigne } from './activite-ligne';
import { Avis } from './avis';
import { Climat } from './climat';
import { Conseil } from './conseil';
import { Icone } from './icone';
import { Scene } from './scene';

/** Tableau de bord : bonjour et la scène, la pluie de la saison, le dernier conseil, puis le détail. */
@Component({
  selector: 'app-accueil',
  imports: [ActiviteLigne, Avis, Climat, Conseil, Icone, RouterLink, Scene],
  template: `
    <section class="heros">
      @if (tableau(); as t) {
        <p class="pastille lieu">
          <app-icone nom="repere" [taille]="20" />
          <span class="visuellement-cache">{{ i18n.t('tb_parcelle') }} :</span>
          <bdi dir="ltr"
            >{{ t.parcelle.latitude.toFixed(2) }}, {{ t.parcelle.longitude.toFixed(2) }}</bdi
          >
        </p>
      }
      <h1 tabindex="-1">
        {{ i18n.t('tb_bonjour', session.compte()?.nom ?? '') }}<span
          class="asterisque"
          aria-hidden="true"
          >✱</span
        >
      </h1>
      <app-scene class="scene" [prioritaire]="true" />
      <a routerLink="/assistant" class="bouton action">
        <app-icone nom="etincelle" class="accent" [plein]="true" />
        <span>{{ i18n.t('tb_question') }}</span>
        <app-icone nom="fleche" class="sens" />
      </a>
    </section>

    @if (panne(); as p) {
      <div class="pile etroit">
        <app-avis [alerte]="true">{{ i18n.t(textePanne(p)) }}</app-avis>
        <button id="reessayer" type="button" class="bouton clair" (click)="charger()">
          {{ i18n.t('retry') }}
        </button>
      </div>
    } @else if (tableau(); as t) {
      <div class="resume">
        <section class="carte tuile" id="saison">
          <img src="images/rain.webp" alt="" width="430" height="422" />
          <div>
            <h2>{{ i18n.t('tb_saison') }}</h2>
            @if (t.saisonEnCours; as s) {
              <p class="grand">{{ arrondi(s.pluieCumulee) }} {{ i18n.t('mm') }}</p>
              @if (s.normale !== null) {
                <p>{{ i18n.t('tb_normale', arrondi(s.normale)) }}</p>
              }
              @if (ecart(); as e) {
                <p class="ecart">
                  <span aria-hidden="true">{{ e.icone }}</span>
                  <strong>{{ i18n.t(e.cle, e.valeur) }}</strong>
                </p>
              }
            } @else {
              <p>{{ i18n.t('tb_pas_saison') }}</p>
            }
            @if (t.donneesJusquAu; as jour) {
              <p class="discret">{{ i18n.t('tb_jusquau', dateLongue(jour, i18n.langue())) }}</p>
            }
          </div>
        </section>
        <section class="carte tuile sombre">
          @if (t.dernieresRecommandations[0]; as c) {
            <img [src]="imageCulture(c.cultureConseillee)" alt="" width="430" height="400" />
            <div>
              <h2>{{ i18n.t('tb_dernier') }}</h2>
              <p class="grand">
                {{
                  c.cultureConseillee
                    ? nomCulture(c.cultureConseillee, i18n.langue())
                    : i18n.t('co_titre')
                }}
              </p>
              @if (c.dateSemis; as jour) {
                <p>
                  {{ i18n.t('co_semis') }} : {{ i18n.t('co_vers', dateLongue(jour, i18n.langue())) }}
                </p>
              }
              <p class="pastille provisoire">
                <app-icone nom="info" [taille]="18" /> {{ i18n.t('provisoire') }}
              </p>
            </div>
          } @else {
            <img src="images/ai-sprout.webp" alt="" width="407" height="409" />
            <div>
              <h2>{{ i18n.t('tb_dernier') }}</h2>
              <p>{{ i18n.t('tb_conseils_vide') }}</p>
            </div>
          }
        </section>
      </div>

      <div class="details">
        @if (t.climat.saisons.length) {
          <app-climat [saisons]="t.climat.saisons" [moyenne]="t.climat.pluieMoyenneSaison" />
        }
        <section class="pile">
          <h2>{{ i18n.t('tb_conseils') }}</h2>
          @for (c of t.dernieresRecommandations.slice(0, 3); track $index) {
            <app-conseil [conseil]="c" />
          } @empty {
            <app-avis>{{ i18n.t('tb_conseils_vide') }}</app-avis>
          }
        </section>
        <section class="pile">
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
      <p role="status" class="carte attente">
        <span class="sablier" aria-hidden="true"></span> {{ i18n.t('attente') }}
      </p>
    }
    <app-avis class="source">{{ i18n.t('tb_source') }}</app-avis>
  `,
  styleUrl: './accueil.css',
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
  protected readonly nomCulture = nomCulture;
  protected readonly imageCulture = imageCulture;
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
