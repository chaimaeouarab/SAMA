import { Component, inject } from '@angular/core';
import { Router } from '@angular/router';
import { Langues } from '../coeur/langues';
import { Session } from '../coeur/session';

@Component({
  selector: 'app-deconnexion',
  template: `<button type="button" class="bouton clair" (click)="sortir()">
    {{ i18n.t('deconnexion') }}
  </button>`,
})
export class Deconnexion {
  protected readonly i18n = inject(Langues);
  private readonly session = inject(Session);
  private readonly routeur = inject(Router);

  protected sortir(): void {
    this.session.fermer();
    void this.routeur.navigateByUrl('/connexion');
  }
}
