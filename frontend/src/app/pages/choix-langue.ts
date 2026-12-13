import { Component, inject } from '@angular/core';
import { Router } from '@angular/router';
import { LANGUES, Langue, Langues } from '../coeur/langues';

/** Première page : chaque langue est écrite dans sa propre écriture. */
@Component({
  selector: 'app-choix-langue',
  template: `
    <h1 tabindex="-1">
      <span lang="ary" dir="rtl">اختار اللغة ديالك</span>
      <span lang="fr">Choisissez votre langue</span>
      <span lang="en">Choose your language</span>
    </h1>
    <ul>
      @for (l of langues; track l.code) {
        <li>
          <button
            type="button"
            class="carte"
            [lang]="l.html"
            [dir]="l.rtl ? 'rtl' : 'ltr'"
            [attr.aria-current]="l === i18n.choisie() ? 'true' : null"
            (click)="choisir(l)"
          >
            {{ l.nom }}
            @if (l === i18n.choisie()) {
              <span aria-hidden="true">✓</span>
            }
          </button>
        </li>
      }
    </ul>
  `,
  styles: `
    h1 span {
      display: block;
      text-align: center;
    }
    ul {
      list-style: none;
      margin: 0;
      padding: 0;
      display: grid;
      gap: 1rem;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 20rem), 1fr));
    }
    button {
      display: flex;
      justify-content: space-between;
      align-items: center;
      width: 100%;
      min-height: 84px;
      border: 2px solid var(--teinte);
      color: var(--vert);
      font: inherit;
      font-size: 1.5rem;
      font-weight: 800;
      cursor: pointer;
    }
    button:hover,
    button[aria-current] {
      border-color: var(--vert);
    }
  `,
})
export class ChoixLangue {
  protected readonly i18n = inject(Langues);
  protected readonly langues = LANGUES;
  private readonly routeur = inject(Router);

  protected choisir(l: Langue): void {
    this.i18n.choisir(l);
    void this.routeur.navigateByUrl('/');
  }
}
