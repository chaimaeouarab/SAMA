import { signal } from '@angular/core';
import type { PageDe } from './api';
import { Panne, panneDe } from './pannes';

/** Une liste chargée page par page. */
export class Liste<T extends { id: number }> {
  /** Null avant la première réponse. */
  readonly elements = signal<T[] | null>(null);
  readonly complete = signal(false);
  readonly enCours = signal(false);
  readonly panne = signal<Panne | null>(null);
  private page = 0;

  constructor(private readonly lire: (page: number) => Promise<PageDe<T>>) {
    void this.suite();
  }

  async suite(): Promise<void> {
    if (this.enCours() || this.complete()) return;
    this.enCours.set(true);
    this.panne.set(null);
    try {
      const p = await this.lire(this.page);
      const deja = this.elements() ?? [];
      // Un ajout entre deux pages décale la suite : le même élément peut revenir.
      const connus = new Set(deja.map((e) => e.id));
      this.elements.set([...deja, ...p.content.filter((e) => !connus.has(e.id))]);
      this.complete.set(p.last);
      this.page++;
    } catch (e) {
      this.panne.set(panneDe(e));
    } finally {
      this.enCours.set(false);
    }
  }
}
