import { Scene } from './scene';
import { Icone } from './icone';
import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { Api } from '../coeur/api';
import { nombre } from '../coeur/formats';
import { CleTexte, Langues } from '../coeur/langues';
import { Localisation, PositionErreur } from '../coeur/localisation';
import { panneDe, textePanne } from '../coeur/pannes';
import { Session } from '../coeur/session';
import { Avis } from './avis';
import { Deconnexion } from './deconnexion';

/** La maille NASA fait environ 50 km : avec un écart plus grand que la moitié, ce serait une autre région. */
const PRECISION_MAX_KM = 25;

/** Cadre large autour du Maroc, pour repérer un signe moins oublié. Un avertissement, jamais un refus. */
const auMaroc = (lat: number, lon: number) => lat > 20.5 && lat < 36.2 && lon > -17.5 && lon < -0.9;

/** Juste après l'inscription : expliquer, puis demander la position et charger les données NASA. */
@Component({
  selector: 'app-position',
  imports: [Scene, Icone, Avis, Deconnexion, FormsModule],
  template: `
    <app-scene class="survol" />
    <div class="duo">
      <div class="carte pile">
        <h1 tabindex="-1">
          {{ i18n.langue().rtl ? 'سلام' : 'Salam,' }}
          <bdi class="nom">{{ session.compte()?.nom }}</bdi>
        </h1>
        <p>{{ i18n.t('pos_titre') }}</p>
        <p>{{ i18n.t('pos_pourquoi') }}</p>
        <app-avis>{{ i18n.t('pos_prive') }}</app-avis>
        @if (erreur(); as e) {
          <app-avis [alerte]="true">{{ i18n.t(e.cle, ...e.valeurs) }}</app-avis>
        }
        <div role="status">
          @if (etape(); as cle) {
            @if (cle === 'pos_nasa') {
              <h2><bdi dir="ltr">NASA POWER</bdi></h2>
            }
            <progress
              style="width:100%;accent-color:var(--lime)"
              [attr.aria-label]="i18n.t(cle)"
            ></progress>
            <p class="carte">
              <span class="chargement" aria-hidden="true"></span> {{ i18n.t(cle) }}
            </p>
          }
        </div>
        @if (!etape()) {
          <p>{{ i18n.t('pos_dans_champ') }}</p>
          <button id="position" type="button" class="bouton" (click)="localiser()">
            <app-icone nom="repere" /> {{ i18n.t('pos_bouton') }}
          </button>
          <form class="carte" (ngSubmit)="ecrire()" novalidate>
            <h2>{{ i18n.t('pos_main') }}</h2>
            <span id="aide">{{ i18n.t('pos_main_aide') }}</span>
            <div class="champ">
              <label for="latitude">{{ i18n.t('latitude') }}</label>
              <input
                id="latitude"
                name="latitude"
                dir="ltr"
                autocomplete="off"
                aria-describedby="aide"
                [(ngModel)]="latitude"
              />
            </div>
            <div class="champ">
              <label for="longitude">{{ i18n.t('longitude') }}</label>
              <input
                id="longitude"
                name="longitude"
                dir="ltr"
                autocomplete="off"
                aria-describedby="aide"
                [(ngModel)]="longitude"
              />
            </div>
            <button id="ecrire" class="bouton clair">{{ i18n.t('pos_main_bouton') }}</button>
          </form>
          <app-deconnexion />
        }
      </div>
    </div>
  `,
})
export class Position {
  protected readonly i18n = inject(Langues);
  private readonly api = inject(Api);
  protected readonly session = inject(Session);
  private readonly localisation = inject(Localisation);
  private readonly routeur = inject(Router);

  protected readonly latitude = signal('');
  protected readonly longitude = signal('');
  protected readonly etape = signal<CleTexte | null>(null);
  protected readonly erreur = signal<{ cle: CleTexte; valeurs: number[] } | null>(null);
  /** La position hors du Maroc déjà signalée : le deuxième appui la confirme. */
  private signalee = '';

  protected async localiser(): Promise<void> {
    this.erreur.set(null);
    this.etape.set('pos_recherche');
    try {
      const p = await this.localisation.chercher();
      if (p.precisionKm > PRECISION_MAX_KM) {
        this.signaler('pos_web_imprecis', Math.round(p.precisionKm));
      } else {
        await this.enregistrer(p.latitude, p.longitude);
      }
    } catch (e) {
      const bloque = e instanceof PositionErreur && e.blocage === 'bloque';
      this.signaler(bloque ? 'pos_web_bloque' : 'pos_web_introuvable');
    }
  }

  protected async ecrire(): Promise<void> {
    const lat = nombre(this.latitude());
    const lon = nombre(this.longitude());
    if (lat === null || lon === null || Math.abs(lat) > 90 || Math.abs(lon) > 180) {
      this.signaler('pos_main_faux');
      return;
    }
    const position = `${lat} ${lon}`;
    if (!auMaroc(lat, lon) && this.signalee !== position) {
      this.signalee = position;
      this.signaler('pos_hors_maroc');
      return;
    }
    await this.enregistrer(lat, lon);
  }

  private async enregistrer(lat: number, lon: number): Promise<void> {
    this.erreur.set(null);
    this.etape.set('pos_nasa');
    try {
      // Si la réponse d'un premier essai s'est perdue, la parcelle existe déjà : pas de doublon.
      if ((await this.api.parcelles()).length === 0) await this.api.creerParcelle(lat, lon);
      this.session.marquerParcelle();
      await this.routeur.navigateByUrl('/');
    } catch (e) {
      this.signaler(textePanne(panneDe(e)));
    }
  }

  private signaler(cle: CleTexte, ...valeurs: number[]): void {
    this.etape.set(null);
    this.erreur.set({ cle, valeurs });
    scrollTo?.({ top: 0 });
  }
}
