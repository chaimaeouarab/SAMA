import { Injectable, signal } from '@angular/core';

/** Joue un son entier. Séparé pour pouvoir tester sans haut-parleur. */
@Injectable({ providedIn: 'root' })
export class HautParleur {
  private audio = new Audio();
  readonly progression = signal(0);
  private reprise = 0;

  pause(): void {
    this.reprise = this.audio.currentTime;
    this.audio.pause();
  }

  /** Se termine à la fin du son ou après [arreter]. */
  async jouer(adresse: string, volume: number, vitesse: number): Promise<void> {
    const audio = (this.audio = new Audio(adresse));
    audio.currentTime = this.reprise;
    this.reprise = 0;
    audio.ontimeupdate = () => {
      if (audio === this.audio && audio.duration)
        this.progression.set(audio.currentTime / audio.duration);
    };
    this.audio.volume = volume;
    // Une nouvelle adresse remet la vitesse à « defaultPlaybackRate ».
    this.audio.defaultPlaybackRate = this.audio.playbackRate = vitesse;
    const fin = new Promise<void>((ok, echec) => {
      this.audio.onended = this.audio.onpause = () => ok();
      this.audio.onerror = () => echec(new Error('son illisible'));
    });
    await Promise.all([this.audio.play(), fin]);
  }

  arreter(): void {
    this.reprise = 0;
    this.progression.set(0);
    this.audio.pause();
  }
}
