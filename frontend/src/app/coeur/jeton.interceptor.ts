import { HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { catchError, throwError } from 'rxjs';
import { ApiErreur, panneHttp } from './pannes';
import { Session } from './session';

/** Ajoute le jeton aux appels de l'API SAMA (jamais à une autre adresse) et traduit les erreurs. */
export const jetonInterceptor: HttpInterceptorFn = (requete, suite) => {
  if (!requete.url.startsWith('/api/')) return suite(requete);
  const session = inject(Session);
  const jeton = session.jeton();
  const envoi = jeton
    ? requete.clone({ setHeaders: { Authorization: `Bearer ${jeton}` } })
    : requete;
  return suite(envoi).pipe(
    catchError((e: unknown) => {
      const panne = panneHttp(e, jeton !== null);
      if (panne === 'session' && jeton) session.expirer(jeton);
      return throwError(() => new ApiErreur(panne));
    }),
  );
};
