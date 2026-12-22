#!/usr/bin/env bash

# Build and release the administrator SPA after its private S3 bucket and
# CloudFront distribution already exist. The bundle contains public browser
# configuration only; keep actual credentials out of Vite environment files.
set -euo pipefail

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
admin_directory="${repository_root}/apps/gallery-admin"

: "${GALLERY_ADMIN_BUCKET:?Set GALLERY_ADMIN_BUCKET from terraform output -raw admin_assets_bucket_name.}"

cd "${admin_directory}"

case "${1:-}" in
  "")
    npm ci
    npm run build
    ;;
  --upload-only) ;;
  *)
    echo "Usage: $0 [--upload-only]" >&2
    exit 2
    ;;
esac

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
# step that makes this build live. A push during this release queues another
# build under the same workflow lock.
if [[ -n "${GALLERY_ADMIN_BUILD_REVISION:-}" ]]; then
  current_revision=$(gh api "repos/${GITHUB_REPOSITORY:?Missing repository}/git/ref/heads/master" --jq '.object.sha')
  if [[ "$GALLERY_ADMIN_BUILD_REVISION" != "$current_revision" ]]; then
    echo '::error::master moved during the release. The queued workflow will build the new revision.' >&2
    exit 1
  fi
fi

aws s3 cp dist/index.html "s3://${GALLERY_ADMIN_BUCKET}/index.html" \
  --content-type "text/html" \
  --cache-control "no-store, max-age=0" \
  --only-show-errors
