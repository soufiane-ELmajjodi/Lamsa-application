# Lamsa API — FastAPI

Backend **unique** du projet (le backend Express/Node a été supprimé le 2026-10-24). FastAPI réutilise le
schéma PostgreSQL créé par Prisma : le schéma, les migrations et le SQL de contraintes sont conservés dans
`prisma/`, et `prisma/schema.sql` permet d'initialiser une base neuve sans Node.

## Démarrage

```bash
cd backend-fastapi
python3 -m venv .venv
.venv/bin/pip install -r requirements-dev.txt
cp .env.example .env          # puis renseigner les secrets
.venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 4001 --reload
```

- Documentation interactive : <http://localhost:4001/api/docs>
- OpenAPI brut (chemin compatible Express) : <http://localhost:4001/api/docs.json>
- Santé (ping DB) : <http://localhost:4001/health>

Le schéma n'est **pas** créé par FastAPI : `prisma/schema.sql` (dump complet : types, tables, index,
contraintes CHECK et contrainte d'exclusion) est la source de vérité pour une base neuve.
Pour une base existante, appliquer la migration `prisma/migrations/20261102225000_business_registration_profile/migration.sql`
afin d'ajouter les activités et spécialités au profil salon.

```bash
createdb -p 5433 lhla9_dev
psql -p 5433 -d lhla9_dev -f prisma/schema.sql
```

Les migrations Prisma d'origine restent dans `prisma/migrations/` à titre d'historique, et
`prisma/sql/00_extensions_and_constraints.sql` reste exécutable sur une base existante.

Seed de démonstration (mêmes données que l'ancien seed Prisma, porté en Python) :

```bash
.venv/bin/python scripts/seed.py
# compte client : yasmine@demo.lhla9.ma / Demo1234!
```

Ce seed est **strictement réservé au développement** : les comptes du domaine `demo.lhla9.ma` restent en
base (aucune donnée existante n'est supprimée), mais l'API publique les exclut systématiquement. Une base
sans professionnel réel renvoie donc un catalogue vide, et l'application affiche l'état « aucun
professionnel disponible ».

## Visibilité publique des salons

Un salon n'apparaît dans `/salons`, `/categories`, `/cities`, le détail, les professionnels, les horaires,
les disponibilités et les favoris que si **toutes** ces conditions sont réunies :

1. `status = APPROVED` (validation administrateur) ;
2. le compte propriétaire est actif, avec le rôle `SALON_OWNER` ou `ADMIN` ;
3. le propriétaire n'est pas un compte de démonstration (`DEMO_ACCOUNT_EMAIL_DOMAIN`, par défaut
   `demo.lhla9.ma`) ;
4. le salon possède au moins une prestation active (profil complet et réservable).

Les profils membres d'équipe liés à un compte utilisateur désactivé sont également masqués. Les routes
owner/admin conservent l'accès complet aux salons en attente, suspendus ou de démonstration.

## Vérification e-mail / téléphone (OTP)

L'app force l'authentification : aucune session n'est créée avant la vérification du compte.

- **Deux méthodes d'inscription** : e-mail (Resend) ou téléphone (WhatsApp/Twilio).
- **Resend** : `RESEND_API_KEY`, `EMAIL_FROM`. L'expéditeur doit être vérifié dans Resend.
- **WhatsApp/Twilio** : `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_WHATSAPP_FROM` et
  `TWILIO_WHATSAPP_CONTENT_SID` (template d'authentification approuvé par Meta, code dans `{{1}}`).
  Sans template, un message `Body` est utilisé (sandbox / fenêtre de 24 h).
- **Code** : 6 chiffres, stocké haché (HMAC + `TOKEN_PEPPER`), valable `AUTH_OTP_TTL_MINUTES` (10 min),
  `AUTH_OTP_MAX_ATTEMPTS` (5) tentatives, renvoi après `AUTH_OTP_RESEND_SECONDS` (60 s).
- **Inscription** : le compte (et le salon professionnel) reste inactif tant que le code n'est pas vérifié.
  Le salon passe `APPROVED` après vérification si `AUTO_APPROVE_NEW_SALONS=true`.
- **Connexion non vérifiée** : `403 EMAIL_NOT_VERIFIED` avec `{channel, identifier, resendAfterSeconds}`.
- **Endpoints** : `POST /auth/verify-otp`, `POST /auth/resend-otp` (génériques), plus les anciens
  `verify-email` / `resend-verification` pour compatibilité.
- **Développement sans provider** : `AUTH_OTP_DEV_LOG_CODES=true` écrit le code dans les logs
  (`DEV OTP e-mail …` / `DEV OTP WhatsApp …`) ; interdit en production.
- **Maintenance** : mot de passe oublié reste par e-mail (`forgot-password` / `reset-password`).
- Endpoints : `POST /auth/verify-email`, `POST /auth/resend-verification`, `POST /auth/forgot-password`,
  `POST /auth/reset-password`.

## Tests

```bash
.venv/bin/pytest -q
```

53 tests unitaires couvrent les créneaux, les exceptions d'horaires, les transitions de statut, les codes OTP,
les JWT, le hachage des tokens, les conversions horaires, les règles de visibilité publique et les permissions
d'abonnement (essai, expiration, fonctionnalité verrouillée, plan requis). Un smoke test complet (45 vérifications :
auth, réservation, avis, favoris, owner, professionnel, admin) a été exécuté contre la base de dev,
ainsi qu'un test de concurrence (deux réservations simultanées → un 201 et un 409 `SLOT_UNAVAILABLE`).
Le cycle d'abonnement complet (essai PRO → demande BASIC → validation admin → ACTIVE → contrôle d'accès) a été
vérifié en direct sur les routes HTTP et en base.

