import { Component, inject, signal } from '@angular/core';
import { Scene } from './scene';
import { Router } from '@angular/router';
import { LANGUES, Langue, Langues } from '../coeur/langues';

/** Première page : chaque langue est écrite dans sa propre écriture. */
@Component({
  selector: 'app-choix-langue',
  imports: [Scene],
  template: `
    @if (intro()) {
      <div class="intro">
        <app-scene class="survol" />
        <h1>Du ciel à la terre</h1>
        <p lang="ary" dir="rtl">من السما للأرض ديالك</p>
        <button class="bouton" type="button" (click)="intro.set(false)">
          Commencer · <span lang="ary" dir="rtl">بدا</span>
        </button>
      </div>
    } @else {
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
    }
  `,
  styles: `
    :host {
      display: block;
      max-width: 48rem;
      margin: 6vh auto;
    }
    h1 {
      margin-bottom: 2rem;
    }
    h1 span + span {
      font-size: 1.25rem;
      margin-top: 0.6rem;
    }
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
      min-height: 60px;
      border: 2px solid var(--ligne);
      color: var(--ink);
      font: inherit;
      font-size: 1.1rem;
      font-weight: 550;
      cursor: pointer;
    }
    button:hover,
    button[aria-current] {
      background: #205133;
      border-color: var(--ink);
    }
  `,
})
export class ChoixLangue {
  protected readonly i18n = inject(Langues);
  protected readonly intro = signal(!inject(Langues).choisie());
  protected readonly langues = LANGUES;
  private readonly routeur = inject(Router);

  protected choisir(l: Langue): void {
    this.i18n.choisir(l);
    void this.routeur.navigateByUrl('/');
  }
}
