import { Component, input } from '@angular/core';
import { Icone } from './icone';

/** Icône + texte : jamais la couleur seule. */
@Component({
  selector: 'app-avis',
  imports: [Icone],
  host: { '[class.alerte]': 'alerte()', '[attr.role]': "alerte() ? 'alert' : null" },
  template: `<app-icone [nom]="alerte() ? 'alerte' : 'info'" />
    <p><ng-content /></p>`,
  styles: `
    :host {
      display: flex;
      gap: 0.75rem;
      padding: 0.9rem 1.1rem;
      border: 1px solid var(--ligne);
      border-radius: 16px;
      background: rgb(255 255 255 / 80%);
    }
    :host(.alerte) {
      border: 2px solid var(--error);
      background: #fbefed;
    }
    app-icone {
      margin-top: 0.1rem;
      color: var(--secondary);
    }
    :host(.alerte) app-icone {
      color: var(--error);
    }
    p {
      margin: 0;
    }
  `,
})
export class Avis {
  readonly alerte = input(false);
}
