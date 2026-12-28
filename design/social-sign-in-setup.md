# Connexion et création de compte avec Google / Apple — configuration

Les pages **Login** et **Register** affichent « Continuer avec Google »
(icône officielle `assets/images/google_g_logo.png`) et
« Continuer avec Apple » (`Icons.apple`). L'inscription classique et le design
existant restent inchangés.

## Fonctionnement

1. L'app obtient un jeton d'identité via la feuille native Google Sign-In
   (`google_sign_in` 7.x) ou Sign in with Apple (`sign_in_with_apple` 8.x,
   nonce aléatoire dont le SHA-256 est embarqué dans le jeton).
2. `POST /api/v1/auth/social/google` `{ "idToken": "…" }` ou
   `POST /api/v1/auth/social/apple`
   `{ "identityToken": "…", "nonce": "…", "fullName": "…" }`.
3. Le backend vérifie le jeton (`app/services/oauth.py`) : signature,
   émetteur, audience, expiration, e-mail vérifié, nonce pour Apple.
4. **Compte existant** : s'il est déjà vérifié, la session Lamsa est émise
   (`accessToken` / `refreshToken`, mêmes JWT que la connexion classique).
   - Un compte existant dont l'e-mail n'est **pas vérifié** n'est jamais
     rattaché automatiquement (erreur 409). Aucun rapprochement par téléphone
     n'est fait, car Google / Apple ne vérifient pas le téléphone.
5. **Nouveau compte** : rien n'est créé en base à cette étape. Le backend
   renvoie `{ "registrationRequired": true, "registrationToken": "…", "profile": {…} }`
   où `registrationToken` est un JWT signé de 15 minutes portant l'e-mail et le
   nom vérifiés par le fournisseur.
6. L'app demande **uniquement les informations manquantes** :
   - rôle **Client** ou **Professionnel** (si non déjà choisi) ;
   - téléphone (facultatif pour un client, obligatoire pour un professionnel) ;
   - pour un professionnel : les étapes établissement existantes.
7. `POST /api/v1/auth/social/complete`
   `{ "registrationToken", "role", "phone", "businessProfile" }` crée le
   compte dans PostgreSQL avec les règles de l'inscription classique
   (e-mails réservés, doublons e-mail/téléphone refusés) mais **sans OTP**
   (e-mail déjà vérifié par Google / Apple), puis renvoie la session JWT.
   Une double soumission renvoie la session du compte existant au lieu de
   créer un doublon.

## Identifiants à configurer

| Où | Variable | Valeur |
| --- | --- | --- |
| `backend-fastapi/.env` | `GOOGLE_OAUTH_CLIENT_IDS` | IDs OAuth acceptés comme audience du jeton Google, séparés par des virgules : client **iOS** (bundle `com.example.flutterApplication1`), client **Web** (Server client ID), éventuellement client Android/Web |
| `backend-fastapi/.env` | `APPLE_OAUTH_CLIENT_IDS` | Bundle ID iOS `com.example.flutterApplication1` et, pour Android/Web, l'identifiant du **Service ID** Apple |
| `ios/Flutter/OAuth.xcconfig` | `GOOGLE_IOS_CLIENT_ID` | Client OAuth Google « Application iOS » |
| `ios/Flutter/OAuth.xcconfig` | `GOOGLE_IOS_REVERSED_CLIENT_ID` | Même ID inversé (`com.googleusercontent.apps.…`) |
| `ios/Flutter/OAuth.xcconfig` | `GOOGLE_SERVER_CLIENT_ID` | Client OAuth Google **Web** (Server client ID) |
| `--dart-define` Flutter | `GOOGLE_IOS_CLIENT_ID` | Même valeur que dans `OAuth.xcconfig` |
| `--dart-define` Flutter | `GOOGLE_SERVER_CLIENT_ID` | Même valeur que dans `OAuth.xcconfig` (utilisé sur Android) |
| `--dart-define` Flutter | `APPLE_SIGN_IN_ENABLED` | `true` pour activer Sign in with Apple |
| `--dart-define` Flutter | `APPLE_WEB_CLIENT_ID` | Service ID Apple (Android / Web uniquement) |
| `--dart-define` Flutter | `APPLE_WEB_REDIRECT_URI` | URL de retour HTTPS du Service ID (Android / Web uniquement) |

Bundle / package actuels : iOS `com.example.flutterApplication1`
(`PRODUCT_BUNDLE_IDENTIFIER`), Android `com.example.flutter_application_1`.

## Configuration en une commande

