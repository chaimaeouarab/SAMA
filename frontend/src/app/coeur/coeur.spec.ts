import { HttpClient, provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { firstValueFrom } from 'rxjs';
import textes from '../../../../textes/interface.json';
import { chiffresLatins, dateLongue, nombre } from './formats';
import { jetonInterceptor } from './jeton.interceptor';
import { LANGUES, Langues } from './langues';
import { Panne, panneDe, textePanne } from './pannes';
import { Compte, Session } from './session';

const COMPTE: Compte = { jeton: 'abc', nom: 'Test', telephone: '0600000000', aUneParcelle: false };

beforeEach(() => {
  localStorage.clear();
  sessionStorage.clear();
});

describe('Textes', () => {
  it('chaque texte existe dans les quatre langues', () => {
    for (const [cle, v] of Object.entries(textes)) {
      for (const l of LANGUES) expect(v[l.code].trim(), `${cle} ${l.code}`).not.toBe('');
    }
  });

  it('remplit les %s dans l’ordre, même avec un $', () => {
    const l = TestBed.inject(Langues);
    l.choisir(LANGUES[3]);
    expect(l.t('tb_seche', '1994-1995', 120)).toBe('La plus sèche : 1994-1995 (120 mm)');
    expect(l.t('tb_bonjour', '$& A')).toBe('Bonjour $& A');
  });
});

describe('Formats', () => {
  it('lit les nombres écrits à la main, sans deviner', () => {
    expect(nombre('33,90')).toBe(33.9);
    expect(nombre(' −5.55 ')).toBe(-5.55);
    expect(nombre('٣٣٫٩')).toBe(33.9);
    for (const faux of ['', 'abc', '33.9 N', '1.2.3', '-']) expect(nombre(faux)).toBeNull();
    expect(chiffresLatins('٠٦١٢')).toBe('0612');
  });

  it('écrit la date dans la langue, avec les mois marocains', () => {
    expect(dateLongue('2026-12-08', LANGUES[3])).toBe('8 décembre 2026');
    expect(dateLongue('2026-12-08', LANGUES[0])).toBe('8 دجنبر 2026');
  });
});

/** Backend SIMULÉ : ces tests ne prouvent pas que le vrai serveur répond ainsi. */
describe('Appels à l’API', () => {
  let http: HttpClient;
  let serveur: HttpTestingController;
  let session: Session;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(withInterceptors([jetonInterceptor])),
        provideHttpClientTesting(),
      ],
    });
    http = TestBed.inject(HttpClient);
    serveur = TestBed.inject(HttpTestingController);
    session = TestBed.inject(Session);
  });

  afterEach(() => serveur.verify());

  async function panne(statut: number): Promise<Panne> {
    const appel = firstValueFrom(http.get('/api/v1/x')).then(
      () => 'autre' as const,
      (e: unknown) => panneDe(e),
    );
    const r = serveur.expectOne('/api/v1/x');
    if (statut === 0) r.error(new ProgressEvent('error'));
    else r.flush({}, { status: statut, statusText: 'x' });
    return appel;
  }

  it('envoie le jeton à l’API seulement', () => {
    session.ouvrir(COMPTE);
    http.get('/api/v1/auth/moi').subscribe();
    http.get('https://exemple.test/x').subscribe();
    const a = serveur.expectOne('/api/v1/auth/moi');
    const b = serveur.expectOne('https://exemple.test/x');
    expect(a.request.headers.get('Authorization')).toBe('Bearer abc');
    expect(b.request.headers.has('Authorization')).toBe(false);
    a.flush({});
    b.flush({});
  });

  it.each<[number, Panne]>([
    [0, 'reseau'],
    [401, 'identifiants'],
    [409, 'conflit'],
    [400, 'invalide'],
    [503, 'indisponible'],
    [404, 'autre'],
  ])('%i → %s, avec un texte', async (statut, attendue) => {
    expect(await panne(statut)).toBe(attendue);
    expect(TestBed.inject(Langues).t(textePanne(attendue))).not.toBe('');
  });

  it('un jeton refusé ferme la session et le dit', async () => {
    session.ouvrir(COMPTE);
    expect(await panne(401)).toBe('session');
    expect(session.compte()).toBeNull();
    expect(session.expiree()).toBe(true);
    expect(sessionStorage.length).toBe(0);
  });

  it('une vieille réponse ne ferme pas une nouvelle session', async () => {
    session.ouvrir(COMPTE);
    http.get('/api/v1/vieux').subscribe({ error: () => undefined });
    session.ouvrir({ ...COMPTE, jeton: 'nouveau' });
    serveur.expectOne('/api/v1/vieux').flush({}, { status: 401, statusText: 'x' });
    expect(session.jeton()).toBe('nouveau');
  });

  it('le jeton reste dans l’onglet, jamais dans le stockage durable', () => {
    session.ouvrir(COMPTE);
    expect(sessionStorage.getItem('sama.compte')).toContain('abc');
    expect(localStorage.length).toBe(0);
  });
});
