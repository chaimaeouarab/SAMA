import { Injectable } from '@angular/core';

export type Blocage = 'bloque' | 'introuvable';

export class PositionErreur extends Error {
  constructor(readonly blocage: Blocage) {
    super(blocage);
  }
}

/** La position du navigateur. Demandée seulement quand la personne appuie sur le bouton. */
@Injectable({ providedIn: 'root' })
export class Localisation {
  chercher(): Promise<{ latitude: number; longitude: number; precisionKm: number }> {
    return new Promise((ok, echec) => {
      // Absente des sites sans HTTPS (sauf localhost).
      if (!isSecureContext || !navigator.geolocation) {
        echec(new PositionErreur('introuvable'));
        return;
      }
      navigator.geolocation.getCurrentPosition(
        ({ coords }) =>
          ok({
            latitude: coords.latitude,
            longitude: coords.longitude,
            precisionKm: coords.accuracy / 1000,
          }),
        (e) => echec(new PositionErreur(e.code === e.PERMISSION_DENIED ? 'bloque' : 'introuvable')),
        { enableHighAccuracy: true, timeout: 30_000 },
      );
    });
  }
}
