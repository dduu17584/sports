#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "iOS builds require macOS with Xcode." >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${PROJECT_ROOT}"

API_BASE_URL="${API_BASE_URL:-https://210.56.48.107/api}"
ALLOW_SELF_SIGNED_CERT="${ALLOW_SELF_SIGNED_CERT:-true}"
MODE="${1:-ipa}"
VERSION_LINE="$(grep '^version:' pubspec.yaml | awk '{print $2}')"
APP_VERSION="${APP_VERSION:-${VERSION_LINE%%+*}}"
APP_BUILD="${APP_BUILD:-${VERSION_LINE##*+}}"

DEFINES=(
  "--dart-define=API_BASE_URL=${API_BASE_URL}"
  "--dart-define=APP_VERSION=${APP_VERSION}"
  "--dart-define=APP_BUILD=${APP_BUILD}"
)
if [[ "${ALLOW_SELF_SIGNED_CERT}" == "true" ]]; then
  DEFINES+=("--dart-define=ALLOW_SELF_SIGNED_CERT=true")
fi

flutter pub get
flutter analyze
flutter test

if [[ "${MODE}" == "--no-codesign" ]]; then
  flutter build ios --release --no-codesign "${DEFINES[@]}"
  echo "Unsigned app: build/ios/iphoneos/Runner.app"
  exit 0
fi

flutter build ipa --release \
  "${DEFINES[@]}" \
  --export-options-plist=ios/ExportOptions.plist

echo "IPA: build/ios/ipa"
