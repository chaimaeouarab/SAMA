import { inject } from '@angular/core';
import { CanActivateFn, Router, Routes } from '@angular/router';
import { Langues } from './coeur/langues';
import { ChoixLangue } from './pages/choix-langue';
import { Presentation } from './pages/presentation';

/** Sans langue choisie, les autres pages seraient illisibles pour certains. */
const langueChoisie: CanActivateFn = () =>
  inject(Langues).choisie() ? true : inject(Router).parseUrl('/langue');

export const routes: Routes = [
  { path: 'langue', component: ChoixLangue },
  { path: '', pathMatch: 'full', component: Presentation, canActivate: [langueChoisie] },
  { path: '**', redirectTo: '' },
];