## Endpoints (parité avec Express)

| Groupe | Préfixe | Contenu |
|---|---|---|
| Auth | `/api/v1/auth` | register (profil client ou salon propriétaire), vérification e-mail (Resend) ou téléphone (WhatsApp/Twilio) par code à 6 chiffres, renvoi de code, login par e-mail ou téléphone (bloqué si le compte n'est pas vérifié), refresh (rotation + détection de réutilisation), logout, me, forgot/reset password par OTP |
| Catalogue | `/api/v1/cities`, `/categories`, `/services` | villes avec `salonCount`, catégories filtrables par audience, toutes les prestations actives des salons publics |
| Feed | `/api/v1/feed`, `/api/v1/owner/posts` | publications photo/vidéo des salons, likes, commentaires, filtres thème/ville ; publication owner avec upload média |
| Salons | `/api/v1/salons` | liste filtrée/triée/paginée, détail (+ `isFavorite`), services, avis, création/modification, images (max 12) |
| Horaires | `/api/v1/salons/.../opening-hours`, `/api/v1/owner/...` | horaires hebdomadaires, exceptions datées (salon et professionnel) |
| Professionnels | `/api/v1/salons/.../professionals`, `/api/v1/owner/...`, `/api/v1/professional/...` | staff public, CRUD owner, assignation de prestations, self-service du compte PROFESSIONNEL |
| Prestations | `/api/v1/owner/services/...` | création, modification, activation ; recalcul de `Salon.minPrice` |
| Disponibilités | `/api/v1/availability` | créneaux calculés dans le fuseau du salon (luxon → zoneinfo) |
| Réservations | `/api/v1/bookings`, `/owner/bookings`, `/professional/bookings` | création SERIALIZABLE + verrou consultatif + contrainte d'exclusion, listes, détail + permissions, annulation, transitions owner |
| Avis | `/api/v1/salons/:id/reviews`, `/api/v1/reviews` | dépôt après prestation terminée, liste publique et liste personnelle, recalcul de la note |
| Favoris | `/api/v1/salons/:id/favorite`, `/api/v1/favorites` | ajout/suppression idempotents, liste |
| Utilisateurs | `/api/v1/users/me` | profil + compteurs, mise à jour, changement de mot de passe (révocation des refresh tokens) |
| Admin | `/api/v1/admin` | utilisateurs, salons, avis, villes, catégories, statistiques |

## Choix de portage

- `SERIALIZABLE` + `pg_advisory_xact_lock(hashtext('booking:…'))` + revalidation, avec un retry sur
  `40001`/`40P01` et mapping de la violation d'exclusion `23P01` en `409 SLOT_UNAVAILABLE`.
- Refresh tokens opaques (384 bits) stockés en HMAC-SHA256 avec le pepper ; réutilisation d'un token
  révoqué ⇒ révocation de toute la famille.
- JWT HS256, issuer `lhla9-api`, audience `lhla9-app` — **compatibles avec les tokens Express**.
- Réponses `{ "data": … }` / `{ "data": […], "meta": … }`, erreurs `{ "error": { code, message, details? } }`
  et mêmes messages français.
- CORS : origines configurées + tout `localhost`/`127.0.0.1` en développement (port aléatoire de Flutter web).

## Différences assumées

- Les chemins publics dupliqués d'Express (`/salons/salons/:id/opening-hours` et
  `/salons/salons/:id/professionals`) sont servis **ainsi que** les chemins documentés (`/salons/:id/...`).
