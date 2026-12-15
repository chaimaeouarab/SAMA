import { Icone } from './icone';
import { Component, ElementRef, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { Api } from '../coeur/api';
import { chiffresLatins, sansEspaces } from '../coeur/formats';
import { Langues } from '../coeur/langues';
import { Panne, panneDe, textePanne } from '../coeur/pannes';
import { Session } from '../coeur/session';
import { Avis } from './avis';

/** Première page après la langue : créer un compte ou se connecter. */
@Component({
  selector: 'app-connexion',
  imports: [Icone, Avis, FormsModule],
  styles: `
    .lien {
      background: transparent;
      min-height: 56px;
      color: var(--lime);
      border: 0;
      font: inherit;
      text-decoration: underline;
      cursor: pointer;
    }
  `,
  template: `
    <div class="duo">
      <div class="carte pile">
        <h1 tabindex="-1">{{ i18n.t(inscription() ? 'creer_compte' : 'se_connecter') }}</h1>
        @if (session.expiree() && !panne()) {
          <app-avis>{{ i18n.t('session_finie') }}</app-avis>
        }
        <form class="carte" (ngSubmit)="valider()" novalidate>
          @if (inscription()) {
            <div class="champ">
              <label for="nom">{{ i18n.t('nom') }}</label>
              <input
                id="nom"
                name="nom"
                autocomplete="name"
                maxlength="100"
                [(ngModel)]="nom"
                [attr.aria-invalid]="faux().nom"
                aria-describedby="nom-erreur"
              />
              <small id="nom-erreur" class="erreur">
                @if (faux().nom) {
                  <app-icone nom="alerte" [taille]="18" /> {{ i18n.t('nom_vide') }}
                }
              </small>
            </div>
          }
          <div class="champ">
            <label for="telephone">{{ i18n.t('telephone') }}</label>
            <!-- Un numéro se lit de gauche à droite, même en arabe. -->
            <input
              id="telephone"
              name="telephone"
              type="tel"
              dir="ltr"
              autocomplete="tel"
              [(ngModel)]="telephone"
              [attr.aria-invalid]="faux().telephone"
              aria-describedby="telephone-erreur"
            />
            <small id="telephone-erreur" class="erreur">
              @if (faux().telephone) {
                <app-icone nom="alerte" [taille]="18" /> {{ i18n.t('tel_faux') }}
              }
            </small>
          </div>
          <div class="champ">
            <label for="motDePasse">{{ i18n.t('mot_de_passe') }}</label>
            <input
              id="motDePasse"
              name="motDePasse"
              [type]="visible() ? 'text' : 'password'"
              [attr.autocomplete]="inscription() ? 'new-password' : 'current-password'"
              maxlength="100"
              [(ngModel)]="motDePasse"
              [attr.aria-invalid]="faux().motDePasse"
              aria-describedby="mdp-aide mdp-erreur"
            />
            <small id="mdp-aide">
              @if (inscription()) {
                {{ i18n.t('mdp_aide') }}
              }
            </small>
            <small id="mdp-erreur" class="erreur">
              @if (faux().motDePasse) {
                <app-icone nom="alerte" [taille]="18" /> {{ i18n.t('mdp_court') }}
              }
            </small>
            <button type="button" class="bouton clair" (click)="visible.set(!visible())">
              {{ i18n.t(visible() ? 'mdp_cacher' : 'mdp_voir') }}
            </button>
          </div>
          @if (texte(); as cle) {
            <app-avis [alerte]="true">{{ i18n.t(cle) }}</app-avis>
          }
          <button id="valider" class="bouton" [disabled]="enCours()">
            {{ i18n.t(enCours() ? 'attente' : inscription() ? 'creer_compte' : 'se_connecter') }}
          </button>
        </form>
        <button id="changer" type="button" class="lien" [disabled]="enCours()" (click)="changer()">
          {{ i18n.t(inscription() ? 'se_connecter' : 'creer_compte') }}
        </button>
        <app-avis>{{ i18n.t('re_apropos') }}</app-avis>
      </div>
    </div>
  `,
})
export class Connexion {
  protected readonly i18n = inject(Langues);
  protected readonly session = inject(Session);
  private readonly api = inject(Api);
  private readonly routeur = inject(Router);
  private readonly racine: HTMLElement = inject(ElementRef).nativeElement;

  protected readonly nom = signal('');
  protected readonly telephone = signal('');
  protected readonly motDePasse = signal('');
  private readonly numero = computed(() =>
    sansEspaces(chiffresLatins(this.telephone())).replace(/[.-]/g, ''),
  );

  protected readonly inscription = signal(false);
  protected readonly visible = signal(false);
  protected readonly enCours = signal(false);
  protected readonly panne = signal<Panne | null>(null);
  protected readonly texte = computed(() => {
    const p = this.panne();
    return p && textePanne(p);
  });

  /** Les erreurs apparaissent après le premier essai, pas pendant la première saisie. */
  private readonly essaye = signal(false);
  protected readonly faux = computed(() => ({
    nom: this.essaye() && this.inscription() && !this.nom().trim(),
    telephone: this.essaye() && !/^\+?[0-9]{9,15}$/.test(this.numero()),
    motDePasse: this.essaye() && this.motDePasse().length < 6,
  }));

  protected changer(): void {
    this.inscription.update((v) => !v);
    this.panne.set(null);
    this.essaye.set(false);
  }

  protected async valider(): Promise<void> {
    if (this.enCours()) return;
    this.essaye.set(true);
    const premier = Object.entries(this.faux()).find(([, faux]) => faux);
    if (premier) {
      this.racine.querySelector<HTMLElement>(`#${premier[0]}`)?.focus();
      return;
    }
    this.enCours.set(true);
    this.panne.set(null);
    try {
      this.session.ouvrir(
        this.inscription()
          ? await this.api.inscrire(this.nom().trim(), this.numero(), this.motDePasse())
          : await this.api.connecter(this.numero(), this.motDePasse()),
      );
      await this.routeur.navigateByUrl('/');
    } catch (e) {
      this.panne.set(panneDe(e));
    } finally {
      this.enCours.set(false);
    }
  }
}
