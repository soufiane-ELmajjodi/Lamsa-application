#!/usr/bin/env bash
# Applique les identifiants Google / Apple partout où ils sont nécessaires :
#   - backend-fastapi/.env        (GOOGLE_OAUTH_CLIENT_IDS, APPLE_OAUTH_CLIENT_IDS)
#   - ios/Flutter/OAuth.xcconfig  (GIDClientID, URL scheme inversé, GIDServerClientID)
#   - social_auth_config.json     (flutter run --dart-define-from-file=…)
#
# Voir design/social-sign-in-setup.md pour savoir où trouver ces identifiants.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XCCONFIG="$ROOT/ios/Flutter/OAuth.xcconfig"
ENV_FILE="$ROOT/backend-fastapi/.env"
ENV_EXAMPLE="$ROOT/backend-fastapi/.env.example"
DART_CONFIG="$ROOT/social_auth_config.json"

GOOGLE_IOS=""
GOOGLE_SERVER=""
GOOGLE_ANDROID=""
APPLE_BUNDLE="com.example.flutterApplication1"
APPLE_SERVICE=""
APPLE_REDIRECT=""
APPLE_ENABLED="true"

usage() {
  cat <<'EOF'
Usage :
  scripts/configure_social_auth.sh \
    --google-ios <ID>.apps.googleusercontent.com \
    --google-server <ID>.apps.googleusercontent.com \
    [--google-android <ID>.apps.googleusercontent.com] \
    [--apple-bundle-id com.example.flutterApplication1] \
    [--apple-service-id <service id> --apple-redirect-uri <https://…>] \
    [--disable-apple]

Exemple (Google + Apple iOS) :
  scripts/configure_social_auth.sh \
    --google-ios 1234-abc.apps.googleusercontent.com \
    --google-server 5678-xyz.apps.googleusercontent.com

Apple sur Android en plus : ajouter --apple-service-id et --apple-redirect-uri.

Où trouver ces identifiants : design/social-sign-in-setup.md.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --google-ios) GOOGLE_IOS="${2:-}"; shift 2 ;;
    --google-server) GOOGLE_SERVER="${2:-}"; shift 2 ;;
    --google-android) GOOGLE_ANDROID="${2:-}"; shift 2 ;;
    --apple-bundle-id) APPLE_BUNDLE="${2:-}"; shift 2 ;;
    --apple-service-id) APPLE_SERVICE="${2:-}"; shift 2 ;;
    --apple-redirect-uri) APPLE_REDIRECT="${2:-}"; shift 2 ;;
    --disable-apple) APPLE_ENABLED="false"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Option inconnue : $1" >&2; usage >&2; exit 2 ;;
  esac
done

existing_xcconfig_value() {
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$XCCONFIG" 2>/dev/null \
    | head -1 | tr -d '[:space:]'
}

# Keep previously configured values when an argument is omitted.
[ -z "$GOOGLE_IOS" ] && GOOGLE_IOS="$(existing_xcconfig_value GOOGLE_IOS_CLIENT_ID)"
[ -z "$GOOGLE_SERVER" ] && GOOGLE_SERVER="$(existing_xcconfig_value GOOGLE_SERVER_CLIENT_ID)"

if [ -z "$GOOGLE_IOS" ] && [ -z "$GOOGLE_SERVER" ]; then
  echo "Aucun identifiant Google fourni (--google-ios / --google-server)." >&2
  usage >&2
  exit 2
fi

validate_google_id() {
  case "$1" in
    *.apps.googleusercontent.com)
      if [ "${1%.apps.googleusercontent.com}" = "$1" ] || [ -z "${1%.apps.googleusercontent.com}" ]; then
        echo "Identifiant Google invalide : $1" >&2
        exit 2
      fi
      ;;
    *)
      echo "Identifiant Google invalide : $1 (doit finir par .apps.googleusercontent.com)" >&2
      exit 2
      ;;
  esac
}

[ -n "$GOOGLE_IOS" ] && validate_google_id "$GOOGLE_IOS"
[ -n "$GOOGLE_SERVER" ] && validate_google_id "$GOOGLE_SERVER"
[ -n "$GOOGLE_ANDROID" ] && validate_google_id "$GOOGLE_ANDROID"

REVERSED=""
if [ -n "$GOOGLE_IOS" ]; then
  REVERSED="com.googleusercontent.apps.${GOOGLE_IOS%.apps.googleusercontent.com}"
fi

