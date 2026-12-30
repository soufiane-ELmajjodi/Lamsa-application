# Vérification de compte par OTP — E-mail (Resend) et WhatsApp (Meta Cloud API)

Système existant réutilisé et complété : inscription/connexion inchangées,
codes à 6 chiffres stockés hachés, page Flutter de saisie. Aucune clé API
n'est présente dans l'application Flutter : tout passe par le backend FastAPI
et ses variables d'environnement (`.env` ignoré par git).

## Fonctionnement

1. À l'inscription (`POST /api/v1/auth/register`) ou à la connexion d'un
   compte non vérifié (`POST /api/v1/auth/login` → 403 `EMAIL_NOT_VERIFIED`),
   le backend génère un code à 6 chiffres et l'envoie selon le canal choisi :
   - **EMAIL** : e-mail HTML + texte via **Resend** ;
   - **PHONE** (libellé **WhatsApp** dans l'app) : message via l'API officielle
     **Meta WhatsApp Cloud API** (ou Twilio en secours si configuré).
2. La réponse contient `channel`, `identifier`, `resendAfterSeconds` et
   `expiresInMinutes` (5 min). L'app ouvre la page de vérification :
   e-mail/téléphone **masqué**, champ 6 chiffres, **compte à rebours
   d'expiration**, bouton **Renvoyer le code** (cooldown 60 s), erreurs,
   redirection automatique vers l'accueil une fois le code validé.
3. Endpoints FastAPI :
   - `POST /api/v1/auth/verify-email` `{ email, code }`
   - `POST /api/v1/auth/verify-otp` `{ identifier, channel: "PHONE", code }`
   - `POST /api/v1/auth/resend-verification` `{ email }`
   - `POST /api/v1/auth/resend-otp` `{ identifier, channel: "PHONE" }`
4. Un compte non vérifié ne peut ni se connecter, ni rafraîchir de session, ni
   accéder aux endpoints authentifiés.

## Sécurité

- Codes générés avec `secrets.randbelow` (6 chiffres), jamais stockés en clair :
  seul un HMAC-SHA256 poivré (`TOKEN_PEPPER`) est enregistré dans `EmailOtp`.
- Usage unique, expiration **5 minutes** (`AUTH_OTP_TTL_MINUTES`), invalidation
  des anciens codes lors d'un renvoi.
- Limite de **5 tentatives** par code (`AUTH_OTP_MAX_ATTEMPTS`), verrouillage
  de ligne en base ; renvoi limité à 1 par **60 s** (`AUTH_OTP_RESEND_SECONDS`).
- Réponses génériques pour les renvois (pas d'énumération de comptes).

## Configuration (backend-fastapi/.env)

### E-mail — Resend (offre gratuite : 3 000 e-mails/mois, 100/jour)

```env
RESEND_API_KEY=re_xxxxxxxx
EMAIL_FROM="Lamsa <onboarding@resend.dev>"
```

`onboarding@resend.dev` n'envoie qu'à l'adresse du compte Resend ; pour vos
utilisateurs, vérifiez votre propre domaine dans Resend puis mettez
`EMAIL_FROM="Lamsa <no-reply@votredomaine.ma>"`.

### WhatsApp — Meta WhatsApp Cloud API (officiel)

```env
WHATSAPP_CLOUD_ACCESS_TOKEN=...
WHATSAPP_CLOUD_PHONE_NUMBER_ID=...
WHATSAPP_CLOUD_TEMPLATE_NAME=lamsa_otp
WHATSAPP_CLOUD_TEMPLATE_LANGUAGE=fr
WHATSAPP_CLOUD_API_VERSION=v23.0
```

1. Créer une app sur https://developers.facebook.com → produit **WhatsApp** →
   API Setup : récupérer le **Phone number ID** et un **access token**
   (temporaire 24 h pour tester, permanent via un utilisateur système).
2. Créer un **modèle de message** (catégorie Authentification/Utilitaire)
   approuvé par Meta avec une variable `{{1}}` pour le code, par exemple :
   « Votre code Lamsa est {{1}}. Il expire dans 5 minutes. »
   Renseigner son nom et sa langue. Sans modèle, l'API envoie un texte simple,
   accepté uniquement dans une fenêtre de 24 h ouverte par l'utilisateur.
3. Ajouter les destinataires de test dans le numéro de test Meta.

**Gratuit / payant** : le numéro de test Meta et les messages vers les
numéros de test vérifiés sont gratuits. En production, les messages de modèle
(authentification) sont **facturés par Meta** (moyen de paiement requis dans
WhatsApp Manager) — dites-le avant d'activer un numéro de production.

L'ancien mode Twilio reste disponible en secours (`TWILIO_ACCOUNT_SID`,
`TWILIO_AUTH_TOKEN`, `TWILIO_WHATSAPP_FROM`, `TWILIO_WHATSAPP_CONTENT_SID`) et
n'est utilisé que si la Cloud API n'est pas configurée.

### Mode test local sans vrais messages

```env
AUTH_REQUIRE_EMAIL_VERIFICATION=true
AUTH_OTP_TTL_MINUTES=5
AUTH_OTP_DEV_LOG_CODES=true
```

En développement et sans clé provider, le code est écrit dans les logs du
backend (`DEV OTP e-mail for …` / `DEV OTP WhatsApp for …`). Jamais en
production (`NODE_ENV=production`).

## Tests

- `pytest backend-fastapi/tests/test_otp.py` : hachage, TTL 5 min, cooldown,
  tentatives, expiration, vérification e-mail/WhatsApp, blocage de connexion,
  payload Resend, payload Meta Cloud API (modèle + texte), erreurs provider,
  fallback Twilio et mode log.
- `flutter test test/auth_verify_test.dart test/register_role_test.dart` :
  masquage, compte à rebours, expiration, renvoi, activation e-mail/WhatsApp,
  libellés WhatsApp à l'inscription.
