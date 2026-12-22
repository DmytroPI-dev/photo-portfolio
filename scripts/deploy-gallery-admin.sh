#!/usr/bin/env bash

# Build and release the administrator SPA after its private S3 bucket and
# CloudFront distribution already exist. The bundle contains public browser
# configuration only; keep actual credentials out of Vite environment files.
set -euo pipefail

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
admin_directory="${repository_root}/apps/gallery-admin"

: "${GALLERY_ADMIN_BUCKET:?Set GALLERY_ADMIN_BUCKET from terraform output -raw admin_assets_bucket_name.}"

cd "${admin_directory}"
npm ci
npm run build

# Publish immutable hashed assets first. Older assets are intentionally kept:
# a browser holding a previously loaded index document can still finish loading
# its matching bundle during a release.
aws s3 sync dist/assets "s3://${GALLERY_ADMIN_BUCKET}/assets" \
  --cache-control "public, max-age=31536000, immutable" \
  --only-show-errors

# index.html and any other non-asset files must not outlive a deployment. The
# matching CloudFront behavior has a zero-second default TTL, so no routine
# invalidation or broad CloudFront IAM permission is needed.
aws s3 sync dist "s3://${GALLERY_ADMIN_BUCKET}" \
  --delete \
  --exclude "assets/*" \
  --cache-control "no-store, max-age=0" \
  --only-show-errors
