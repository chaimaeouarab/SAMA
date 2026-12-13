import { HttpErrorResponse } from '@angular/common/http';
import type { CleTexte } from './langues';

/** Ce que l'écran doit expliquer. Les messages du backend sont en français seulement. */
export type Panne =
  'reseau' | 'identifiants' | 'session' | 'conflit' | 'invalide' | 'indisponible' | 'autre';

export class ApiErreur extends Error {
  constructor(readonly panne: Panne) {
    super(`API : ${panne}`);
  }
}

export function panneHttp(e: unknown, avecJeton: boolean): Panne {
  if (!(e instanceof HttpErrorResponse)) return 'autre';
  switch (e.status) {
    case 0:
      // Le serveur a été trop long : Internet marche peut-être très bien.
      return (e.error as { name?: string } | null)?.name === 'TimeoutError'
        ? 'indisponible'
        : 'reseau';
    case 401:
    case 403:
      return avecJeton ? 'session' : 'identifiants';
    case 409:
      return 'conflit';
    case 400:
    case 422:
      return 'invalide';
    default:
      return e.status >= 500 ? 'indisponible' : 'autre';
  }
}

export const panneDe = (e: unknown): Panne => (e instanceof ApiErreur ? e.panne : 'autre');
export const textePanne = (p: Panne): CleTexte => `err_${p}`;
