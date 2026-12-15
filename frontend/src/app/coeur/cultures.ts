import cultures from '../../../../assets/data/crops.json';
import type { Langue } from './langues';

/** Même fichier que l'application mobile, mêmes codes que le backend. */
export const CULTURES = cultures;

export function nomCulture(code: string, l: Langue): string {
  return CULTURES.find((c) => c.id === code)?.names[l.code] ?? code;
}

/** L'illustration d'une culture : blé, orge ou olivier seulement ; sinon une jeune pousse. */
export function imageCulture(code: string | null): string {
  if (code === 'softwheat' || code === 'durumwheat') return 'images/wheat.webp';
  if (code === 'barley') return 'images/barley.webp';
  if (code === 'olive') return 'images/olive-tree.webp';
  return 'images/seedling.webp';
}
