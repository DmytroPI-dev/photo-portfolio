# Photo Portfolio

An immersive photo and art portfolio with cinematic Three.js gallery spaces,
plus a separate Chakra UI administration console. The public site is currently
available at [photo-gallery.i-dmytro.org](https://photo-gallery.i-dmytro.org).

## Current Status

The public Vite application includes a multistory home gallery, a dark drawing
room, a floating nature study, travel, artist presentation, contact route, and
a custom client-side 404 experience. It reads published collection metadata
from the API and displays CloudFront-hosted derivatives; bundled fixtures stay
available as a local-development and outage fallback.

Travel uses a scroll-driven stack of photographic prints inspired by
[Codrops' Riffling Prints](https://github.com/codrops/DepthScrollEffects).
Visitors can open any print in the photo viewer. With reduced motion enabled,
the prints appear in a static gallery.

The AWS metadata foundation is live in `eu-central-1`:

- API Gateway HTTP API and a modular Go Lambda API
- DynamoDB public read models and canonical private administrator records
- Cognito hosted login with PKCE, access-token scopes, and required TOTP MFA
- A Chakra UI administrator console for collection creation, editing, publish,
  archive, restore, guarded deletion, and full photo CRUD, including direct
  drag-and-drop uploads, Google Photos Picker imports, previews, ordering,
  retry processing, and asset-aware permanent deletion
- Terraform-managed budget alerts and Cost Anomaly Detection

Private S3 originals, direct pre-signed uploads, automatic image metadata, and
short-lived administrator previews are also deployed and smoke-tested. The
S3-to-SQS Go/libvips worker turns accepted JPEG/PNG/WebP inputs into
orientation-corrected, responsive WebP derivatives. Camera RAW remains
unsupported and originals never become public media. A processed original is
tagged for lifecycle expiry 30 days after upload. A failed or legacy-pending
upload can be sent back to SQS from the administrator console; deleting an
archived photo removes its private original and generated derivatives, then
invalidates the corresponding CloudFront cache path.

CloudFront now delivers only immutable WebP derivatives from private S3 through
Origin Access Control at `media.photo-gallery.i-dmytro.org`. Cloudflare is the
DNS provider for that hostname and remains DNS-only; it does not proxy media.
The distribution returns permissive, credential-free CORS headers so the
Azure-hosted Three.js gallery can safely load images as GPU textures. The
gallery can now read published metadata and CloudFront media from the API when
its Vite build receives `VITE_GALLERY_API_URL`; bundled images remain an
intentional fallback during an API outage or local development.

The [administrator console](https://admin.photo-gallery.i-dmytro.org) is live
behind CloudFront with a private S3 origin and DNS-only Cloudflare routing.
Production Cognito sign-in and sign-out have been verified. The collection
restore flow is deployed and smoke-tested.

### Home Gallery Selection

The desktop Home scene is an elevator of collection floors. A floor holds at
most seven framed works, which preserves the intended symmetric 3D composition
without distant frames being hidden behind nearer ones. The opening **Selected
Work** floor chooses featured photos round-robin across published collections,
starting with the highest display order in each collection. This gives every
collection a chance to appear before a collection receives a second slot.

Each collection floor is currently its first seven photos ordered by its
display order. The mobile version uses the same floors but renders a lighter
responsive contact sheet, showing up to six images per floor instead of WebGL.

## Infrastructure Architecture

```mermaid
flowchart TD
  visitor[Public visitor]
  admin[Gallery administrator]
  cloudflare[Cloudflare DNS<br/>DNS-only]

  subgraph azure[Azure Static Web Apps]
    gallery[Public gallery SPA]
  end

  subgraph aws[Deployed AWS services]
    cognito[Cognito<br/>PKCE + TOTP MFA]
    api[API Gateway<br/>HTTP API]
    lambda[Go Lambda API]
    metadata[(DynamoDB<br/>metadata)]
    originals[(Private S3<br/>originals)]
    uploadExpiry[Successful originals<br/>expire after 30 days]
    queue[SQS queue + DLQ]
    worker[Go/libvips<br/>image worker]
    derivatives[(Private S3<br/>derivatives)]
    media[CloudFront<br/>media distribution]
    adminHost[CloudFront<br/>admin distribution]
    adminAssets[(Private S3<br/>admin static assets)]
  end

  subgraph browser[Administrator browser]
    adminApp[Chakra UI admin SPA]
  end

  google[Google Photos Picker API]

  visitor -->|public gallery| gallery
  gallery -->|public metadata reads| api
  gallery -->|immutable WebP derivatives| media
  cloudflare -->|DNS for media hostname| media
  cloudflare -->|DNS for admin hostname| adminHost
  admin -->|open console| adminHost
  adminHost -->|signed origin requests via OAC| adminAssets
  adminHost -->|serves SPA| adminApp
  adminApp -->|sign in and out| cognito
  adminApp -->|access token| api
  api --> lambda
  lambda --> metadata
  lambda -->|pre-signed POST / GET| originals
  adminApp -->|direct private upload| originals
  adminApp -->|select individual images| google
  google -->|browser download of selected images| adminApp

  originals -->|ObjectCreated| queue
  queue --> worker
  worker -->|writes WebP derivatives| derivatives
  worker -->|updates processing state| metadata
  worker -->|successful lifecycle tag| uploadExpiry
  derivatives -->|Origin Access Control| media

  classDef deployed fill:#173f3f,stroke:#67c6b8,color:#ffffff;
  class visitor,admin,gallery,cloudflare,cognito,api,lambda,metadata,originals,uploadExpiry,queue,worker,derivatives,media,google,adminApp,adminHost,adminAssets deployed;
```

### Frontend Releases

GitHub Actions deploys the public gallery to Azure on pushes to `master`.
The admin workflow activates after the AWS deploy role is applied and the
workflow is merged into `master`. It uploads the Vite build to the admin
bucket and verifies that CloudFront serves the new HTML. Terraform applies
remain manual.

```mermaid
flowchart TD
  master[Push to master]
  publicBuild[GitHub Actions<br/>Build public gallery]
  adminBuild[GitHub Actions<br/>Build admin console]
  azureRelease[Azure Static Web Apps]
  deployRole[AWS deploy role<br/>GitHub OIDC]
  adminBucket[(Private S3<br/>admin static assets)]
  adminCdn[CloudFront<br/>admin distribution]

  master --> publicBuild --> azureRelease
  master -->|admin release changes| adminBuild
  adminBuild -->|assumes via OIDC| deployRole
  deployRole -->|permits upload| adminBucket
  adminCdn -->|reads via OAC| adminBucket
  adminBuild -->|verifies published HTML| adminCdn
```

## Repository Layout

```text
src/                              public portfolio Vite application
apps/gallery-admin/               Cognito-protected Chakra UI console
services/gallery-api/             Go HTTP API and Lambda entry point
infrastructure/terraform/         AWS API, DynamoDB, Cognito, and budgets
scripts/package-gallery-api.sh    ARM64 Lambda packaging helper
THIRD_PARTY_NOTICES.md            Container dependency licence reminders
```

## Public Gallery Development

```bash
npm install
npm run dev
```

The gallery normally runs at `http://localhost:5173`.

To test the published-gallery integration locally, create `.env.local` with:

```bash
VITE_GALLERY_API_URL=https://m02dauw9h9.execute-api.eu-central-1.amazonaws.com
```

For the Azure production build, set the GitHub Actions repository variable
`GALLERY_API_BASE_URL` to that same public API origin. The value is public
configuration, not a secret.

```bash
npm run build
```

## Administrator Console

The console is a separate Vite application and normally runs at
`http://localhost:5174`.

```bash
cd apps/gallery-admin
npm install
cp .env.example .env.local
npm run dev
```

Set the Cognito values in `apps/gallery-admin/.env.local` from Terraform
outputs. These browser configuration values are not secrets; do not commit the
local environment file.

The console uses Cognito for authentication. Its API requests carry an access
token with `gallery/read`, `gallery/write`, or `gallery/publish` as appropriate.
Open it from **Admin** in the public gallery menu. Production sign-out returns
to the public gallery homepage. Apply the Cognito sign-out URL change before
releasing the administrator build that uses it.

### Production Admin Deployment

The administrator SPA is served at
`https://admin.photo-gallery.i-dmytro.org` from a private S3 origin through a
dedicated CloudFront distribution. The distribution has a separate ACM
certificate, returns `index.html` for client-side routes such as
`/auth/callback`, and caches only Vite's fingerprinted `assets/*` files for a
year. HTML is deliberately not cached, so a new release does not require a
CloudFront invalidation.

The **Gallery Admin CI/CD** workflow builds admin changes in pull requests.
A push that changes the admin app, deployment script, or workflow on `master`
builds the console, publishes it to S3,
and checks that CloudFront serves the released HTML. A build job with read-only
repository access passes the bundle to a separate upload job with AWS OIDC
access. Releases run one at a time and build the current `master` tip. Before
publishing `index.html`, the upload script checks that the build's release
inputs still match `master`. Unrelated changes leave the release eligible.
You can also run the workflow manually from `master` after changing a
repository variable.

For the one-time CI setup, review and apply the deploy role from the
repository root. Terraform reuses the account's existing GitHub OIDC provider.

```bash
terraform -chdir=infrastructure/terraform plan -out=admin-ci.tfplan
terraform -chdir=infrastructure/terraform show -no-color admin-ci.tfplan
terraform -chdir=infrastructure/terraform apply admin-ci.tfplan
terraform -chdir=infrastructure/terraform output -json admin_deploy_variables \
  | jq -r 'to_entries[] | "\(.key)=\(.value)"' \
  | gh variable set --env-file -
```

The last command needs an authenticated `gh` session with repository variable
write access. Alternatively, add the output keys and values under **Settings →
Secrets and variables → Actions → Variables**. Check that the existing
`GALLERY_API_BASE_URL` points to the production API. To keep Google Photos
import available, set `GALLERY_ADMIN_GOOGLE_PHOTOS_CLIENT_ID` to the same
public web client ID used by `VITE_GOOGLE_PHOTOS_CLIENT_ID` in the manual
build. An empty value hides the import button.

After merging, check **Gallery Admin CI/CD** in GitHub Actions and verify
Cognito sign-in and photo detail navigation on the live site. To roll back a
release, revert the admin change on `master` so the workflow publishes the
previous build. The manual release command below also works from a known-good
checkout with the production Vite configuration.

#### Hosting Bootstrap and Manual Release

For a new hostname, Cloudflare DNS validation and CloudFront setup are staged.

```bash
cd infrastructure/terraform
terraform fmt -check
terraform validate
terraform plan -out=admin-certificate.tfplan
terraform apply admin-certificate.tfplan
terraform output admin_certificate_dns_validation
```

Create the returned ACM validation CNAME in Cloudflare as **DNS-only**, wait
for ACM to report **Issued**, then add the certificate ARN to the ignored
`terraform.tfvars` file and create the distribution:

```bash
terraform plan -out=admin-distribution.tfplan
terraform apply admin-distribution.tfplan
terraform output admin_distribution_domain_name
terraform output -raw admin_assets_bucket_name
```

For the initial rollout, create a second **DNS-only** Cloudflare CNAME from
`admin.photo-gallery.i-dmytro.org` to `admin_distribution_domain_name`. Build
the SPA with the existing public `VITE_*` configuration. From the repository
root, run the release script to build and upload it.

```bash
GALLERY_ADMIN_BUCKET="$(terraform -chdir=infrastructure/terraform output -raw admin_assets_bucket_name)" \
  bash scripts/deploy-gallery-admin.sh
```

Confirm that Cognito allows `https://admin.photo-gallery.i-dmytro.org/auth/callback`
as a callback URL and `https://photo-gallery.i-dmytro.org/` as a sign-out URL.
Terraform defaults include both. Add the admin production
origin to Google OAuth's Authorized JavaScript origins before using Google
Photos Picker there.

### Google Photos Imports

The optional Google Photos control on **Add photos** uses the Google Photos
Picker API. It asks the administrator to select individual images, downloads
only those selections in the browser, and sends them through the same private
S3 upload and image-processing pipeline as drag-and-drop. No Google refresh
token is stored by this project.

To enable it, create a Google OAuth **Web application** client, enable the
**Google Photos Picker API**, and add `http://localhost:5174` plus the
admin-console production origin as Authorized JavaScript origins. Set its
public client ID in `apps/gallery-admin/.env.local`:

```bash
VITE_GOOGLE_PHOTOS_CLIENT_ID=YOUR_GOOGLE_OAUTH_WEB_CLIENT_ID
```

The console requests only
`https://www.googleapis.com/auth/photospicker.mediaitems.readonly` when the
administrator starts an import. The Picker API is intentionally selected-item
access, not a general-purpose Google Photos gallery or CDN.

## Gallery API

The Go service uses in-memory placeholder seed data locally. In Lambda it uses
the DynamoDB table named by `GALLERY_METADATA_TABLE`.

```bash
cd services/gallery-api
go test ./...
go run ./cmd/api
curl http://localhost:8080/health
```

Public metadata routes:

```text
GET /health
GET /collections
GET /collections/{slug}
GET /photos/{id}
```

Protected administrator routes currently cover collection CRUD/lifecycle and
photo CRUD/lifecycle source. Collection lifecycle is deliberate: drafts may publish,
published collections may archive only after published photos are moved or
archived, and archived collections are read-only. Restore returns an archived
collection to draft. Permanent deletion requires an
archived, empty collection and an exact-slug confirmation.

Photo records use the same draft/published/archived lifecycle. Existing
placeholder records preview their `/images/*` paths; newly uploaded originals
use a private, time-limited admin preview and cannot publish before processing
has produced a derivative. A pending or failed upload may be retried from the
console. Permanent deletion requires an archived photo and an exact immutable
photo-ID confirmation; it removes the original, every generated derivative,
and the matching CloudFront cache path.

See [services/gallery-api/README.md](services/gallery-api/README.md) for the
seed command and API-specific notes.

## Infrastructure

Terraform uses a separate remote state configuration. The committed source does
not contain state, saved plans, or local backend configuration. Review and
apply Terraform manually from the Terraform directory:

```bash
cd infrastructure/terraform
terraform fmt -check
terraform validate
terraform plan -out=change.tfplan
terraform apply change.tfplan
```

The Lambda artifact must be rebuilt before planning an API deployment:

```bash
./scripts/package-gallery-api.sh
```

`terraform apply` is intentionally a developer-operated step.

## Next Work

1. Verify photo detail refresh and Google Photos Picker import on the
   production admin hostname.
2. Revisit Home curation as the archive grows: retain the seven-frame scene
   cap, but decide whether collection floors should favour newest photos or
   rotate their selection.
3. Optionally add Cognito groups for a photo-only editor role after the core
   administration workflow is settled.

The image worker retains its retry and DLQ safeguards, but deliberately
injecting malformed uploads to exercise that negative path is deferred. It has
little product value for the current single-administrator gallery and can be
revisited if upload volume or operational requirements grow.
