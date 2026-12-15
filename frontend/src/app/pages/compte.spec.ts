import { HttpRequest, provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { App } from '../app';
import { routes } from '../app.routes';
import { jetonInterceptor } from '../coeur/jeton.interceptor';
import { Localisation, PositionErreur } from '../coeur/localisation';
import { Session } from '../coeur/session';

const jeton = (aUneParcelle = false, nom = 'Test') => ({
  jeton: 'abc',
  agriculteur: { id: 1, nom, telephone: '0612345678', langue: 'FRANCAIS' },
  aUneParcelle,
});
const PARCELLE = {
  id: 1,
  nom: 'Ma parcelle',
  latitude: 33.9,
  longitude: -5.55,
  superficie: null,
  donneesJusquAu: '2026-12-08',
  joursDeDonnees: 15000,
};
const TABLEAU = {
  parcelle: PARCELLE,
  climat: { pluieMoyenneSaison: null, saisons: [] },
  saisonEnCours: null,
  activitesRecentes: [],
  dernieresRecommandations: [],
  donneesJusquAu: PARCELLE.donneesJusquAu,
};

/** Backend et position SIMULÉS : ces tests ne prouvent pas que le vrai serveur répond ainsi. */
describe('Compte et position', () => {
  let f: ComponentFixture<App>;
  let page: HTMLElement;
  let serveur: HttpTestingController;
  const chercher = vi.fn<Localisation['chercher']>();

  beforeEach(() => {
    vi.stubGlobal('scrollTo', () => undefined);
    localStorage.clear();
    sessionStorage.clear();
    localStorage.setItem('sama.langue', 'fr');
    chercher.mockReset();
    TestBed.configureTestingModule({
      providers: [
        provideRouter(routes),
        provideHttpClient(withInterceptors([jetonInterceptor])),
        provideHttpClientTesting(),
        { provide: Localisation, useValue: { chercher } },
      ],
    });
    serveur = TestBed.inject(HttpTestingController);
  });

  afterEach(() => {
    serveur.verify();
    vi.unstubAllGlobals();
  });

  async function ouvrir(compte?: { aUneParcelle: boolean }): Promise<void> {
    if (compte) {
      TestBed.inject(Session).ouvrir({ jeton: 'abc', nom: 'Test', telephone: '06', ...compte });
    }
    f = TestBed.createComponent(App);
    page = f.nativeElement as HTMLElement;
    document.body.appendChild(page);
    await TestBed.inject(Router).navigateByUrl('/');
    await f.whenStable();
  }

  async function calme(): Promise<void> {
    await new Promise((r) => setTimeout(r));
    await f.whenStable();
  }

  async function cliquer(selecteur: string): Promise<void> {
    page.querySelector<HTMLButtonElement>(selecteur)!.click();
    await calme();
  }

  function ecrire(id: string, valeur: string): void {
    const champ = page.querySelector<HTMLInputElement>(`#${id}`)!;
    champ.value = valeur;
    champ.dispatchEvent(new Event('input'));
  }

  async function repondre(
    methode: string,
    chemin: string,
    corps: object,
    statut = 200,
  ): Promise<HttpRequest<unknown>> {
    const r = serveur.expectOne({ url: `/api/v1${chemin}`, method: methode });
    r.flush(corps, { status: statut, statusText: 'x' });
    await calme();
    return r.request;
  }

  const adresse = () => TestBed.inject(Router).url;

  it('inscription, position, puis accueil', async () => {
    await ouvrir();
    expect(adresse()).toBe('/connexion');
    await cliquer('#changer');
    ecrire('nom', ' Test ');
    ecrire('telephone', '٠٦ 12-34.56 78');
    ecrire('motDePasse', 'secret1');
    await cliquer('#valider');
    const envoi = await repondre('POST', '/auth/inscription', jeton(), 201);
    expect(envoi.body).toEqual({
      nom: 'Test',
      telephone: '0612345678',
      motDePasse: 'secret1',
      langue: 'FRANCAIS',
    });
    expect(sessionStorage.getItem('sama.compte')).not.toContain('secret1');
    expect(adresse()).toBe('/position');
    expect(page.textContent).toContain('Salam, Test');
    expect(chercher).not.toHaveBeenCalled();

    chercher.mockResolvedValue({ latitude: 33.9, longitude: -5.55, precisionKm: 0.1 });
    await cliquer('#position');
    expect(page.textContent).toContain('Chargement des données NASA');
    await repondre('GET', '/parcelles', []);
    const creation = await repondre('POST', '/parcelles', PARCELLE, 201);
    expect(creation.body).toEqual({ latitude: 33.9, longitude: -5.55 });
    expect(adresse()).toBe('/');
    await repondre('GET', '/tableau-de-bord', TABLEAU);
    expect(page.textContent).toContain('Salam, Test');
    expect(page.textContent).toContain('Données jusqu’au 8 décembre 2026');
  });

  it('champs faux : rien n’est envoyé, le premier champ faux reçoit le focus', async () => {
    await ouvrir();
    await cliquer('#changer');
    ecrire('nom', 'Test');
    ecrire('telephone', '123');
    await cliquer('#valider');
    expect(page.textContent).toContain('Ce numéro n’est pas valide');
    expect(page.textContent).toContain('Mot de passe trop court');
    expect(page.querySelector('#telephone')?.getAttribute('aria-invalid')).toBe('true');
    expect(document.activeElement?.id).toBe('telephone');
  });

  it('numéro déjà pris, puis connexion avec un mauvais mot de passe', async () => {
    await ouvrir();
    await cliquer('#changer');
    ecrire('nom', 'Test');
    ecrire('telephone', '0612345678');
    ecrire('motDePasse', 'secret1');
    await cliquer('#valider');
    await repondre('POST', '/auth/inscription', {}, 409);
    expect(page.textContent).toContain('a déjà un compte');
    await cliquer('#changer');
    expect(page.querySelector('#nom')).toBeNull();
    await cliquer('#valider');
    await repondre('POST', '/auth/connexion', {}, 401);
    expect(page.textContent).toContain('Numéro ou mot de passe incorrect');
    await cliquer('#valider');
    await repondre('POST', '/auth/connexion', jeton(true, 'Yasmine'));
    expect(page.textContent).toContain('Salam, Yasmine');
    expect(adresse()).toBe('/');
    await repondre('GET', '/tableau-de-bord', TABLEAU);
  });

  it('position refusée ou trop imprécise : expliqué, rien n’est enregistré', async () => {
    await ouvrir({ aUneParcelle: false });
    chercher.mockRejectedValueOnce(new PositionErreur('bloque'));
    await cliquer('#position');
    expect(page.textContent).toContain('Le navigateur a refusé');
    chercher.mockResolvedValueOnce({ latitude: 33.5, longitude: -7.6, precisionKm: 80.2 });
    await cliquer('#position');
    expect(page.textContent).toContain('80 km');
    expect(adresse()).toBe('/position');
  });

  it('position à la main : nombres faux, signe moins oublié, puis correcte', async () => {
    await ouvrir({ aUneParcelle: false });
    ecrire('latitude', 'abc');
    await cliquer('#ecrire');
    expect(page.textContent).toContain('Écrivez deux nombres');
    ecrire('latitude', '33,9');
    ecrire('longitude', '5.55');
    await cliquer('#ecrire');
    expect(page.textContent).toContain('n’est pas au Maroc');
    ecrire('longitude', '-5.55');
    await cliquer('#ecrire');
    await repondre('GET', '/parcelles', []);
    const r = await repondre('POST', '/parcelles', {}, 503);
    expect(r.body).toEqual({ latitude: 33.9, longitude: -5.55 });
    expect(page.textContent).toContain('n’est pas disponible');
    // Le premier essai avait réussi côté serveur : pas de deuxième parcelle.
    await cliquer('#ecrire');
    await repondre('GET', '/parcelles', [PARCELLE]);
    expect(adresse()).toBe('/');
    await repondre('GET', '/tableau-de-bord', TABLEAU);
  });

  it('hors du Maroc : un deuxième appui confirme', async () => {
    await ouvrir({ aUneParcelle: false });
    ecrire('latitude', '48.85');
    ecrire('longitude', '2.35');
    await cliquer('#ecrire');
    await cliquer('#ecrire');
    await repondre('GET', '/parcelles', [PARCELLE]);
    await repondre('GET', '/tableau-de-bord', TABLEAU);
    expect(adresse()).toBe('/');
  });

  it('jeton refusé : retour à la connexion avec une explication', async () => {
    await ouvrir({ aUneParcelle: true });
    await repondre('GET', '/tableau-de-bord', {}, 401);
    expect(adresse()).toBe('/connexion');
    expect(page.textContent).toContain('Reconnectez-vous');
  });

  it('panne puis réessayer ; la déconnexion oublie le compte', async () => {
    await ouvrir({ aUneParcelle: true });
    await repondre('GET', '/tableau-de-bord', {}, 503);
    await cliquer('#reessayer');
    await repondre('GET', '/tableau-de-bord', TABLEAU);
    expect(page.textContent).toContain('Ma parcelle');
    await TestBed.inject(Router).navigateByUrl('/compte');
    await calme();
    await cliquer('#deconnexion');
    expect(adresse()).toBe('/compte');
    await cliquer('#sortir');
    expect(adresse()).toBe('/connexion');
    expect(sessionStorage.length).toBe(0);
  });
});
