import { Injectable } from '@angular/core';

/** Joue un son entier. Séparé pour pouvoir tester sans haut-parleur. */
@Injectable({ providedIn: 'root' })
export class HautParleur {
  private readonly audio = new Audio();

  /** Se termine à la fin du son ou après [arreter]. */
  async jouer(adresse: string): Promise<void> {
    this.audio.src = adresse;
    const fin = new Promise<void>((ok, echec) => {
      this.audio.onended = this.audio.onpause = () => ok();
      this.audio.onerror = () => echec(new Error('son illisible'));
    });
    await Promise.all([this.audio.play(), fin]);
  }

  arreter(): void {
    this.audio.pause();
  }
}
