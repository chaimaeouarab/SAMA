import { Component, inject, signal } from '@angular/core';
import { Router } from '@angular/router';
import { Langues } from '../coeur/langues';
import { Session } from '../coeur/session';

/** Demande une confirmation : sur un petit écran, le bouton se touche par erreur. */
@Component({
  selector: 'app-deconnexion',
  template: `
    @if (demande()) {
      <div class="carte pile" role="alert">
        <p>{{ i18n.t('deconnexion_q') }}</p>
        <button id="sortir" type="button" class="bouton" (click)="sortir()">
          {{ i18n.t('deconnexion') }}
        </button>
        <button id="rester" type="button" class="bouton clair" (click)="demande.set(false)">
          {{ i18n.t('cancel') }}
        </button>
      </div>
    } @else {
      <button id="deconnexion" type="button" class="bouton clair" (click)="demande.set(true)">
        {{ i18n.t('deconnexion') }}
      </button>
    }
  `,
})
export class Deconnexion {
  protected readonly i18n = inject(Langues);
  protected readonly demande = signal(false);
  private readonly session = inject(Session);
  private readonly routeur = inject(Router);

  protected sortir(): void {
    this.session.fermer();
    void this.routeur.navigateByUrl('/connexion');
  }
}
