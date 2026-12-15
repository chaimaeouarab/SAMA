import { Component, DestroyRef, ElementRef, inject, input, signal } from '@angular/core';
import { DOCUMENT } from '@angular/common';
import { Langues } from '../coeur/langues';

/**
 * La ferme qui flotte, deux nuages et le satellite (SAMA-DESIGN-KIT/ANIMATIONS.md).
 * Purement décorative : ignorée par le lecteur d'écran et la souris, sauf le bouton pause.
 * Immobile si l'appareil demande moins d'animations, économise ses données, ou est très lent.
 */
@Component({
  selector: 'app-scene',
  host: {
    '[class.immobile]': 'immobile()',
    '[class.cachee]': 'cachee()',
    '(pointermove)': 'suivre($event)',
    '(pointerleave)': 'decalage.set(null)',
  },
  template: `
    <div
      class="parallaxe"
      aria-hidden="true"
      [style.transform]="decalage() ? 'translate(' + decalage()!.x + 'px,' + decalage()!.y + 'px)' : null"
    >
      <img class="nuage n1" src="images/cloud-01.webp" alt="" width="386" height="349" />
      <img class="nuage n2" src="images/cloud-02.webp" alt="" width="440" height="325" />
      <svg class="orbite" viewBox="0 0 100 24" preserveAspectRatio="none">
        <ellipse cx="50" cy="12" rx="29" ry="5" />
      </svg>
      <div class="ombre"></div>
      <img
        class="ferme"
        src="images/floating-farm.webp"
        alt=""
        width="1200"
        height="600"
        [attr.fetchpriority]="prioritaire() ? 'high' : null"
      />
      <img class="satellite" src="images/satellite.webp" alt="" width="429" height="361" />
    </div>
    @if (!reduit && !faible) {
      <button
        type="button"
        class="pause"
        [attr.aria-pressed]="arretee()"
        [attr.aria-label]="i18n.t(arretee() ? 'anim_reprendre' : 'anim_pause')"
        [title]="i18n.t(arretee() ? 'anim_reprendre' : 'anim_pause')"
        (click)="arretee.set(!arretee())"
      >
        <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
          @if (arretee()) {
            <path d="M7 4v16l13-8z" fill="currentColor" />
          } @else {
            <path d="M7 4h3v16H7zM14 4h3v16h-3z" fill="currentColor" />
          }
        </svg>
      </button>
    }
  `,
  styleUrl: './scene.css',
})
export class Scene {
  /** Vrai pour l'image principale de la page : chargée en premier. */
  readonly prioritaire = input(false);
  protected readonly i18n = inject(Langues);
  protected readonly decalage = signal<{ x: number; y: number } | null>(null);
  protected readonly arretee = signal(false);
  protected readonly cachee = signal(false);
  private readonly racine: HTMLElement = inject(ElementRef).nativeElement;

  protected readonly reduit = globalThis.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false;
  /** Économie de données ou appareil à 2 cœurs : pas de mouvement continu. */
  protected readonly faible =
    (navigator as Navigator & { connection?: { saveData?: boolean } }).connection?.saveData ===
      true || (navigator.hardwareConcurrency ?? 8) <= 2;
  private readonly finePointe = globalThis.matchMedia?.('(pointer: fine)').matches ?? false;
  protected readonly immobile = () => this.reduit || this.faible || this.arretee();

  constructor() {
    // Onglet caché : les animations s'arrêtent.
    const document = inject(DOCUMENT);
    const changer = () => this.cachee.set(document.hidden);
    document.addEventListener('visibilitychange', changer);
    inject(DestroyRef).onDestroy(() =>
      document.removeEventListener('visibilitychange', changer),
    );
  }

  /** Parallaxe de 5 px au plus, à la souris seulement. */
  protected suivre(e: PointerEvent): void {
    if (!this.finePointe || this.immobile() || e.pointerType !== 'mouse') return;
    const r = this.racine.getBoundingClientRect();
    const x = ((e.clientX - r.left) / r.width - 0.5) * 10;
    const y = ((e.clientY - r.top) / r.height - 0.5) * 10;
    this.decalage.set({ x: Math.round(x * 10) / 10, y: Math.round(y * 10) / 10 });
  }
}
