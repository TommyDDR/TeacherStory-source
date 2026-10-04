# Serveur des rapports de bug

Worker Cloudflare (offre gratuite) qui reçoit les rapports de bug envoyés par le
jeu (F12 ou bouton « Signaler un bug ») et par le launcher (fenêtre de crash).
Issue #1097.

- `POST /report` : le corps est le zip du rapport (`application/zip`, 10 Mo au
  plus). Le Worker lit `report.json` dans le zip (format en tête de
  `src/BugReport.au3`), range le zip dans le bucket R2 privé et crée une issue
  dans ce dépôt, avec le label `bug-joueur`. Réponse `201 {"ref": "0a1b2c3d"}` :
  le joueur voit cette référence, l'issue aussi.
- `GET /report/<id>?t=<jeton>` : le zip, depuis le lien de l'issue. Le jeton
  est un HMAC de l'identifiant par `DOWNLOAD_SECRET` : sans le lien, le zip est
  inaccessible.

Aucun secret n'est embarqué dans le jeu, qui peut être extrait : il ne connaît
que l'adresse du Worker (`$BUGREPORTUPLOAD_DEFAULT_URL`, `src/BugReportUpload.au3`).
Le jeton GitHub et le secret des liens sont des secrets du Worker.

## Garde-fous

| Contrôle | Réponse |
|---|---|
| Autre chose que `POST` avec `Content-Type: application/zip` | 405 / 415 |
| `Content-Length` absent, nul ou au-delà de 10 Mo (avant lecture du corps) | 411 / 400 / 413 |
| Plus de 3 tentatives par minute et par IP (binding de rate limiting) | 429 |
| Plus de 5 rapports acceptés par heure et par IP, ou 100 par jour au total (KV) | 429 |
| Pas un zip, `report.json` absent, illisible, au-delà de 64 Ko, format ou type inconnu, champ trop long ou du mauvais type, signalement sans description | 400 |
| Échec de R2 ou de GitHub | 502 (le zip est retiré de R2) |

Le jeu et le launcher gardent le zip en local à chaque refus ou échec, et le
joueur peut l'envoyer lui-même.

Le texte du joueur (description, contact, message d'erreur) n'entre dans
l'issue que dans des blocs de code : ni @mention, ni lien, ni HTML. L'adresse
IP ne sert qu'aux compteurs, qui expirent seuls ; elle n'est enregistrée nulle
part.

Les limites se règlent dans `wrangler.toml` (`[vars]` et `[[ratelimits]]`).

## Mise en service (une fois)

Depuis le dossier `worker/`, Node.js installé :

1. `npm install`, puis `npx wrangler login` (navigateur).
2. Dans le tableau de bord Cloudflare :
   - **R2** : activer l'offre gratuite (10 Go) ;
   - **Workers & Pages** : sous-domaine `workers.dev` du compte, `teacherstory`.
     L'adresse du Worker, `https://teacherstory-reports.teacherstory.workers.dev`,
     est écrite dans le jeu : la changer rendrait l'envoi impossible depuis les
     versions déjà installées.
3. Bucket et règle de conservation (les zips contiennent parfois une sauvegarde,
   ils sont supprimés au bout de 180 jours ; `REPORT_RETENTION_DAYS` dans
   `wrangler.toml` doit suivre, il est affiché dans les issues) :

   ```
   npx wrangler r2 bucket create teacherstory-reports
   npx wrangler r2 bucket lifecycle add teacherstory-reports expiration-180-jours reports/ --expire-days 180 --force
   ```

4. KV des compteurs : déjà créé (`teacherstory-reports-rate-limit`, son id est
   dans `wrangler.toml`). Sur un autre compte :
   `npx wrangler kv namespace create RATE_LIMIT`, puis reporter l'id.
5. Label des issues, depuis la racine du dépôt :

   ```
   gh label create bug-joueur --description "Rapport envoyé par un joueur (jeu ou launcher)" --color d73a4a
   ```

6. Déploiement : `npx wrangler deploy`.
7. Secrets du Worker :
   - `GITHUB_TOKEN` : jeton GitHub **fine-grained**, dépôt `TommyDDR/TeacherStory`
     seul, permission **Issues : Read and write** (Metadata en lecture,
     ajoutée d'office), rien d'autre, expiration à un an. À saisir quand la
     commande le demande, jamais dans un fichier :

     ```
     npx wrangler secret put GITHUB_TOKEN
     ```

   - `DOWNLOAD_SECRET` : chaîne aléatoire, que personne n'a besoin de connaître :

     ```
     node -e "process.stdout.write(require('crypto').randomBytes(32).toString('base64url'))" | npx wrangler secret put DOWNLOAD_SECRET
     ```

8. Essai : un signalement depuis le jeu (F12) doit créer une issue `bug-joueur`
   dont le lien télécharge le zip. Fermer ensuite l'issue d'essai.

Les issues sont créées au nom du propriétaire du jeton : GitHub ne lui envoie
pas de notification pour ses propres issues. Les suivre avec le filtre
`label:bug-joueur`.

## Modifier le Worker

```
npm test
npx wrangler deploy
```

`npm test` rejoue les tests (`node --test`, R2, KV et GitHub simulés). Pas de
GitHub Actions sur ce dépôt : le déploiement se fait depuis le poste.

Essai de bout en bout en local, avec R2 et KV simulés par `wrangler dev` :

1. `worker/.dev.vars` (ignoré par git) :

   ```
   GITHUB_TOKEN=github_pat_...
   DOWNLOAD_SECRET=secret-local
   ```

   Avec un vrai jeton, l'issue est réellement créée ; avec un jeton factice,
   l'envoi échoue en 502 après la lecture du rapport.
2. `npx wrangler dev --port 8787`
3. Lancer le jeu (ou le launcher) avec la variable d'environnement
   `TEACHERSTORY_REPORT_URL=http://localhost:8787/report`. Seuls HTTPS et
   localhost sont acceptés.

## Exploitation

- **Journaux** : `npx wrangler tail`, ou l'onglet Logs du Worker dans le tableau
  de bord. Chaque rapport accepté y laisse sa référence et son numéro d'issue ;
  un échec GitHub y laisse le code HTTP et la réponse.
- **Jeton GitHub expiré** (tous les envois en 502, « Issue non créée : HTTP
  401 » dans les journaux) : en créer un nouveau avec les mêmes droits, puis
  `npx wrangler secret put GITHUB_TOKEN`.
- **Changer `DOWNLOAD_SECRET`** invalide tous les liens des issues existantes.
- **Quotas de l'offre gratuite**, très au-dessus des besoins : 100 000 requêtes
  par jour, 10 Go de stockage R2, 1 000 écritures KV par jour (2 par rapport
  accepté).
