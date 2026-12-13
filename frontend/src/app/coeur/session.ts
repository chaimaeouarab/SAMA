import { Injectable, computed, signal } from '@angular/core';

export interface Compte {
  jeton: string;
  nom: string;
  telephone: string;
  aUneParcelle: boolean;
}

const CLE = 'sama.compte';

function lire(): Compte | null {
  try {
    return JSON.parse(sessionStorage.getItem(CLE) ?? 'null') as Compte | null;
  } catch {
    return null;
  }
}

/** Le compte connecté. Oublié quand l'onglet se ferme : un ordinateur est souvent partagé. */
@Injectable({ providedIn: 'root' })
export class Session {
  private readonly etat = signal<Compte | null>(lire());
  readonly compte = this.etat.asReadonly();
  readonly jeton = computed(() => this.etat()?.jeton ?? null);

  /** Vrai quand le serveur a refusé un ancien jeton : la page de connexion l'explique. */
  readonly expiree = signal(false);

  ouvrir(c: Compte): void {
    sessionStorage.setItem(CLE, JSON.stringify(c));
    this.expiree.set(false);
    this.etat.set(c);
  }

  marquerParcelle(aUneParcelle = true): void {
    const c = this.etat();
    if (c) this.ouvrir({ ...c, aUneParcelle });
  }

  fermer(): void {
    sessionStorage.removeItem(CLE);
    this.etat.set(null);
  }

  /** [jeton] : celui qui a été refusé. Une vieille réponse ne ferme pas une nouvelle session. */
  expirer(jeton: string): void {
    if (this.jeton() !== jeton) return;
    this.fermer();
    this.expiree.set(true);
  }
}
