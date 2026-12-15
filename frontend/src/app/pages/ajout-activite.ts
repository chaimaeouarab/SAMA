import { Icone } from './icone';
import { Component, computed, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { Api, TypeActivite } from '../coeur/api';
import { CULTURES } from '../coeur/cultures';
import { jourLocal, nombre } from '../coeur/formats';
import { CleTexte, Langues } from '../coeur/langues';
import { panneDe, textePanne } from '../coeur/pannes';
import { ICONES, UNITES } from './activite-ligne';
import { Avis } from './avis';

@Component({
  selector: 'app-ajout-activite',
  imports: [Icone, Avis, FormsModule, RouterLink],
  template: `
    <div class="etroit pile">
      @if (!integre()) {
        <h1 tabindex="-1">{{ i18n.t('ac_ajouter') }}</h1>
      }
      <form class="carte" (ngSubmit)="enregistrer()" novalidate>
        <fieldset>
          <legend>{{ i18n.t('ac_quoi') }}</legend>
          @for (t of types; track t.code) {
            <label class="choix">
              <input type="radio" name="type" [value]="t.code" [(ngModel)]="type" />
              <app-icone [nom]="t.icone" />
              {{ i18n.t(t.cle) }}
            </label>
          }
        </fieldset>
        <div class="champ">
          <label for="culture">{{ i18n.t('ac_culture') }}</label>
          <select id="culture" name="culture" [(ngModel)]="culture">
            <option value="">{{ i18n.t('ac_choisir') }}</option>
            @for (c of cultures; track c.id) {
              <option [value]="c.id">{{ c.names[i18n.langue().code] }}</option>
            }
          </select>
        </div>
        <div class="champ">
          <label for="date">{{ i18n.t('ac_quand') }}</label>
          <input id="date" name="date" type="date" [max]="aujourdhui" [(ngModel)]="date" />
        </div>
        @if (unite(); as u) {
          <div class="champ">
            <label for="quantite">{{ i18n.t('ac_quantite', i18n.t(u)) }}</label>
            <input
              id="quantite"
              name="quantite"
              inputmode="decimal"
              dir="ltr"
              autocomplete="off"
              [(ngModel)]="quantite"
            />
          </div>
        }
        <div class="champ">
          <label for="note">{{ i18n.t('ac_note') }}</label>
          <input
            id="note"
            name="note"
            dir="auto"
            maxlength="500"
            autocomplete="off"
            [(ngModel)]="note"
          />
        </div>
        @if (erreur(); as cle) {
          <app-avis [alerte]="true">{{ i18n.t(cle) }}</app-avis>
        }
        <button id="enregistrer" class="bouton" [disabled]="enCours()">
          {{ i18n.t(enCours() ? 'attente' : 'ac_enregistrer') }}
        </button>
      </form>
      @if (!integre()) {
        <a routerLink="/activites" class="bouton clair">{{ i18n.t('cancel') }}</a>
      }
    </div>
  `,
  styles: `
    .choix {
      flex-wrap: wrap;
      justify-content: center;
    }
    fieldset {
      min-width: 0;
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(9rem, 1fr));
      gap: 0.6rem;
      margin: 0;
      padding: 0;
      border: 0;
    }
    legend {
      margin-bottom: 0.35rem;
      padding: 0;
      font-weight: 700;
    }
    .choix {
      display: flex;
      align-items: center;
      gap: 0.5rem;
      min-height: 56px;
      padding: 0.5rem 0.9rem;
      border: 2px solid var(--ligne);
      border-radius: 16px;
      cursor: pointer;
    }
    .choix:has(:checked) {
      border-color: var(--ink);
      background: #205133;
      font-weight: 700;
    }
    .choix input {
      width: 1.3rem;
      height: 1.3rem;
      accent-color: var(--ink);
    }
  `,
})
export class AjoutActivite {
  readonly integre = input(false);
  readonly ajoute = output<void>();
  protected readonly i18n = inject(Langues);
  private readonly api = inject(Api);
  private readonly routeur = inject(Router);

  protected readonly types = (Object.keys(ICONES) as TypeActivite[]).map((code) => ({
    code,
    icone: ICONES[code],
    cle: `ac_${code}` as CleTexte,
  }));
  protected readonly cultures = CULTURES;
  protected readonly aujourdhui = jourLocal(new Date());

  protected readonly type = signal<TypeActivite>('SEMIS');
  protected readonly culture = signal('');
  protected readonly date = signal(this.aujourdhui);
  protected readonly quantite = signal('');
  protected readonly note = signal('');
  protected readonly unite = computed(() => UNITES[this.type()]);
  protected readonly enCours = signal(false);
  protected readonly erreur = signal<CleTexte | null>(null);

  protected async enregistrer(): Promise<void> {
    if (this.enCours()) return;
    const avecQuantite = this.unite() !== null && this.quantite().trim() !== '';
    const quantite = avecQuantite ? nombre(this.quantite()) : null;
    this.erreur.set(this.verifier(avecQuantite, quantite));
    if (this.erreur()) return;
    this.enCours.set(true);
    try {
      await this.api.ajouterActivite({
        type: this.type(),
        cultureCode: this.culture(),
        date: this.date(),
        quantite,
        note: this.note().trim() || null,
      });
      if (this.integre()) {
        this.note.set('');
        this.quantite.set('');
        this.ajoute.emit();
        return;
      }
      await this.routeur.navigateByUrl('/activites', { state: { enregistree: true } });
    } catch (e) {
      this.erreur.set(textePanne(panneDe(e)));
    } finally {
      this.enCours.set(false);
    }
  }

  private verifier(avecQuantite: boolean, quantite: number | null): CleTexte | null {
    if (!this.culture()) return 'ac_manque_culture';
    // Le champ date peut être vidé, ou recevoir au clavier une date après aujourd'hui.
    if (!this.date() || this.date() > this.aujourdhui) return 'ac_date_fausse';
    if (avecQuantite && (quantite === null || quantite < 0)) return 'ac_quantite_faux';
    return null;
  }
}
