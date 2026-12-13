import { Component, ElementRef, effect, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { Langues } from './coeur/langues';
import { Reseau } from './coeur/reseau';
import { Session } from './coeur/session';
import { Avis } from './pages/avis';

/** Cadre commun : logo, langue, bandeau hors ligne, puis la page. */
@Component({
  selector: 'app-root',
  imports: [Avis, RouterLink, RouterLinkActive, RouterOutlet],
  template: `
    <header>
      <a routerLink="/" class="logo"><img src="logo.png" alt="SAMA" height="48" /></a>
      @if (i18n.choisie(); as l) {
        <a routerLink="/langue" class="bouton clair" [attr.aria-label]="titreLangue()">
          <span aria-hidden="true">🌐</span> {{ l.nom }}
        </a>
      }
    </header>
    @if (session.compte()?.aUneParcelle) {
      <nav>
        @for (p of pages; track p.url) {
          <a
            [routerLink]="p.url"
            routerLinkActive="ici"
            ariaCurrentWhenActive="page"
            [routerLinkActiveOptions]="{ exact: p.url === '/' }"
          >
            <span aria-hidden="true">{{ p.icone }}</span> {{ i18n.t(p.cle) }}
          </a>
        }
      </nav>
    }
    <main>
      @if (!reseau.enLigne()) {
        <app-avis [alerte]="true">{{ i18n.t('hors_ligne') }}</app-avis>
      }
      <router-outlet (activate)="annoncer()" />
    </main>
  `,
  styles: `
    header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 1rem;
      padding: 0.6rem max(1rem, calc((100% - 60rem) / 2));
      background: #fff;
      border-bottom: 2px solid var(--ligne);
    }
    .logo {
      display: inline-flex;
      align-items: center;
      min-height: 56px;
    }
    nav {
      display: flex;
      gap: 0.5rem;
      padding: 0 max(1rem, calc((100% - 60rem) / 2));
      background: #fff;
      border-bottom: 2px solid var(--ligne);
    }
    nav a {
      display: inline-flex;
      align-items: center;
      gap: 0.5rem;
      min-height: 56px;
      padding: 0 1rem;
      border-bottom: 4px solid transparent;
      color: var(--vert);
      font-weight: 700;
      text-decoration: none;
    }
    /* Téléphone : l'icône au-dessus du mot, pour que les cinq pages tiennent. */
    @media (max-width: 40rem) {
      nav {
        flex-wrap: wrap;
        gap: 0;
        padding: 0;
      }
      nav a {
        flex: 1 1 auto;
        flex-direction: column;
        justify-content: center;
        gap: 0;
        padding: 0.3rem 0.1rem;
        font-size: 1rem;
        font-weight: 600;
      }
    }
    nav a.ici {
      border-bottom-color: var(--vert);
    }
    main {
      max-width: 62rem;
      margin: 0 auto;
      padding: 1.5rem 1rem 3rem;
    }
    app-avis {
      margin-bottom: 1rem;
    }
  `,
})
export class App {
  protected readonly i18n = inject(Langues);
  protected readonly reseau = inject(Reseau);
  protected readonly session = inject(Session);
  protected readonly pages = [
    { url: '/', icone: '🏠', cle: 'n_accueil' },
    { url: '/assistant', icone: '💬', cle: 'n_assistant' },
    { url: '/activites', icone: '🚜', cle: 'n_activites' },
    { url: '/historique', icone: '🕘', cle: 'n_historique' },
    { url: '/compte', icone: '👤', cle: 'n_reglages' },
  ] as const;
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
