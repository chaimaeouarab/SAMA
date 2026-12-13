import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { App } from '../app';
import { routes } from '../app.routes';
import { jetonInterceptor } from '../coeur/jeton.interceptor';
import { Session } from '../coeur/session';

const CONSEIL = {
  cultureConseillee: 'barley',
  dateSemis: '2027-11-15',
  besoinEau: 300,
  confiance: 0.5,
  saisonSuivante: true,
};
const TABLEAU = {
  parcelle: { id: 1, nom: 'x', latitude: 33.9, longitude: -5.55, donneesJusquAu: '2026-12-08' },
  climat: {
    pluieMoyenneSaison: 400,
    // 1985 manque : saison incomplète.
    saisons: [
      { anneeDebut: 1984, pluie: 300 },
      { anneeDebut: 1986, pluie: 600 },
      { anneeDebut: 1987, pluie: 300.4 },
    ],
  },
  saisonEnCours: { pluieCumulee: 80.4, normale: 100, ecartPourcent: -19.6 },
  activitesRecentes: [
    {
      id: 1,
      type: 'IRRIGATION',
      cultureCode: 'softwheat',
      date: '2026-12-01',
      quantite: 120,
      note: 'Matin',
    },
  ],
  dernieresRecommandations: [CONSEIL, CONSEIL, CONSEIL, CONSEIL],
  donneesJusquAu: '2026-12-08',
};

/** Backend SIMULÉ : les chiffres de ce fichier sont inventés pour les tests. */
describe('Tableau de bord', () => {
  let f: ComponentFixture<App>;
  let page: HTMLElement;

  async function ouvrir(corps: object, statut = 200, langue = 'fr'): Promise<void> {
    localStorage.setItem('sama.langue', langue);
    sessionStorage.clear();
    TestBed.configureTestingModule({
      providers: [
        provideRouter(routes),
        provideHttpClient(withInterceptors([jetonInterceptor])),
        provideHttpClientTesting(),
      ],
    });
    TestBed.inject(Session).ouvrir({ jeton: 'a', nom: 'T', telephone: '0', aUneParcelle: true });
    f = TestBed.createComponent(App);
    page = f.nativeElement as HTMLElement;
    await TestBed.inject(Router).navigateByUrl('/');
    await f.whenStable();
    TestBed.inject(HttpTestingController)
      .expectOne('/api/v1/tableau-de-bord')
      .flush(corps, { status: statut, statusText: 'x' });
    await new Promise((r) => setTimeout(r));
    await f.whenStable();
  }

  const texte = () => page.textContent!.replace(/\s+/g, ' ');

  it('montre la saison, le climat, trois conseils et les activités', async () => {
    await ouvrir(TABLEAU);
    for (const attendu of [
      'Données jusqu’au 8 décembre 2026',
      '80 mm',
      'Normale à cette date : 100 mm',
      '20% de moins que la normale',
      'Pluie par saison depuis 1984',
      'La plus sèche : 1984-1985 (300 mm)',
      'La plus pluvieuse : 1986-1987 (600 mm)',
      'Irrigation · Blé tendre',
      '1 décembre 2026 · 120 m³',
      'Source : NASA POWER',
    ]) {
      expect(texte()).toContain(attendu);
    }
    expect(page.querySelectorAll('app-conseil').length).toBe(3);
    expect(texte()).toContain('une simulation, pas une garantie');
  });

  it('graphique : une saison manquante laisse un vide, les hauteurs sont justes', async () => {
    await ouvrir(TABLEAU);
    expect(page.querySelectorAll('.case').length).toBe(4);
    const barres = [...page.querySelectorAll<HTMLElement>('.barre')];
    expect(barres.map((b) => b.style.height)).toEqual([
      '50%',
      '100%',
      expect.stringMatching(/^50/),
    ]);
    expect([...page.querySelectorAll('td')].map((c) => c.textContent)).toEqual([
      '300',
      '600',
      '–',
      '300',
    ]);
  });

  it('graphique : montrer une barre affiche sa valeur', async () => {
    await ouvrir(TABLEAU);
    const zone = page.querySelector<HTMLElement>('.barres')!;
    zone.getBoundingClientRect = () => ({ left: 0, width: 400 }) as DOMRect;
    const valeur = () => page.querySelector('.valeur')!.textContent;
    expect(valeur()).toContain('1987-1988');
    zone.dispatchEvent(new MouseEvent('pointermove', { clientX: 250 }));
    await f.whenStable();
    expect(valeur()).toContain('600 mm');
    expect(valeur()).toContain('1986-1987');
    zone.dispatchEvent(new MouseEvent('pointerleave'));
    await f.whenStable();
    expect(valeur()).toContain('1987-1988');
  });

  it('compte neuf : chaque partie vide est expliquée', async () => {
    await ouvrir({
      ...TABLEAU,
      climat: { pluieMoyenneSaison: null, saisons: [] },
      saisonEnCours: null,
      activitesRecentes: [],
      dernieresRecommandations: [],
    });
    expect(texte()).toContain('La saison des pluies n’a pas commencé');
    expect(texte()).toContain('Pas encore de conseil');
    expect(texte()).toContain('Rien d’enregistré');
    expect(page.querySelector('app-climat')).toBeNull();
  });

  it('écart nul ou inconnu : jamais « 0% de plus »', async () => {
    await ouvrir({
      ...TABLEAU,
      saisonEnCours: { pluieCumulee: 100, normale: 100, ecartPourcent: 0.3 },
    });
    expect(texte()).toContain('Proche de la normale');
    TestBed.resetTestingModule();
    await ouvrir({
      ...TABLEAU,
      saisonEnCours: { pluieCumulee: 0, normale: 0, ecartPourcent: null },
    });
    expect(page.querySelector('#saison')!.textContent).not.toContain('%');
  });

  it('en darija, la saison garde son ordre', async () => {
    await ouvrir(TABLEAU, 200, 'dar');
    expect(texte()).toContain('\u20661986-1987\u2069');
  });

  it('compte sans parcelle côté serveur : retour à la page de position', async () => {
    await ouvrir({}, 409);
    expect(TestBed.inject(Router).url).toBe('/position');
  });
});
