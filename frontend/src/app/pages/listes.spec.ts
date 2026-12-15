import { provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { App } from '../app';
import { routes } from '../app.routes';
import { MessageAncien } from '../coeur/api';
import { jourLocal } from '../coeur/formats';
import { HautParleur } from '../coeur/haut-parleur';
import { jetonInterceptor } from '../coeur/jeton.interceptor';
import { Reglages } from '../coeur/reglages';
import { Session } from '../coeur/session';
import { echanges } from './historique';

const activite = (id: number, date: string) => ({
  id,
  type: 'SEMIS',
  cultureCode: 'barley',
  date,
  quantite: null,
  note: null,
});
const message = (id: number, auteur: 'AGRICULTEUR' | 'IA', conversationId = 1): MessageAncien => ({
  id,
  auteur,
  conversationId,
  texte: `Message ${id}`,
  langue: 'FRANCAIS',
  audioUrl: null,
  date: '2026-12-08T12:00:00Z',
  recommandation: null,
});
const ACTIVITES = (p: number) => `/api/v1/activites?page=${p}&taille=50`;

/** Backend SIMULÉ. */
describe('Activités, historique et compte', () => {
  let f: ComponentFixture<App>;
  let page: HTMLElement;
  let serveur: HttpTestingController;

  beforeEach(() => {
    localStorage.clear();
    sessionStorage.clear();
    localStorage.setItem('sama.langue', 'fr');
    TestBed.configureTestingModule({
      providers: [
        provideRouter(routes),
        provideHttpClient(withInterceptors([jetonInterceptor])),
        provideHttpClientTesting(),
        { provide: HautParleur, useValue: { jouer: vi.fn(), arreter: vi.fn() } },
      ],
    });
    serveur = TestBed.inject(HttpTestingController);
    TestBed.inject(Session).ouvrir({ jeton: 'a', nom: 'T', telephone: '06', aUneParcelle: true });
    f = TestBed.createComponent(App);
    page = f.nativeElement as HTMLElement;
  });

  afterEach(() => serveur.verify());

  async function calme(): Promise<void> {
    await new Promise((r) => setTimeout(r));
    await f.whenStable();
  }

  async function aller(url: string): Promise<void> {
    await TestBed.inject(Router).navigateByUrl(url);
    await calme();
  }

  async function cliquer(selecteur: string): Promise<void> {
    page.querySelector<HTMLElement>(selecteur)!.click();
    await calme();
  }

  async function ecrire(id: string, valeur: string, evenement = 'input'): Promise<void> {
    const champ = page.querySelector<HTMLInputElement>(`#${id}`)!;
    champ.value = valeur;
    champ.dispatchEvent(new Event(evenement));
    await calme();
  }

  async function repondre(url: string, corps: object, statut = 200): Promise<unknown> {
    const r = serveur.expectOne(url);
    r.flush(corps, { status: statut, statusText: 'x' });
    await calme();
    return r.request.body;
  }

  it('activités rangées par année agricole ; « voir plus » sans doublon', async () => {
    await aller('/activites');
    await repondre(ACTIVITES(0), {
      content: [activite(3, '2026-11-20'), activite(2, '2026-06-10')],
      last: false,
    });
    const titres = () => [...page.querySelectorAll('h2')].map((h) => h.textContent!.trim());
    expect(titres()).toEqual([
      'Saison 2026-2027 (octobre à septembre)',
      'Saison 2025-2026 (octobre à septembre)',
    ]);
    await cliquer('#suite');
    await repondre(ACTIVITES(1), {
      content: [activite(2, '2026-06-10'), activite(1, '2025-11-01')],
      last: true,
    });
    expect(page.querySelectorAll('app-activite-ligne').length).toBe(3);
    expect(titres().length).toBe(2);
    expect(page.querySelector('#suite')).toBeNull();
  });

  it('liste vide expliquée ; panne puis réessayer', async () => {
    await aller('/activites');
    await repondre(ACTIVITES(0), {}, 503);
    expect(page.textContent).not.toContain('Rien d’enregistré');
    await cliquer('#reessayer');
    await repondre(ACTIVITES(0), { content: [], last: true });
    expect(page.textContent).toContain('Rien d’enregistré');
  });

  it('ajout : erreurs expliquées, puis enregistré et confirmé', async () => {
    await aller('/activites/ajouter');
    await cliquer('#enregistrer');
    expect(page.textContent).toContain('Choisissez d’abord une culture');
    await ecrire('culture', 'barley', 'change');
    await ecrire('quantite', '-5');
    await cliquer('#enregistrer');
    expect(page.textContent).toContain('Écrivez un nombre');
    await ecrire('quantite', '60,5');
    await ecrire('date', '2999-01-01');
    await cliquer('#enregistrer');
    expect(page.textContent).toContain('ou une date passée');
    const jour = jourLocal(new Date());
    await ecrire('date', jour);
    await ecrire('note', '  ');
    await cliquer('#enregistrer');
    expect(await repondre('/api/v1/activites', activite(1, jour), 201)).toEqual({
      type: 'SEMIS',
      cultureCode: 'barley',
      date: jour,
      quantite: 60.5,
      note: null,
    });
    expect(TestBed.inject(Router).url).toBe('/activites');
    await repondre(ACTIVITES(0), { content: [activite(1, jour)], last: true });
    expect(page.querySelector('#ok')!.textContent).toContain('Enregistré');
  });

  it('un traitement n’a pas de quantité, même écrite avant de changer de type', async () => {
    await aller('/activites/ajouter');
    await ecrire('culture', 'barley', 'change');
    await ecrire('quantite', '10');
    await cliquer('label:nth-of-type(3) input');
    expect(page.querySelector('#quantite')).toBeNull();
    await cliquer('#enregistrer');
    expect(await repondre('/api/v1/activites', {}, 503)).toMatchObject({
      type: 'TRAITEMENT',
      quantite: null,
    });
    expect(page.textContent).toContain('n’est pas disponible');
  });

  it('actualise la frise après un ajout dans le panneau intégré', async () => {
    await aller('/activites');
    await repondre(ACTIVITES(0), { content: [], last: true });
    await cliquer('#ajouter');
    await ecrire('culture', 'barley', 'change');
    await cliquer('#enregistrer');
    const a = activite(7, jourLocal(new Date()));
    await repondre('/api/v1/activites', a, 201);
    await repondre(ACTIVITES(0), { content: [a], last: true });
    expect(page.querySelectorAll('app-activite-ligne')).toHaveLength(1);
    expect(page.querySelector('#ok')).not.toBeNull();
  });

  it('sélectionne une ancienne question et sa réponse', async () => {
    await aller('/historique');
    await repondre('/api/v1/historique?page=0&taille=20', {
      content: [
        message(4, 'IA'),
        message(3, 'AGRICULTEUR'),
        message(2, 'IA'),
        message(1, 'AGRICULTEUR'),
      ],
      last: true,
    });
    expect(page.querySelector('.question')!.textContent).toBe('Message 3');
    await cliquer('.archives button:nth-of-type(2)');
    expect(page.querySelector('.question')!.textContent).toBe('Message 1');
    expect(page.querySelector('#detail')!.textContent).toContain('Message 2');
  });

  it('historique : questions et réponses remises ensemble', async () => {
    const paires = echanges([
      message(6, 'IA', 2),
      message(5, 'IA'),
      message(4, 'AGRICULTEUR'),
      message(3, 'AGRICULTEUR'),
      message(2, 'IA'),
    ]);
    expect(paires.map((e) => [e.question?.id, e.reponse?.id])).toEqual([
      [undefined, 6],
      [4, 5],
      [3, undefined],
      [undefined, 2],
    ]);
    await aller('/historique');
    await repondre('/api/v1/historique?page=0&taille=20', {
      content: [message(2, 'IA'), message(1, 'AGRICULTEUR')],
      last: true,
    });
    expect(page.querySelectorAll('.echange').length).toBe(1);
    expect(page.querySelector('.echange h2')!.textContent).toContain('8 décembre 2026');
    expect(page.querySelector('.question')!.textContent).toBe('Message 1');
  });

  it('compte : volume et vitesse gardés ; déconnexion annulable', async () => {
    await aller('/compte');
    await ecrire('volume', '30');
    await ecrire('vitesse', '120');
    expect(new Reglages().voix()).toEqual({ volume: 0.3, vitesse: 1.2 });
    await cliquer('#deconnexion');
    await cliquer('#rester');
    expect(TestBed.inject(Session).compte()).not.toBeNull();
    expect(page.querySelector('#deconnexion')).not.toBeNull();
  });
});