- L'ordre des résultats à clé de tri égale n'est pas garanti (il ne l'était pas non plus côté Express).
- Le bug `z.coerce.boolean()` d'Express (`?isActive=false` → `true`) n'est pas reproduit : le filtre
  booléen admin fonctionne correctement.
- Les erreurs de JSON malformé renvoient 422/400 (FastAPI) au lieu du 500 d'Express.
- Limites de débit en mémoire par processus (comme Express), à remplacer par Redis en multi-instance.
- Le seed recrée les avis/réservations de démonstration à chaque exécution (comportement identique
  au seed Express d'origine).

## Brancher l'application Flutter

L'app pointe par défaut sur `http://localhost:4001/api/v1` :

```bash
flutter run -d chrome --web-port=3000
```

Pour une autre machine ou un téléphone physique :

```bash
flutter run --dart-define=API_BASE_URL=http://<IP-DU-MAC>:4001/api/v1
```

## Chat temps réel (client ⇄ professionnel)

REST (auth requise) :

- `POST /api/v1/conversations` — un client démarre depuis un salon ; un salon/professionnel
  démarre avec un client qui a une réservation chez lui (`clientId` + `salonId`).
- `GET /api/v1/conversations` — liste + compteur de non-lus + statut du dernier message.
- `GET /api/v1/conversations/:id/messages` — historique (marque les messages reçus comme lus).
- `POST /api/v1/conversations/:id/messages` — envoi.
- `POST /api/v1/conversations/:id/read` — accusé de lecture explicite.
- `POST /api/v1/conversations/ws-ticket` — ticket opaque, usage unique, valable 60 s.

WebSocket : `GET /api/v1/ws/chat?ticket=<ticket>` (jamais le JWT dans l'URL).

- Serveur → client : `message.new`, `message.read`, `pong`, `error`.
- Client → serveur : `{"type":"read","conversationId":…}`,
  `{"type":"message.send","conversationId":…,"body":…}`, `{"type":"ping"}`.
- Chaque événement revérifie l'appartenance à la conversation ; un non-participant reçoit un 404
  côté REST et aucun événement côté socket.
- Le numéro de téléphone du client n'est pas exposé dans les conversations.
- Le hub et les tickets sont en mémoire : un seul worker Uvicorn (à remplacer par Redis en multi-instance).

## Avis et notes dynamiques

- Un avis est lié au salon **et** au professionnel de la réservation (`Review.professionalId`).
- Seul un client ayant une réservation `COMPLETED` peut noter (1 à 5) ; un seul avis par réservation.
- Les moyennes `Salon.ratingAvg/ratingCount` et `Professional.ratingAvg/ratingCount` sont
  recalculées par le trigger PostgreSQL `Review_rating_refresh` (insertion, modification,
  publication/dépublication, suppression), en plus des recalculs applicatifs.
- `GET /api/v1/professionals/:id` renvoie le profil public, la note agrégée et les 20 derniers avis publiés.
- Classement : professionnels notés d'abord (étoiles décroissantes, puis nombre d'avis),
  ensuite les nouveaux talents (sans avis) avec `isNew: true` — ils restent toujours visibles.

## Centre de notifications

Table `Notification` par utilisateur (type, titre, corps, données JSON, lu/non lu).

- Événements couverts : réservation créée, confirmée, refusée, modifiée/annulée/terminée,
  nouveau message et nouvel avis.
- `GET /api/v1/notifications` (liste + `meta.unreadCount`), `GET /notifications/unread-count`,
  `POST /notifications/:id/read`, `POST /notifications/read-all`.
- Temps réel via le WebSocket existant : `notification.new` (avec le compteur non lu) et
  `notification.read`. Le hub/les tickets sont en mémoire (un seul worker Uvicorn).
- Ouvrir une conversation marque automatiquement ses notifications de message comme lues.
- Les notifications de messages sont regroupées : une seule notification non lue par conversation.
- Chaque utilisateur ne voit et ne lit que ses propres notifications (404 sinon).

## Abonnements & permissions

Deux offres actives — **Basic 49 DH**, **Pro 99 DH**. **Business 199 DH** a été retiré de la vente (ligne conservée inactive ; les abonnements Business existants restent intacts).

- `Subscription` : un abonnement par compte `SALON_OWNER` (`TRIAL`, `ACTIVE`, `EXPIRED`, `CANCELLED`).
  Le statut effectif est recalculé à partir de `currentPeriodEnd` : un abonnement arrivé à échéance est
  bloquant même si la ligne est encore marquée `TRIAL`/`ACTIVE`.
- `SubscriptionFeature` : liste des fonctionnalités activées par offre, modifiable par l'admin. Les
  fonctionnalités « bientôt » (`promotions`, `advanced_stats`, `premium_visibility`, `monthly_reports`,
  `employee_accounts`, `employee_schedules`, `employee_stats`, `business_reports`, `priority_support`)
  sont visibles mais pas encore implémentées.
- `SubscriptionPayment` : demande de paiement **manuelle** (`PENDING`), vérifiée par un administrateur
  (`PAID`) avant toute activation. Aucun faux paiement ni activation côté client.
- `SubscriptionHistory` : journal append-only (essai, demande, activation, mise à jour admin).

### Routes professionnelles

| Route | Rôle |
|---|---|
| `GET /api/v1/subscriptions/me` | abonnement courant, plans et catalogue de fonctionnalités (crée l'essai PRO s'il manque) |
| `GET /api/v1/subscriptions/plans` | plans actifs + catalogue |
| `POST /api/v1/subscriptions/request` | crée une demande `PENDING` (aucune activation) |
| `GET /api/v1/subscriptions/payments` | historique des paiements du professionnel |
| `GET /api/v1/subscriptions/history` | journal de l'abonnement |

### Routes administrateur

`GET /api/v1/admin/subscriptions` (filtres `q`, `status`, `plan`), `GET /admin/subscriptions/metrics`
(MRR des abonnements actifs), `PATCH /admin/subscriptions/:userId` (statut, prolongation, offre),
`POST /admin/subscriptions/:userId/renew`, `GET /admin/subscription-plans`,
`PATCH /admin/subscription-plans/:planId`, `PUT /admin/subscription-plans/:planId/features/:key`,
`GET /admin/subscription-payments`, `POST /admin/subscription-payments/:id/verify`.

### Contrôles appliqués côté serveur

- Abonnement inactif : upload/modification de photos, horaires, prestations, publications du feed,
  gestion d'équipe et création de salons refusés (`403 SUBSCRIPTION_INACTIVE`) ; **nouvelles
  réservations chez ce professionnel bloquées** (`SUBSCRIPTION_INACTIVE`).
- Fonctionnalité verrouillée : `403 PLAN_UPGRADE_REQUIRED` avec `details.requiredPlan`
  (profil et prix du plan minimal qui la débloque).
- `video_portfolio` → PRO ; `staff_management` et `multi_branch` → BUSINESS. Les données existantes
  restent intactes : l'expiration bloque les écritures, elle ne supprime rien.
- Les nouveaux comptes `SALON_OWNER` démarrent un essai **PRO de 7 jours**. Les professionnels déjà
  présents lors de la migration ont reçu le même essai.

### Compte administrateur

Aucun compte admin n'est créé automatiquement. Inscrivez-vous normalement dans l'application, puis :

```bash
cd backend-fastapi
.venv/bin/python scripts/make_admin.py votre-adresse@exemple.ma
```

Reconnectez-vous : le menu Profil affiche **Administration Lamsa** (abonnements, paiements manuels,
offres, prix et fonctionnalités).

## Outils réels inclus dans les formules

Les fonctionnalités ne sont pas seulement affichées : chaque action est contrôlée côté API.

### PRO
- **Promotions & réductions** : création, modification, suppression, activation; une remise en
  pourcentage ou montant fixe s'applique automatiquement à la meilleure offre active au moment de la
  réservation (`originalPrice`, `discountAmount`, `promotionId` conservés sur la réservation).
  Routes `/owner/salons/:id/promotions`, `/owner/promotions/:id`.
- **Statistiques avancées** : réservations, chiffre d'affaires, panier moyen, nouveaux clients,
  clients fidèles, note, prestations populaires et série journalière — `/owner/salons/:id/stats`.
- **Rapports mensuels** — `/owner/salons/:id/reports/monthly`.
- **Visibilité premium** : les salons dont l'abonnement actif inclut `premium_visibility` remontent
  en premier dans les résultats de recherche (tri secondaire conservé).
- `video_portfolio` reste la permission d'upload vidéo.

### BUSINESS
- **Comptes employés avec connexion** : création d'un `User` `PROFESSIONAL` lié à une fiche
  `Professional`, mot de passe haché; routes `/owner/salons/:id/employees` et
  `/owner/employees/:id`. L'employé se connecte dans l'application et n'accède qu'à ses propres
  réservations (`/professional/bookings`), son profil et son planning.
- **Plannings individuels** : table `ProfessionalSchedule`, remplace les horaires du salon pour cet
  employé dans le calcul des créneaux; `/owner/employees/:id/schedule`, lecture
  `/professional/schedule`.
- **Assignation de réservations** : `PATCH /owner/bookings/:id/professional` (employé du même salon
  uniquement, réservations en attente/confirmées).
- **Départements** : `/owner/salons/:id/departments`; chaque prestation peut être rattachée à un
  département (`departmentId`).
- **Multi-branche** : `POST /api/v1/salons` (permission `multi_branch`) et ajout d'établissement
  depuis l'espace professionnel.
- **Rapports business** : `/owner/salons/:id/reports/business` (totaux, toutes les branches,
  prestations et performance des employés).
- Statistiques employés incluses dans `/owner/salons/:id/stats` lorsque la formule Business est
  active; les formules BASIC/PRO reçoivent `403 PLAN_UPGRADE_REQUIRED`.

Chaque route vérifie l'appartenance du salon (`assert_salon_access`) : un professionnel ne peut ni
lire ni modifier les données d'un autre salon. Les tests E2E ont été exécutés avec trois comptes
séparés BASIC, PRO et BUSINESS, ainsi qu'un compte employé.

## Stories (24 h)

- Tables `Story` (media, auteur, salon, `expiresAt` = création + 24 h) et `StoryView`
  (une vue par utilisateur). Migration `20261207180000_stories`.
- `GET /api/v1/feed/stories` : groupes par salon, triés non-vus d’abord; les stories des
  salons publics et les propres stories du professionnel sont incluses. Anneau vu/non-vu.
- `POST /api/v1/feed/stories/:id/view` : marque la story comme vue.
- `POST /api/v1/owner/stories` (multipart `salonId`, `file`, `caption`) : photo sur toute
  formule active, vidéo si `video_portfolio` (PRO). `GET /owner/stories?salonId=`,
  `DELETE /owner/stories/:id`.
- Fichiers sous `uploads/stories/<salonId>/`; les stories expirées sont filtrées par
  `expiresAt` (les données restent en base).
- Flutter : barre de stories sous l’en-tête du feed (anneaux), viewer plein écran avec
  progression automatique, création « + Story » / « + Post » pour les comptes
  professionnels, choix de l’établissement si plusieurs.

## Parcours d’inscription professionnel avec formule

- `GET /api/v1/subscription-plans` (public, sans authentification) renvoie les offres actives et
  le catalogue de fonctionnalités pour l’écran de choix affiché avant la connexion/inscription
  professionnelle. Les inscriptions client ne passent pas par cet écran et restent inchangées.
- `POST /api/v1/auth/register` accepte `planCode` (`BASIC`, `PRO` ou `BUSINESS`) uniquement pour les
  comptes `SALON_OWNER`.
- **Seul BASIC offre l’essai gratuit de 7 jours** (`trialDays = 7`) avec exactement ses
  fonctionnalités. PRO et BUSINESS ont `trialDays = 0` : l’inscription crée l’abonnement au plan
  choisi en statut `PENDING` et une demande de paiement manuelle `PENDING`; les fonctionnalités
  restent verrouillées jusqu’à la validation admin (`verify_payment`), puis 30 jours d’accès.
- Sans `planCode` (anciens clients/appareils), un nouvel espace professionnel reçoit l’essai BASIC
  de 7 jours. Les abonnements déjà existants ne sont ni modifiés ni migrés.
- Après expiration de l’essai BASIC, les permissions payantes sont bloquées par les mêmes contrôles
  d’abonnement ; le paiement reste validé par l’administration.

## Notifications d’abonnement

- Les administrateurs reçoivent une notification `subscription` lors d’une demande de formule ou
  d’une inscription PRO/BUSINESS avec paiement en attente. Le centre de notifications et l’icône
  cloche de l’écran d’administration affichent le compteur non lu.
- Le professionnel reçoit une notification `subscription_active` après la validation du paiement.
- Le centre ouvre l’administration (onglet Paiements) pour un admin et la page d’abonnement pour un
  professionnel.
# Lamsa-application
