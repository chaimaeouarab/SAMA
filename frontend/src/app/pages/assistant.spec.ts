import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { App } from '../app';
import { routes } from '../app.routes';
import { HautParleur } from '../coeur/haut-parleur';
import { jetonInterceptor } from '../coeur/jeton.interceptor';
import { Session } from '../coeur/session';

const CONSEIL = {
  cultureConseillee: 'softwheat',
  dateSemis: '2027-11-15',
  besoinEau: 412.6,
  risques: 'texte',
  confiance: 0.62,
  saisonSuivante: true,
};
const reponse = (id = 2, plus: object = {}) => ({
  conversationId: 7,
  langue: 'FRANCAIS',
  question: {},
  reponse: {
    id,
    texte: `Réponse ${id}`,
    langue: 'FRANCAIS',
    audioUrl: `/api/v1/messages/${id}/audio`,
    recommandation: null,
    ...plus,
  },
});

/** Backend et haut-parleur SIMULÉS : ces tests ne prouvent pas que la vraie voix se joue. */
describe('Assistant', () => {
  let f: ComponentFixture<App>;
  let page: HTMLElement;
  let serveur: HttpTestingController;
  let finDuSon: () => void;
  const parleur = {
    progression: () => 0,
    pause: vi.fn(),
    jouer: vi.fn<HautParleur['jouer']>(),
    arreter: vi.fn(),
  };

  beforeEach(async () => {
    localStorage.clear();
    sessionStorage.clear();
    localStorage.setItem('sama.langue', 'fr');
    URL.createObjectURL = vi.fn(() => 'blob:x');
    URL.revokeObjectURL = vi.fn();
    parleur.pause.mockReset();
    parleur.arreter.mockReset();
    parleur.jouer.mockReset();
    parleur.jouer.mockImplementation(() => new Promise<void>((ok) => (finDuSon = ok)));
    TestBed.configureTestingModule({
      providers: [
        provideRouter(routes),
        provideHttpClient(withInterceptors([jetonInterceptor])),
        provideHttpClientTesting(),
        { provide: HautParleur, useValue: parleur },
      ],
    });
    serveur = TestBed.inject(HttpTestingController);
    ouvrirCompte('abc');
    f = TestBed.createComponent(App);
    page = f.nativeElement as HTMLElement;
    await aller('/assistant');
  });

  afterEach(() => serveur.verify());

  function ouvrirCompte(jeton: string): void {
    TestBed.inject(Session).ouvrir({ jeton, nom: 'Test', telephone: '06', aUneParcelle: true });
  }

  async function calme(): Promise<void> {
    await new Promise((r) => setTimeout(r));
    await f.whenStable();
  }

  async function aller(url: string): Promise<void> {
    await TestBed.inject(Router).navigateByUrl(url);
    await calme();
  }

  async function cliquer(selecteur: string): Promise<void> {
    page.querySelector<HTMLButtonElement>(selecteur)!.click();
    await calme();
  }

  async function demander(q: string): Promise<void> {
    const champ = page.querySelector<HTMLTextAreaElement>('#question')!;
    champ.value = q;
    champ.dispatchEvent(new Event('input'));
    await cliquer('#envoyer');
    expect(page.querySelector<HTMLTextAreaElement>('#question')!.value).toBe('');
  }

  async function repondre(corps: object, statut = 200): Promise<unknown> {
    const r = serveur.expectOne('/api/v1/questions');
    r.flush(corps, { status: statut, statusText: 'x' });
    await calme();
    return r.request.body;
  }

  async function donnerSon(id = 2): Promise<void> {
    const r = serveur.expectOne(`/api/v1/messages/${id}/audio`);
    expect(r.request.headers.get('Authorization')).toBe('Bearer abc');
    r.flush(new Blob(['x'], { type: 'audio/wav' }));
    await calme();
  }

  it('question, réponse, conseil provisoire, voix automatique et bouton arrêter', async () => {
    await demander('  Que planter ?  ');
    expect(page.textContent).toContain('SAMA calcule');
    expect(page.querySelector<HTMLButtonElement>('#envoyer')!.disabled).toBe(true);
    const corps = await repondre(reponse(2, { recommandation: CONSEIL }));
    expect(corps).toEqual({ texte: 'Que planter ?', conversationId: null });
    for (const attendu of [
      'Réponse 2',
      'Blé tendre',
      'prochaine saison',
      '15 novembre 2027',
      '413 mm',
      'environ 6 sur 10',
      'une simulation, pas une garantie',
    ]) {
      expect(page.textContent).toContain(attendu);
    }
    expect(page.querySelector('#stop')).not.toBeNull();
    await donnerSon();
    expect(parleur.jouer).toHaveBeenCalledWith('blob:x', 0.8, 1);
    await cliquer('.voix');
    expect(parleur.pause).toHaveBeenCalled();
    expect(page.querySelector('.voix')!.textContent).toContain('Écouter');
    parleur.arreter.mockClear();
    await cliquer('#stop');
    expect(parleur.arreter).toHaveBeenCalled();
    expect(page.querySelector('#stop')).toBeNull();
    // Réécouter ne télécharge pas une deuxième fois ; à la fin du son, le bouton disparaît.
    await cliquer('.voix');
    expect(parleur.jouer).toHaveBeenCalledTimes(2);
    finDuSon();
    await calme();
    expect(page.querySelector('#stop')).toBeNull();
  });

  it('la suite garde la conversation ; « nouvelle » repart de zéro', async () => {
    await demander('Un');
    await repondre(reponse(2, { audioUrl: null }));
    expect(page.textContent).toContain('Réponse écrite, sans voix');
    await demander('Deux');
    expect(await repondre(reponse(4, { audioUrl: null }))).toEqual({
      texte: 'Deux',
      conversationId: 7,
    });
    expect(page.querySelectorAll('.echange').length).toBe(2);
    await cliquer('#nouvelle');
    expect(page.querySelectorAll('.echange').length).toBe(0);
    await cliquer('.exemple');
    expect(await repondre(reponse(6, { audioUrl: null }))).toEqual({
      texte: 'Que planter cette année ?',
      conversationId: null,
    });
  });

  it('pas compris : des questions en boutons, sous la dernière réponse seulement', async () => {
    await demander('euh');
    await repondre({
      ...reponse(2, { audioUrl: null }),
      suggestions: ['Que planter cette année ?', 'Quand semer ?'],
    });
    expect(page.querySelectorAll('.suggestion').length).toBe(2);
    await cliquer('.suggestion');
    expect(await repondre(reponse(4, { audioUrl: null }))).toEqual({
      texte: 'Que planter cette année ?',
      conversationId: 7,
    });
    expect(page.querySelectorAll('.suggestion').length).toBe(0);
  });

  it('Entrée envoie et vide le champ ; pendant l’attente, le texte écrit reste', async () => {
    const champ = page.querySelector<HTMLTextAreaElement>('#question')!;
    const entree = () =>
      champ.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', cancelable: true }));
    champ.value = 'Un';
    entree();
    await calme();
    expect(champ.value).toBe('');
    champ.value = 'Deux';
    entree();
    expect(champ.value).toBe('Deux');
    expect(await repondre(reponse(2, { audioUrl: null }))).toEqual({
      texte: 'Un',
      conversationId: null,
    });
  });

  it('une panne s’explique et « réessayer » ne répète pas la question', async () => {
    await demander('Un');
    await repondre({}, 503);
    expect(page.textContent).toContain('n’est pas disponible');
    await cliquer('#reessayer');
    await repondre(reponse(2, { audioUrl: null }));
    expect(page.querySelectorAll('.echange').length).toBe(1);
  });

  it('voix en panne : le texte reste, avec une explication', async () => {
    await demander('Un');
    await repondre(reponse());
    serveur
      .expectOne('/api/v1/messages/2/audio')
      .flush(new Blob(), { status: 500, statusText: 'x' });
    await calme();
    expect(page.textContent).toContain('Réponse 2');
    expect(page.textContent).toContain('Le son n’est pas disponible');
    expect(page.querySelector('#stop')).toBeNull();
  });

  it('le navigateur refuse la voix automatique : pas d’erreur, « Écouter » reste', async () => {
    parleur.jouer.mockRejectedValueOnce(new DOMException('x', 'NotAllowedError'));
    await demander('Un');
    await repondre(reponse());
    await donnerSon();
    expect(page.textContent).not.toContain('Le son n’est pas disponible');
    expect(page.querySelector('.voix')!.textContent).toContain('Écouter');
  });

  it('la réponse en darija s’affiche de droite à gauche sur un site en français', async () => {
    await demander('شنو نزرع');
    await repondre(reponse(2, { langue: 'DARIJA', audioUrl: null }));
    const texte = page.querySelector<HTMLElement>('.texte')!;
    expect([texte.lang, texte.dir]).toEqual(['ary', 'rtl']);
  });

  it('page quittée pendant l’attente : la réponse est gardée mais ne parle pas', async () => {
    await demander('Un');
    await aller('/');
    serveur.expectOne('/api/v1/tableau-de-bord').flush({}, { status: 503, statusText: 'x' });
    await repondre(reponse());
    serveur.expectNone('/api/v1/messages/2/audio');
    await aller('/assistant');
    expect(page.textContent).toContain('Réponse 2');
  });

  it('un autre compte ne voit ni n’entend la conversation précédente', async () => {
    await demander('Un');
    await repondre(reponse());
    await donnerSon();
    await demander('Secret');
    ouvrirCompte('autre');
    await calme();
    await repondre(reponse(9));
    expect(page.querySelectorAll('.echange').length).toBe(0);
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:x');
    serveur.expectNone('/api/v1/messages/9/audio');
  });

  it('compte sans parcelle côté serveur : retour à la page de position', async () => {
    await demander('Un');
    await repondre({}, 409);
    expect(TestBed.inject(Router).url).toBe('/position');
  });
});
