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
