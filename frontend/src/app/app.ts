import { Component, ElementRef, effect, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { Langues } from './coeur/langues';
import { Reseau } from './coeur/reseau';
import { Session } from './coeur/session';
import { Avis } from './pages/avis';
import { Icone } from './pages/icone';

/**
 * Cadre commun : logo, quatre onglets, langue et compte, bandeau hors ligne, puis la page.
 * Sur un téléphone, les quatre onglets passent en bas de l'écran.
 */
@Component({
  selector: 'app-root',
  imports: [Avis, Icone, RouterLink, RouterLinkActive, RouterOutlet],
  template: `
    <header>
      <a routerLink="/" class="logo">
        <img src="v4/sama.svg" alt="SAMA" width="142" height="40" />
      </a>
      @if (avecOnglets()) {
        <nav class="onglets" [attr.aria-label]="i18n.t('n_menu')">
          @for (p of pages; track p.url) {
            <a
              [routerLink]="p.url"
              routerLinkActive="ici"
              ariaCurrentWhenActive="page"
              [routerLinkActiveOptions]="{ exact: p.url === '/' }"
            >
              <app-icone [nom]="p.icone" [taille]="22" />
              <span>{{ i18n.t(p.cle) }}</span>
            </a>
          }
        </nav>
      }
      <div class="outils">
        @if (i18n.choisie(); as l) {
          <a
            routerLink="/langue"
            class="langue"
            [attr.aria-label]="titreLangue()"
            [title]="titreLangue()"
          >
            <app-icone nom="globe" [taille]="20" />
            <span [lang]="l.html">{{ l.nom }}</span>
          </a>
        }
        @if (avecOnglets()) {
          <a
            routerLink="/compte"
            routerLinkActive="ici"
            ariaCurrentWhenActive="page"
            class="avatar"
            [attr.aria-label]="i18n.t('n_reglages')"
            [title]="i18n.t('n_reglages')"
          >
            <app-icone nom="personne" /><span>{{ i18n.t('n_reglages') }}</span>
          </a>
        }
      </div>
    </header>
    <main [class.avec-barre]="avecOnglets()">
      @if (!reseau.enLigne()) {
        <app-avis [alerte]="true">{{ i18n.t('hors_ligne') }}</app-avis>
      }
      <router-outlet (activate)="annoncer()" />
    </main>
  `,
  styleUrl: './app.css',
})
export class App {
  protected readonly i18n = inject(Langues);
  protected readonly reseau = inject(Reseau);
  protected readonly session = inject(Session);
  protected readonly pages = [
    { url: '/', icone: 'accueil', cle: 'n_accueil' },
    { url: '/assistant', icone: 'etincelle', cle: 'n_assistant' },
    { url: '/activites', icone: 'pousse', cle: 'n_activites' },
    { url: '/historique', icone: 'horloge', cle: 'n_historique' },
  ] as const;
  protected readonly avecOnglets = () => this.session.compte()?.aUneParcelle === true;
  private readonly racine: HTMLElement = inject(ElementRef).nativeElement;
  private premiere = true;

  constructor() {
    const routeur = inject(Router);
    // Jeton refusé pendant une visite : la page de connexion l'explique.
    effect(() => {
      if (this.session.expiree()) void routeur.navigateByUrl('/connexion');
    });
  }

  protected titreLangue(): string {
    return `${this.i18n.t('change_language')} : ${this.i18n.langue().nom}`;
  }

  /** Après un changement de page, le lecteur d'écran lit le titre de la nouvelle page. */
  protected annoncer(): void {
    if (this.premiere) {
      this.premiere = false;
      return;
    }
    setTimeout(() => this.racine.querySelector<HTMLElement>('h1')?.focus());
  }
}
