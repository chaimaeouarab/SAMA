import { Component, ElementRef, effect, inject } from '@angular/core';
import { Router, RouterLink, RouterOutlet } from '@angular/router';
import { Langues } from './coeur/langues';
import { Reseau } from './coeur/reseau';
import { Session } from './coeur/session';
import { Avis } from './pages/avis';

/** Cadre commun : logo, langue, bandeau hors ligne, puis la page. */
@Component({
  selector: 'app-root',
  imports: [Avis, RouterLink, RouterOutlet],
  template: `
    <header>
      <a routerLink="/" class="logo"><img src="logo.png" alt="SAMA" height="48" /></a>
      @if (i18n.choisie(); as l) {
        <a routerLink="/langue" class="bouton clair" [attr.aria-label]="titreLangue()">
          <span aria-hidden="true">🌐</span> {{ l.nom }}
        </a>
      }
    </header>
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
  private readonly racine: HTMLElement = inject(ElementRef).nativeElement;
  private premiere = true;

  constructor() {
    const session = inject(Session);
    const routeur = inject(Router);
    // Jeton refusé pendant une visite : la page de connexion l'explique.
    effect(() => {
      if (session.expiree()) void routeur.navigateByUrl('/connexion');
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
