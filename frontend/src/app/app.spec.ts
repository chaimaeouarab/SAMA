import { TestBed } from '@angular/core/testing';
import { App } from './app';
import { appConfig } from './app.config';
import { Router } from '@angular/router';

describe('Application', () => {
  beforeEach(() => {
    localStorage.clear();
    sessionStorage.clear();
    TestBed.configureTestingModule({ providers: appConfig.providers });
  });

  async function ouvrir(chemin: string) {
    const f = TestBed.createComponent(App);
    await TestBed.inject(Router).navigateByUrl(chemin);
    await f.whenStable();
    return { f, page: f.nativeElement as HTMLElement };
  }

  it('affiche le démarrage et les langues, puis passe de droite à gauche en darija', async () => {
    const { f, page } = await ouvrir('/');
    expect(page.textContent).toContain('Du ciel à la terre');
    page.querySelector<HTMLButtonElement>('.intro > button')!.click();
    await f.whenStable();
    const choix = [...page.querySelectorAll<HTMLButtonElement>('li button')];
    expect(choix.map((b) => b.textContent.trim())).toEqual([
      'الدارجة',
      'العربية',
      'English',
      'Français',
    ]);
    choix[0].click();
    await f.whenStable();
    expect(document.documentElement.dir).toBe('rtl');
    expect(document.documentElement.lang).toBe('ary');
    expect(page.textContent).toContain('ما كتضمنش الغلة');
    expect(localStorage.getItem('sama.langue')).toBe('dar');
  });

  it('garde la langue choisie et prévient hors ligne', async () => {
    localStorage.setItem('sama.langue', 'fr');
    const { f, page } = await ouvrir('/');
    expect(page.textContent).toContain('ne garantit pas une récolte');
    expect(page.querySelector('[role=alert]')).toBeNull();
    dispatchEvent(new Event('offline'));
    await f.whenStable();
    expect(page.querySelector('[role=alert]')?.textContent).toContain('Pas d’Internet');
    dispatchEvent(new Event('online'));
    await f.whenStable();
    expect(page.querySelector('[role=alert]')).toBeNull();
  });

  it('une adresse inconnue ramène à la première étape qui manque', async () => {
    localStorage.setItem('sama.langue', 'en');
    await ouvrir('/nimporte-quoi');
    expect(TestBed.inject(Router).url).toBe('/connexion');
  });
});
