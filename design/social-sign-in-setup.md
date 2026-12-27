# Inscription avec Google / Apple — configuration

L'écran de création de compte client affiche deux boutons :

- **Continuer avec Google** (icône officielle `assets/images/google_g_logo.png`)
- **Continuer avec Apple** (`Icons.apple`)

Le code est complet des deux côtés (app Flutter + API FastAPI). Tant que les
identifiants ci-dessous ne sont pas renseignés, chaque bouton affiche un
message clair (« La connexion Google / Apple n'est pas encore configurée. »)
et aucun compte n'est créé. Seuls les **comptes client** peuvent être ouverts
par Google / Apple ; le formulaire professionnel reste e-mail / téléphone.

## Flux

1. L'app obtient un jeton d'identité via la feuille native Google Sign-In
   (`google_sign_in` 7.x) ou Sign in with Apple (`sign_in_with_apple` 8.x,
   avec un nonce aléatoire dont le SHA-256 est embarqué dans le jeton).
2. `POST /api/v1/auth/social/google` `{ "idToken": "…" }` ou
   `POST /api/v1/auth/social/apple` `{ "identityToken": "…", "nonce": "…", "fullName": "…" }`.
3. Le backend vérifie le jeton auprès du fournisseur
   (`app/services/oauth.py`) : signature, émetteur, audience, expiration,
   e-mail vérifié, nonce pour Apple.
4. `auth_service.social_login` ouvre une session Lamsa (`accessToken`,
   `refreshToken`, `user`) : crée un compte `CLIENT` vérifié si l'e-mail est
   inconnu, sinon rattache et connecte le compte existant.

## 1. Google Cloud Console

Créer un projet OAuth (écran de consentement) puis trois identifiants
clients si nécessaire :

| Client OAuth | Utilisé pour |
| --- | --- |
| Application iOS | Bundle ID de l'app (actuellement `com.example.flutter_application_1`) |
| Application Android | Package `com.example.flutter_application_1` + empreinte SHA-1 du keystore |
| Application Web | « Server client ID » pour Android / audience backend |

### Backend (`backend-fastapi/.env`)

```env
GOOGLE_OAUTH_CLIENT_IDS=IOS_CLIENT_ID.apps.googleusercontent.com,SERVER_CLIENT_ID.apps.googleusercontent.com
```

Installer la nouvelle dépendance :

```bash
pip install -r requirements.txt   # ajoute cryptography (vérification Apple)
```

### App Flutter

```bash
flutter run \
  --dart-define=GOOGLE_IOS_CLIENT_ID=IOS_CLIENT_ID.apps.googleusercontent.com \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=SERVER_CLIENT_ID.apps.googleusercontent.com
```

Sur iOS, ajouter aussi l'URL scheme inversé du client iOS dans
`ios/Runner/Info.plist` (obligatoire pour le retour de la feuille Google) :

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>com.googleusercontent.apps.IOS_CLIENT_ID</string>
    </array>
  </dict>
</array>
```

Sur Android, la configuration Google Services (ou le `serverClientId` passé
à `GoogleSignIn.initialize`) utilise le client Web.

## 2. Sign in with Apple

1. Dans le portail Apple Developer : activer la capability **Sign in with
   Apple** sur l'App ID (`com.example.flutter_application_1`).
2. Dans Xcode (target `Runner` → Signing & Capabilities), ajouter la
   capability **Sign in with Apple** (crée le fichier `.entitlements`).
3. Backend : déclarer le bundle ID comme audience acceptée :

```env
APPLE_OAUTH_CLIENT_IDS=com.example.flutter_application_1
```

4. App Flutter : activer le bouton une fois l'entitlement en place :

```bash
flutter run --dart-define=APPLE_SIGN_IN_ENABLED=true
```

## Vérifications

- Flutter : `flutter test test/social_signup_test.dart`
- Backend : `pytest backend-fastapi/tests/test_oauth.py`

Le backend refuse les jetons dont l'audience n'est pas listée, expirés,
signés par une autre clé, ou dont l'e-mail n'est pas vérifié par le
fournisseur. Un compte désactivé (`isActive = false`) ne peut pas se connecter
via Google / Apple.
