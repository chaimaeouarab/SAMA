import { inject } from '@angular/core';
import { CanActivateFn, Router, Routes } from '@angular/router';
import { Langues } from './coeur/langues';
import { Session } from './coeur/session';
import { Accueil } from './pages/accueil';
import { Assistant } from './pages/assistant';
import { ChoixLangue } from './pages/choix-langue';
import { Connexion } from './pages/connexion';
import { Position } from './pages/position';

/** L'étape d'entrée qui manque encore : langue, compte, puis position. */
function manque(): string | null {
  if (!inject(Langues).choisie()) return '/langue';
  const compte = inject(Session).compte();
  if (!compte) return '/connexion';
  return compte.aUneParcelle ? null : '/position';
}

const etape: CanActivateFn = (_, { url }) => {
  const routeur = inject(Router);
  const ici = url.split(/[?#]/)[0];
  const attendue = manque() ?? (ici === '/connexion' || ici === '/position' ? '/' : ici);
  return ici === attendue || routeur.parseUrl(attendue);
};

export const routes: Routes = [
  { path: 'langue', component: ChoixLangue },
  { path: 'connexion', component: Connexion, canActivate: [etape] },
  { path: 'position', component: Position, canActivate: [etape] },
  { path: '', pathMatch: 'full', component: Accueil, canActivate: [etape] },
  { path: 'assistant', component: Assistant, canActivate: [etape] },
  { path: '**', redirectTo: '' },
];
