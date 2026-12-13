import { Injectable, signal } from '@angular/core';

@Injectable({ providedIn: 'root' })
export class Reseau {
  readonly enLigne = signal(navigator.onLine);

  constructor() {
    addEventListener('online', () => this.enLigne.set(true));
    addEventListener('offline', () => this.enLigne.set(false));
  }
}
