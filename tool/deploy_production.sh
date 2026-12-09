#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

"$ROOT_DIR/tool/deploy_ai_backend.sh"

cd "$ROOT_DIR"
flutter pub get
flutter build web --release
firebase deploy --only hosting
