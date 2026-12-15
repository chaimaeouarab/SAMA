import { Component, computed, inject, input, signal } from '@angular/core';
import { SaisonPluie } from '../coeur/api';
import { nomSaison } from '../coeur/formats';
import { Langues } from '../coeur/langues';

/** Une barre par saison depuis 1984, un trait pour la moyenne, et les mêmes chiffres en tableau. */
@Component({
  selector: 'app-climat',
  host: { class: 'carte' },
  template: `
    @let l = i18n.langue();
    <h2>{{ i18n.t('tb_climat', saisons()[0].anneeDebut) }}</h2>
    @if (moyenne() !== null) {
      <p>{{ i18n.t('tb_climat_aide', arrondi(moyenne()!)) }}</p>
    }
    <!-- Le tableau et les phrases plus bas disent la même chose à un lecteur d'écran. -->
    <div aria-hidden="true">
      @if (choisie(); as s) {
        <p class="valeur">
          <strong>{{ arrondi(s.pluie) }} {{ i18n.t('mm') }}</strong> ·
          {{ nomSaison(s.anneeDebut, l) }}
        </p>
      }
      <!-- Le temps se lit de gauche à droite, comme dans l'application mobile. -->
      <div
        class="barres"
        dir="ltr"
        (pointermove)="viser($event)"
        (pointerdown)="viser($event)"
        (pointerleave)="visee.set(null)"
      >
        @for (c of cases(); track c.annee) {
          <div class="case" [class.choisie]="c.annee === choisie()?.anneeDebut">
            @if (c.saison; as s) {
              <div class="barre" [style.height.%]="(100 * s.pluie) / haut()"></div>
            }
          </div>
        }
        @if (moyenne() !== null) {
          <div class="moyenne" [style.bottom.%]="(100 * moyenne()!) / haut()"></div>
        }
      </div>
      <div class="bornes" dir="ltr">
        <span>{{ nomSaison(saisons()[0].anneeDebut, l) }}</span>
        <span>{{ nomSaison(saisons().at(-1)!.anneeDebut, l) }}</span>
      </div>
      @if (moyenne() !== null) {
        <p><span class="trait"></span> {{ i18n.t('tb_trait') }}</p>
      }
    </div>
    <p>{{ i18n.t('tb_seche', nomSaison(seche().anneeDebut, l), arrondi(seche().pluie)) }}</p>
    <p>{{ i18n.t('tb_humide', nomSaison(humide().anneeDebut, l), arrondi(humide().pluie)) }}</p>
    <details>
      <summary>{{ i18n.t('tb_chiffres') }}</summary>
      <table>
        <thead>
          <tr>
            <th scope="col">{{ i18n.t('tb_col_saison') }}</th>
            <th scope="col">{{ i18n.t('tb_col_pluie') }}</th>
          </tr>
        </thead>
        <tbody>
          @for (c of recentesDAbord(); track c.annee) {
            <tr>
              <th scope="row">{{ nomSaison(c.annee, l) }}</th>
              <td>{{ c.saison ? arrondi(c.saison.pluie) : '–' }}</td>
            </tr>
          }
        </tbody>
      </table>
    </details>
  `,
  styles: `
    :host {
      display: block;
    }
    h2 {
      margin: 0 0 0.25rem;
    }
    p {
      margin: 0.25rem 0;
    }
    .valeur {
      margin-top: 0.75rem;
    }
    .valeur strong {
      font-size: 1.4rem;
    }
    .barres {
      position: relative;
      display: flex;
      height: 150px;
      border-bottom: 1px solid var(--secondary);
      touch-action: pan-y;
    }
    .case {
      flex: 1;
      display: flex;
      align-items: end;
      padding: 0 1px;
    }
    .barre {
      width: 100%;
      max-width: 24px;
      margin: 0 auto;
      border-radius: 4px 4px 0 0;
      background: #5b6b7c;
    }
    .choisie .barre {
      background: var(--lime);
      outline: 2px solid var(--ink);
    }
    .moyenne {
      position: absolute;
      inset-inline: 0;
      border-top: 2px solid var(--ink);
      pointer-events: none;
    }
    .trait {
      display: inline-block;
      width: 1.5rem;
      border-top: 2px solid var(--ink);
      vertical-align: middle;
    }
    .bornes {
      display: flex;
      justify-content: space-between;
    }
    summary {
      display: flex;
      align-items: center;
      min-height: 56px;
      color: var(--ink);
      font-weight: 700;
      cursor: pointer;
    }
    summary::before {
      content: '＋';
      margin-inline-end: 0.5rem;
    }
    [open] summary::before {
      content: '－';
    }
    table {
      width: 100%;
      border-collapse: collapse;
      font-variant-numeric: tabular-nums;
    }
    th,
    td {
      padding: 0.4rem 0;
      border-bottom: 1px solid var(--ligne);
      text-align: start;
    }
    tbody th {
      font-weight: 400;
    }
  `,
})
export class Climat {
  /** Au moins une saison. */
  readonly saisons = input.required<SaisonPluie[]>();
  readonly moyenne = input.required<number | null>();
  protected readonly i18n = inject(Langues);
  protected readonly nomSaison = nomSaison;
  protected readonly arrondi = Math.round;

  /** L'année montrée du doigt ou à la souris ; sinon la dernière saison. */
  protected readonly visee = signal<number | null>(null);
  protected readonly choisie = computed(
    () =>
      this.saisons().find((s) => s.anneeDebut === this.visee()) ?? this.saisons().at(-1) ?? null,
  );
  /** Une case par année : une saison incomplète laisse un vide, au lieu de décaler les autres. */
  protected readonly cases = computed(() => {
    const s = this.saisons();
    const debut = s[0].anneeDebut;
    return Array.from({ length: s.at(-1)!.anneeDebut - debut + 1 }, (_, i) => ({
      annee: debut + i,
      saison: s.find((x) => x.anneeDebut === debut + i) ?? null,
    }));
  });
  protected readonly recentesDAbord = computed(() => [...this.cases()].reverse());
  protected readonly haut = computed(() => Math.max(1, ...this.saisons().map((s) => s.pluie)));
  protected readonly seche = computed(() =>
    this.saisons().reduce((a, b) => (b.pluie < a.pluie ? b : a)),
  );
  protected readonly humide = computed(() =>
    this.saisons().reduce((a, b) => (b.pluie > a.pluie ? b : a)),
  );

  /** Toute la hauteur compte : une barre fait quelques pixels de large sur un téléphone. */
  protected viser(e: PointerEvent): void {
    const r = (e.currentTarget as HTMLElement).getBoundingClientRect();
    const cases = this.cases();
    const i = Math.floor(((e.clientX - r.left) / r.width) * cases.length);
    this.visee.set(cases[Math.min(Math.max(i, 0), cases.length - 1)].annee);
  }
}