if [ "$APPLE_ENABLED" = "true" ] && [ -n "$APPLE_SERVICE" ]; then
  case "$APPLE_REDIRECT" in
    https://*) ;;
    *) echo "--apple-redirect-uri doit être une URL https:// quand --apple-service-id est fourni." >&2; exit 2 ;;
  esac
fi

if [ -n "$GOOGLE_IOS" ] && [ -z "$GOOGLE_SERVER" ]; then
  echo "Note : --google-server (client Web) est recommandé pour Android et pour le backend." >&2
fi

# 1. iOS Info.plist values (GIDClientID, URL scheme, GIDServerClientID).
cat > "$XCCONFIG" <<EOF
// Généré par scripts/configure_social_auth.sh — voir design/social-sign-in-setup.md.
GOOGLE_IOS_CLIENT_ID = $GOOGLE_IOS
GOOGLE_IOS_REVERSED_CLIENT_ID = $REVERSED
GOOGLE_SERVER_CLIENT_ID = $GOOGLE_SERVER
EOF

# 2. Backend .env (créé depuis .env.example s'il n'existe pas encore).
GOOGLE_IDS="$GOOGLE_IOS"
[ -n "$GOOGLE_SERVER" ] && GOOGLE_IDS="${GOOGLE_IDS:+$GOOGLE_IDS,}$GOOGLE_SERVER"
[ -n "$GOOGLE_ANDROID" ] && GOOGLE_IDS="${GOOGLE_IDS:+$GOOGLE_IDS,}$GOOGLE_ANDROID"
APPLE_IDS=""
if [ "$APPLE_ENABLED" = "true" ]; then
  APPLE_IDS="$APPLE_BUNDLE"
  [ -n "$APPLE_SERVICE" ] && APPLE_IDS="$APPLE_IDS,$APPLE_SERVICE"
fi

python3 - "$ENV_FILE" "$ENV_EXAMPLE" "$GOOGLE_IDS" "$APPLE_IDS" <<'PY'
import pathlib
import sys

env_path = pathlib.Path(sys.argv[1])
example_path = pathlib.Path(sys.argv[2])
updates = {
    "GOOGLE_OAUTH_CLIENT_IDS": sys.argv[3],
    "APPLE_OAUTH_CLIENT_IDS": sys.argv[4],
}

if not env_path.exists():
    env_path.write_text(example_path.read_text() if example_path.exists() else "")

lines = env_path.read_text().splitlines()
out = []
seen = set()
for line in lines:
    stripped = line.lstrip()
    if "=" in line and not stripped.startswith("#"):
        key = line.split("=", 1)[0].strip()
        if key in updates:
            out.append(f"{key}={updates[key]}")
            seen.add(key)
            continue
    out.append(line)
for key, value in updates.items():
    if key not in seen:
        out.append(f"{key}={value}")
env_path.write_text("\n".join(out).rstrip("\n") + "\n")
PY

# 3. Flutter dart-defines used by NativeSocialAuthService.
python3 - "$DART_CONFIG" "$GOOGLE_IOS" "$GOOGLE_SERVER" "$APPLE_ENABLED" "$APPLE_SERVICE" "$APPLE_REDIRECT" <<'PY'
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
google_ios, google_server, apple_enabled, apple_service, apple_redirect = sys.argv[2:7]
config = {}
if google_ios:
    config["GOOGLE_IOS_CLIENT_ID"] = google_ios
if google_server:
    config["GOOGLE_SERVER_CLIENT_ID"] = google_server
config["APPLE_SIGN_IN_ENABLED"] = apple_enabled == "true"
if apple_enabled == "true" and apple_service and apple_redirect:
    config["APPLE_WEB_CLIENT_ID"] = apple_service
    config["APPLE_WEB_REDIRECT_URI"] = apple_redirect
path.write_text(json.dumps(config, indent=2) + "\n")
PY

echo "Configuration appliquée :"
echo "  - backend-fastapi/.env        (GOOGLE_OAUTH_CLIENT_IDS, APPLE_OAUTH_CLIENT_IDS)"
echo "  - ios/Flutter/OAuth.xcconfig  (Info.plist Google Sign-In)"
echo "  - social_auth_config.json     (dart-defines Flutter)"
echo
echo "Étapes suivantes :"
echo "  1. Redémarrer le backend FastAPI (pip install -r requirements.txt si besoin)."
echo "  2. flutter run --dart-define-from-file=social_auth_config.json"
echo "  3. Apple : vérifier l'équipe de signature et la capability Sign in with Apple dans Xcode."
