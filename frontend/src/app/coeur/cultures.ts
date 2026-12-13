import cultures from '../../../../assets/data/crops.json';
import type { Langue } from './langues';

/** Nom d'une culture dans la langue. Même fichier que l'application mobile, mêmes codes que le backend. */
export function nomCulture(code: string, l: Langue): string {
  return cultures.find((c) => c.id === code)?.names[l.code] ?? code;
}
