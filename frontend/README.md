# SAMA — Web (Angular)

Même service que l'application mobile, mêmes textes (`textes/interface.json`, à la racine du dépôt) et mêmes couleurs.
Le site appelle seulement l'API Spring Boot, sur la même adresse (`/api`).

```bash
npm ci
npm start        # http://localhost:4200 ; /api est renvoyé vers http://localhost:8080 (proxy.conf.json)
npm test -- --watch=false
npm run build    # dist/frontend/browser, à servir par Nginx
```

- Le jeton de connexion est gardé dans l'onglet (`sessionStorage`) : il est oublié à la fermeture.
- Un navigateur ne donne la position qu'en HTTPS ou sur `localhost`.
- Après une modification des textes : `python scripts/generer_textes.py` (met aussi à jour le mobile).
