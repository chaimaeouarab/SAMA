import { Component, inject } from '@angular/core';
import { Langues } from '../coeur/langues';
import { Avis } from './avis';

/** Ce que fait SAMA et d'où viennent les données. Les pages du compte arrivent à l'étape 4.2. */
@Component({
  selector: 'app-presentation',
  imports: [Avis],
  template: `
    <h1 tabindex="-1">SAMA · <span lang="ar">سما</span></h1>
    <div class="carte">
      <p>{{ i18n.t('re_apropos') }}</p>
      <app-avis>{{ i18n.t('tb_source') }}</app-avis>
    </div>
  `,
  styles: `
    p {
      margin-top: 0;
    }
  `,
})
export class Presentation {
  protected readonly i18n = inject(Langues);
}
