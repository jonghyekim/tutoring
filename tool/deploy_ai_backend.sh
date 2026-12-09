#!/usr/bin/env bash
set -euo pipefail

PROJECT_ID="${PROJECT_ID:-tugether-a3dea}"
REGION="${REGION:-asia-northeast3}"
SERVICE="${SERVICE:-tugether-ai}"
SECRET_NAME="${SECRET_NAME:-tugether-gemini-api-key}"
MODEL="${GEMINI_MODEL:-gemini-3.5-flash-lite}"
ALLOWED_ORIGINS="${ALLOWED_ORIGINS:-https://tugether-a3dea.web.app,https://tugether-a3dea.firebaseapp.com}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

command -v gcloud >/dev/null || {
  echo "gcloud CLI가 필요합니다: https://cloud.google.com/sdk/docs/install" >&2
  exit 1
}

gcloud config set project "$PROJECT_ID"
gcloud services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com secretmanager.googleapis.com

if ! gcloud secrets describe "$SECRET_NAME" >/dev/null 2>&1; then
  gcloud secrets create "$SECRET_NAME" --replication-policy=automatic
fi

if [[ -z "${GEMINI_API_KEY:-}" ]]; then
  read -r -s -p "Gemini API key: " GEMINI_API_KEY
  echo
fi
[[ -n "$GEMINI_API_KEY" ]] || {
  echo "Gemini API key가 비어 있습니다." >&2
  exit 1
}
printf '%s' "$GEMINI_API_KEY" | gcloud secrets versions add "$SECRET_NAME" --data-file=-
unset GEMINI_API_KEY

RUNTIME_ACCOUNT="$SERVICE@$PROJECT_ID.iam.gserviceaccount.com"
if ! gcloud iam service-accounts describe "$RUNTIME_ACCOUNT" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$SERVICE" --display-name="Tugether AI Cloud Run"
fi
gcloud secrets add-iam-policy-binding "$SECRET_NAME" --member="serviceAccount:$RUNTIME_ACCOUNT" --role="roles/secretmanager.secretAccessor" >/dev/null

SECRET_VERSION="$(gcloud secrets versions list "$SECRET_NAME" --filter='state=ENABLED' --sort-by='~createTime' --limit=1 --format='value(name.basename())')"

deploy_args=(
  run deploy "$SERVICE"
  --source "$ROOT_DIR/backend"
  --region "$REGION"
  --service-account "$RUNTIME_ACCOUNT"
  --allow-unauthenticated
  --min-instances 0
  --max-instances 3
  --concurrency 40
  --set-env-vars "^@^FIREBASE_PROJECT_ID=$PROJECT_ID@REQUIRE_FIREBASE_AUTH=true@GEMINI_MODEL=$MODEL@ALLOWED_ORIGINS=$ALLOWED_ORIGINS"
  --set-secrets "GEMINI_API_KEY=$SECRET_NAME:$SECRET_VERSION"
)
gcloud "${deploy_args[@]}"

gcloud run services describe "$SERVICE" --region "$REGION" --format='value(status.url)'
