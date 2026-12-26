# LOQTA full web app on free Cloudflare Pages

This is the original Flutter app, built at the root of the previously
reserved `loqta-site.pages.dev` site, not a second application or database.
The GitHub Pages app remains live at its original `/Loqta/` URL until the
owner confirms the new host works. No Firebase, store or payment configuration
is included in this branch.

## Build and stage

Use the audited Flutter source and a supported Flutter toolchain. This command
only builds a local package; it does not deploy:

```sh
bash scripts/build-cloudflare-web.sh
npm --prefix deeplink-web test
```

The build serves CanvasKit and WASM from Cloudflare rather than the Flutter CDN.
It produces `build/cloudflare-pages/` and verifies Pages Free limits
(25 MiB per file, 20,000 files) and keeps the original startup artwork.
The `deeplink-web/functions/` directory is required alongside its `src/`
directory. Deploy via Wrangler launched from `deeplink-web`, not by uploading
the static folder alone in the dashboard. Routes are restricted to `/p/*`,
`/s/*` and `/.well-known/assetlinks.json`; all other files are static, so
ordinary application visits do not consume the Workers dynamic request quota.

## Authenticated rollout

1. Confirm the user's Cloudflare account owns the existing **loqta-site**
   project, inspect its current environment, source and deployment IDs. Its
   current public root is a demo link site. Preserve the existing deployment and
   source, do not delete/recreate the project or modify DNS/paid settings.
2. Confirm Firebase production cutover for the matching tested app, add the
   canonical web hostname to Firebase Authentication authorized domains and
   verify Google sign-in and password-reset links in the new browser origin.
   No secrets or service-account credentials go in the web bundle or Worker.
3. Deploy first to a **preview branch** after verifying the account/project:
   ```sh
   cd deeplink-web
   wrangler pages deploy ../build/cloudflare-pages --project-name=loqta-site --branch=loqta-web-preview
   ```
   Preview dynamic endpoints should use the existing isolated synthetic
   fixtures or remain unconfigured. Never offer preview users production
   write access before matching Firebase cutover is verified.
4. Production deployment requires the agreed cutover, verified same commit,
   verified previous production deployment ID, and owner-approved existing
   project/production branch. Use Wrangler from this same directory and the
   actual existing production branch, not a guessed branch name. Set
   `LOQTA_FIREBASE_PROJECT=nashwanapp-8c598` and
   `LOQTA_PLAY_SHA256` to the verified **Play app signing** public SHA-256.
   No paid plan upgrade or domain purchase. Preserve the old GitHub Pages
   URL and existing mobile packages. See [listing link prerequisites](../deeplink-web/README.md).
5. Verify the app root, mobile viewport, assets and splash, sign-in and
   two-account flows, public product/service pages with real approved test
   listings and correct preview image, 404/410, HTTPS assetlinks and Facebook/
   WhatsApp preview. Public sharing in the app remains OFF until these checks
   and native verified App Links pass; enable via explicit later build.
6. If anything fails, keep the old live link, revert the Cloudflare
   deployment to the previous verified deployment, and report the blocker.

Static asset requests are free; Pages Functions share the free Workers request
quota. Firebase remains on the existing project/plan, so its usage can still
be billable. No custom domain purchase is needed to use pages.dev.

## Secure GitHub connection (optional, no password in chat)

Create an account-restricted API token in the Cloudflare dashboard with
Account / Cloudflare Pages / Edit only. Save the token and the verified
account ID directly in the repository's Actions secrets
`CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.
Do not paste tokens into chat, commit files, or logs.

The preview workflow has **no main or pull-request trigger**. Advancing
`nono/loqta-cloudflare-preview-go` starts the tested build and checks that
the existing `loqta-site.pages.dev` project belongs to the configured account.
It refuses to deploy if the designated preview branch is the production
branch, or either secret/project verification is missing. Once the actual
Firebase cutover is verified, an authorized preview branch advance can
deploy the preview; production is a separate, verified action.
