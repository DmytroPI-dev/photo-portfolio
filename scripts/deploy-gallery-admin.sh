#!/usr/bin/env bash

# Build and release the administrator SPA after its private S3 bucket and
# CloudFront distribution already exist. The bundle contains public browser
# configuration only; keep actual credentials out of Vite environment files.
set -euo pipefail

if (( $# > 1 )) || { (( $# == 1 )) && [[ "$1" != --upload-only ]]; }; then
  echo "Usage: $0 [--upload-only]" >&2
  exit 2
fi

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
admin_directory="${repository_root}/apps/gallery-admin"

: "${GALLERY_ADMIN_BUCKET:?Set GALLERY_ADMIN_BUCKET from terraform output -raw admin_assets_bucket_name.}"

cd "${admin_directory}"

if (( $# == 0 )); then
  npm ci
  npm run build
fi

if [[ ! -s dist/index.html || ! -d dist/assets ]]; then
  echo "Missing admin build. Expected dist/index.html and dist/assets." >&2
  exit 1
fi

# Publish immutable hashed assets first. Older assets are intentionally kept:
# a browser holding a previously loaded index document can still finish loading
# its matching bundle during a release.
aws s3 sync dist/assets "s3://${GALLERY_ADMIN_BUCKET}/assets" \
  --cache-control "public, max-age=31536000, immutable" \
  --only-show-errors

# Upload other files before the entry point, so a failed upload leaves the
# previous index in place. The deploy role has no permission to delete assets.
aws s3 sync dist "s3://${GALLERY_ADMIN_BUCKET}" \
  --exclude "assets/*" \
  --exclude "index.html" \
  --cache-control "no-store, max-age=0" \
  --only-show-errors

# Hashed assets can be staged before this check. Publishing index.html is the
# step that makes this build live. Compare the same paths that trigger a
# release so unrelated changes on master do not invalidate this artifact.
if [[ -n "${GALLERY_ADMIN_BUILD_REVISION:-}" ]]; then
  git -C "$repository_root" -c credential.helper= -c 'credential.helper=!gh auth git-credential' \
    fetch --no-tags --depth=1 origin refs/heads/master
  if ! git -C "$repository_root" diff --quiet "$GALLERY_ADMIN_BUILD_REVISION" FETCH_HEAD -- \
    apps/gallery-admin scripts/deploy-gallery-admin.sh .github/workflows/gallery-admin.yml; then
    echo '::error::Admin release inputs changed or could not be compared. Build from the current master tip.' >&2
    exit 1
  fi
fi

aws s3 cp dist/index.html "s3://${GALLERY_ADMIN_BUCKET}/index.html" \
  --content-type "text/html" \
  --cache-control "no-store, max-age=0" \
  --only-show-errors
