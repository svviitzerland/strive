#!/bin/bash
# Generates Strive.xcodeproj with XcodeGen from project.yml and config/local.env.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v xcodegen >/dev/null || { echo "XcodeGen is required: brew install xcodegen"; exit 1; }
if [ -f config/local.env ]; then
  # shellcheck disable=SC1091
  source config/local.env
else
  echo "No config/local.env: using defaults (cp config/local.env.example config/local.env)"
fi
export STRIVE_TEAM_ID="${STRIVE_TEAM_ID:-}"
export STRIVE_BUNDLE_ID="${STRIVE_BUNDLE_ID:-com.example.strive}"
export STRIVE_SUPABASE_URL="${STRIVE_SUPABASE_URL:-}"
export STRIVE_SUPABASE_KEY="${STRIVE_SUPABASE_KEY:-}"
export STRIVE_SPOTIFY_CLIENT_ID="${STRIVE_SPOTIFY_CLIENT_ID:-}"
mkdir -p build/watch
xcodegen generate --quiet
echo "Strive.xcodeproj generated (bundle ID $STRIVE_BUNDLE_ID)"
