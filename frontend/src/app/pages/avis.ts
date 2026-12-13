import { Component, input } from '@angular/core';

/** Icône + texte : jamais la couleur seule. */
@Component({
  selector: 'app-avis',
  host: { '[class.alerte]': 'alerte()', '[attr.role]': "alerte() ? 'alert' : null" },
  template: `<span aria-hidden="true">{{ alerte() ? '⚠' : 'ℹ' }}</span>
    <p><ng-content /></p>`,
  styles: `
    :host {
      display: flex;
      gap: 0.75rem;
      padding: 0.9rem 1rem;
      border-radius: 16px;
      background: var(--teinte);
    }
    :host(.alerte) {
      background: #fbede4;
    }
    span {
      color: var(--vert);
      font-size: 1.3rem;
      line-height: 1.2;
    }
    :host(.alerte) span {
      color: var(--danger);
    }
    p {
      margin: 0;
    }
  `,
})
export class Avis {
  readonly alerte = input(false);
}