Une fois les identifiants obtenus (§1 et §2), le script les applique partout
(`backend-fastapi/.env`, `ios/Flutter/OAuth.xcconfig`, `social_auth_config.json`) :

```bash
scripts/configure_social_auth.sh \
  --google-ios 1234-abc.apps.googleusercontent.com \
  --google-server 5678-xyz.apps.googleusercontent.com \
  [--google-android 9012-def.apps.googleusercontent.com] \
  [--apple-service-id com.example.lamsa.service \
   --apple-redirect-uri https://api.example.com/auth/apple/callback] \
  [--disable-apple]
```

- L'ID inversé (`com.googleusercontent.apps.…`) est calculé automatiquement.
- `social_auth_config.json` est ignoré par git ; il regroupe les `--dart-define`.
- Relancer ensuite le backend FastAPI puis l'app :

```bash
flutter run --dart-define-from-file=social_auth_config.json
```

Sans le script, les commandes manuelles équivalentes restent valables
(`--dart-define=…`, voir ci-dessous).

## 1. Google Cloud Console

Créer un projet OAuth (écran de consentement) puis les identifiants clients :

- **Application iOS** : bundle `com.example.flutterApplication1`.
- **Application Web** : sert de *Server client ID* (Android et backend).
- **Application Android** : package `com.example.flutter_application_1` +
  empreinte SHA-1 du keystore utilisé (`./gradlew signingReport`).

Backend : renseigner `GOOGLE_OAUTH_CLIENT_IDS` puis
`pip install -r requirements.txt` (ajoute `cryptography`, nécessaire à la
vérification des jetons Apple).

App Flutter :

```bash
flutter run --dart-define-from-file=social_auth_config.json
# ou sans le script :
flutter run \
  --dart-define=GOOGLE_IOS_CLIENT_ID=IOS_ID.apps.googleusercontent.com \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=SERVER_ID.apps.googleusercontent.com \
  --dart-define=APPLE_SIGN_IN_ENABLED=true
```

## 2. iOS (déjà câblé côté projet)

- `ios/Flutter/Info.plist` lit `$(GOOGLE_IOS_CLIENT_ID)`,
  `$(GOOGLE_IOS_REVERSED_CLIENT_ID)` et `$(GOOGLE_SERVER_CLIENT_ID)`
  (`GIDClientID`, `GIDServerClientID`, `CFBundleURLSchemes`).
- `ios/Flutter/OAuth.xcconfig` est inclus par `Debug.xcconfig` et
  `Release.xcconfig` : il ne reste qu'à y coller les trois valeurs.
- `ios/Runner/Runner.entitlements` contient
  `com.apple.developer.applesignin = [Default]` et est référencé par
  `CODE_SIGN_ENTITLEMENTS` dans les trois configurations Runner.
- Côté Apple Developer : activer la capability **Sign in with Apple** sur
  l'App ID `com.example.flutterApplication1` et sélectionner votre équipe dans
  Xcode (Signing & Capabilities).

## 3. Android (déjà câblé côté projet)

- `AndroidManifest.xml` déclare l'activité de retour
  `SignInWithAppleCallback` (`signinwithapple://callback`) ; `MainActivity`
  est déjà en `singleTop`.
- Google : passer `GOOGLE_SERVER_CLIENT_ID` (client Web) et enregistrer le
  client Android (package + SHA-1) dans Google Cloud Console.
- Apple (optionnel sur Android) : créer un **Service ID** + clé Sign in with
  Apple, ajouter l'URL de retour HTTPS dans Apple Developer. Cette URL doit
  rediriger vers `intent://callback?<paramètres>#Intent;package=com.example.flutter_application_1;scheme=signinwithapple;end`
  (voir le README de `sign_in_with_apple`), puis lancer :

```bash
flutter run \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=SERVER_ID.apps.googleusercontent.com \
  --dart-define=APPLE_SIGN_IN_ENABLED=true \
  --dart-define=APPLE_WEB_CLIENT_ID=com.example.lamsa.service \
  --dart-define=APPLE_WEB_REDIRECT_URI=https://api.example.com/auth/apple/callback
# ou, après le script :
flutter run --dart-define-from-file=social_auth_config.json
```

## Vérifications

- Flutter : `flutter test test/social_signup_test.dart test/register_role_test.dart`
- Backend : `pytest backend-fastapi/tests/test_oauth.py`
- Build iOS : `flutter build ios --simulator --debug`

Le backend refuse les jetons d'audience inconnue, expirés, mal signés, ou
dont l'e-mail n'est pas vérifié par le fournisseur. Un compte désactivé
(`isActive = false`) ne peut pas se connecter via Google / Apple.
