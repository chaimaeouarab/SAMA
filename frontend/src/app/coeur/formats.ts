import type { Langue } from './langues';

/** Mois utilisés au Maroc, les mêmes que dans l'application mobile. */
const MOIS_MAROC = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'ماي',
  'يونيو',
  'يوليوز',
  'غشت',
  'شتنبر',
  'أكتوبر',
  'نونبر',
  'دجنبر',
];

/** [iso] : AAAA-MM-JJ. Calcul en UTC : sinon la date peut reculer d'un jour. */
export function dateLongue(iso: string, l: Langue): string {
  const [annee, mois, jour] = iso.split('-').map(Number);
  if (l.rtl) return `${jour} ${MOIS_MAROC[mois - 1]} ${annee}`;
  return new Intl.DateTimeFormat(l.code, { dateStyle: 'long', timeZone: 'UTC' }).format(
    Date.UTC(annee, mois - 1, jour),
  );
}

/** AAAA-MM-JJ dans le fuseau horaire de l'appareil. */
export function jourLocal(d: Date): string {
  const deux = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${deux(d.getMonth() + 1)}-${deux(d.getDate())}`;
}

/**
 * Année d'octobre de l'année agricole (1er octobre → 30 septembre) : une récolte de juin
 * appartient à la même saison que son semis de novembre.
 */
export function anneeAgricole(iso: string): number {
  const [annee, mois] = iso.split('-').map(Number);
  return mois >= 10 ? annee : annee - 1;
}

/** « 2025-2026 » à partir de l'année d'octobre. Sans ces marques invisibles, l'arabe afficherait « 2026-2025 ». */
export function nomSaison(annee: number, l: Langue): string {
  const s = `${annee}-${annee + 1}`;
  return l.rtl ? `\u2066${s}\u2069` : s;
}

/** Certains claviers arabes écrivent ٠١٢ : le serveur attend 012. */
export const chiffresLatins = (s: string): string =>
  s.replace(/[٠-٩]/g, (c) => String(c.charCodeAt(0) - 0x0660));

/** Sans espaces ni marques invisibles de direction (ajoutées par un copier-coller en arabe). */
export const sansEspaces = (s: string): string => s.replace(/[\s\p{Cf}]/gu, '');

/** Accepte la virgule française ou arabe et le vrai signe moins. Null si ce n'est pas un nombre. */
export function nombre(s: string): number | null {
  const propre = sansEspaces(chiffresLatins(s)).replace(/[,٫]/, '.').replace('−', '-');
  return /^[+-]?\d+(\.\d+)?$/.test(propre) ? Number(propre) : null;
}
