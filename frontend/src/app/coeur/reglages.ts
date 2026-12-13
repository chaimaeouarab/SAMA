import { Injectable, signal } from '@angular/core';

const CLE = 'sama.voix';
const DEFAUT = { volume: 0.8, vitesse: 1 };

function lire(): typeof DEFAUT {
  try {
    const r = JSON.parse(localStorage.getItem(CLE) ?? '{}') as Partial<typeof DEFAUT>;
    const entre = (v: unknown, min: number, max: number, defaut: number) =>
      typeof v === 'number' && v >= min && v <= max ? v : defaut;
    return {
      volume: entre(r.volume, 0, 1, DEFAUT.volume),
      vitesse: entre(r.vitesse, 0.7, 1.3, DEFAUT.vitesse),
    };
  } catch {
    return DEFAUT;
  }
}

/** Volume (0 à 1) et vitesse (0,7 à 1,3) de la voix, gardés sur cet appareil. */
@Injectable({ providedIn: 'root' })
export class Reglages {
  private readonly etat = signal(lire());
  readonly voix = this.etat.asReadonly();

  changer(r: Partial<typeof DEFAUT>): void {
    this.etat.update((e) => ({ ...e, ...r }));
    localStorage.setItem(CLE, JSON.stringify(this.etat()));
  }
}
