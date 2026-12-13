import cultures from '../../../../assets/data/crops.json';
import type { Langue } from './langues';

/** Même fichier que l'application mobile, mêmes codes que le backend. */
export const CULTURES = cultures;

export function nomCulture(code: string, l: Langue): string {
  return CULTURES.find((c) => c.id === code)?.names[l.code] ?? code;
}
