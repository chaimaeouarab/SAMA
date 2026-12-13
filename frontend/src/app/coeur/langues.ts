import { DOCUMENT, Injectable, computed, effect, inject, signal } from '@angular/core';
import textes from '../../../../textes/interface.json';

export const LANGUES = [
  { code: 'dar', nom: 'الدارجة', html: 'ary', api: 'DARIJA', rtl: true },
  { code: 'ar', nom: 'العربية', html: 'ar', api: 'ARABE', rtl: true },
  { code: 'en', nom: 'English', html: 'en', api: 'ANGLAIS', rtl: false },
  { code: 'fr', nom: 'Français', html: 'fr', api: 'FRANCAIS', rtl: false },
] as const;

export type Langue = (typeof LANGUES)[number];
/** Une clé absente de textes/interface.json est une erreur de compilation. */
export type CleTexte = keyof typeof textes;

const CLE = 'sama.langue';

/** La langue choisie et les textes partagés avec l'application mobile. */
@Injectable({ providedIn: 'root' })
export class Langues {
  private readonly document = inject(DOCUMENT);

  /** Null tant que la personne n'a pas choisi. */
  readonly choisie = signal<Langue | null>(
    LANGUES.find((l) => l.code === localStorage.getItem(CLE)) ?? null,
  );
  readonly langue = computed<Langue>(() => this.choisie() ?? LANGUES[2]);

  constructor() {
    effect(() => {
      const racine = this.document.documentElement;
      racine.lang = this.langue().html;
      racine.dir = this.langue().rtl ? 'rtl' : 'ltr';
    });
  }

  choisir(l: Langue): void {
    localStorage.setItem(CLE, l.code);
    this.choisie.set(l);
  }

  /** Les « %s » sont remplis dans l'ordre. */
  t(cle: CleTexte, ...valeurs: (string | number)[]): string {
    // Une fonction de remplacement : un « $ » dans un nom resterait un « $ ».
    return valeurs.reduce<string>(
      (s, v) => s.replace('%s', () => String(v)),
      textes[cle][this.langue().code],
    );
  }
}
