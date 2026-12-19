# Roadmap

Planned improvements to the image and its build, from research done in October 2026. Phases 2 and 3 shipped first, for `php85` only. Phase 1 then brought them to `php82`–`php84` by building every version from `main`.

## Findings that shaped this plan

- **The weekly rebuild silently stopped on 2026-06-03.** GitHub disables scheduled workflows in a public repo after 60 days without activity, and the last commit before 2026-10-24 was 2026-03-31. `latest` went about 20 weeks without base-image security fixes. Three of the 12 scheduled runs before that failed unnoticed.
- **`php81`–`php84` never get scheduled rebuilds**, because cron only runs on the default branch.
- **Branch pushes publish image tags** (`push: "**"`), so every feature branch leaves a tag on both registries.
- **The `php84` image description label still says "PHP 8.3".**
- **`phpcpd` and `local-php-security-checker` are archived upstream**, and the `phpunit-bridge` symlink is broken.
- **Yarn Berry projects that only set `"packageManager": "yarn@4…"` fail**, because Alpine's Node package ships without Corepack.

## Phase 1: build pipeline

- [x] Build PHP 8.2–8.5 from `main` with one Dockerfile (a `PHP_VERSION` build arg) and a version matrix. Only `php85` gets `latest`, `edge`, `main`, `nightly` and `sha-<commit>`. This is how jakzal/phpqa, thecodingmachine and serversideup work.
  - The `php81`–`php84` branches are no longer built.
  - `php81` stays frozen, because upstream stopped updating `php:8.1-fpm-alpine` (Alpine 3.21) in December 2025.
- [x] Publish only from `main`. Pull requests build and test without pushing. The git tag triggers are gone; no release tags were ever pushed.
- [x] Smoke-test each per-platform image on its native runner before pushing it (`tests/smoke.sh`): PHP version, extensions, every tool runs, and a fixture project passes `composer install`, `phpunit` with pcov coverage, and `npm ci`.
- [x] Make the weekly rebuild reliable:
  - Schedule it off the top of the hour.
  - Re-enable the workflow from each scheduled run, which is reported to reset the 60-day inactivity timer.
  - `no-cache` isn't needed, because CI keeps no layer cache, so every run already refreshes the `apk` and Composer layers.
- [x] Add a concurrency group that never cancels a `main` run mid-merge.

## Phase 2: image contents

- [x] Replace the Yarn 1 tarball with Corepack (pinned, from npm). Yarn 1.22.22 stays the default; Yarn 4 and pnpm are pre-cached, so pinned projects work offline.
- [x] Install each Composer tool in its own directory under `/opt/tools`, so tool dependencies can't conflict.
- [x] Replace `phpcpd` with `systemsdk/phpcpd`.
- [x] Replace `local-php-security-checker` with `composer audit`, behind a `security-checker` wrapper so existing CI jobs keep working.
- [x] Remove `symfony/phpunit-bridge` and the obsolete `xdebug.ini`.
- [x] Add `pdo_pgsql`/`pgsql`, `postgresql-client`, `mariadb-client`, `jq`, `rsync`, `make`, `patch`.
- [x] Ship Xdebug installed but disabled; pcov stays the coverage driver.
- [x] Add PHP-CS-Fixer, `composer-normalize`, `composer-unused`, `composer-require-checker`, and a `phpcbf` link.

## Phase 3: dependency updates and supply chain

- [x] Renovate, with regex managers for versions pinned in the Dockerfile. Automerge was turned on once Phase 1's smoke tests existed (see Next).
- [x] Pin every GitHub Action by commit SHA, and pin Composer and `install-php-extensions` by version.
- [x] Trivy vulnerability scan, uploaded to code scanning, non-blocking.
- [x] SBOM attestations, plus a cosign keyless signature on each registry's multi-arch index.
- [x] Lint job: hadolint, actionlint, zizmor.
- [x] OCI labels and index annotations in place of the empty `label-schema` labels.
- [x] Add a LICENSE (MIT).
- [x] Sync the README to Docker Hub.

## Tools and the `-cloud` variant

- [x] Default image: `gh`, `glab`, Laravel installer, Laravel Cloud CLI, `bash`, `envsubst`, `yq`, `zstd`, `tzdata`.
- [x] `php85-cloud` / `latest-cloud`: Docker CLI with buildx and compose, kubectl, Helm 4, OpenTofu, Terraform, gcloud with the GKE auth plugin, Firebase CLI.
- Bref and osls stay in each project; Serverless Framework v4 needs an account key, and Bref Cloud's CLI is proprietary.
- `laravel/cloud-cli` is installed on PHP 8.4 and newer only. Its composer.json allows 8.3, but the dependencies bundled inside it need 8.4.1, so it crashes on 8.3. On 8.2, Composer would pick an old 0.5.0 release instead.
- Composer picks the newest compatible release of every other tool for each PHP version, so `php82` gets PHPUnit 11.
- `-cloud` is built for the newest PHP only.

## Next

- [x] Turn on Renovate automerge for minor, patch and digest updates now that every image is smoke-tested. Major updates still wait for review.
  - Renovate merges each PR itself once its checks pass (`platformAutomerge: false`), so it doesn't depend on branch protection.
  - Regular merges also keep the repository active, as a second guard on the scheduled rebuild.
- [x] `apk upgrade` the base image's packages in every build, so the weekly rebuild picks up Alpine security fixes without waiting for the official PHP image. The first case was `curl` 8.22.0 in October 2026.
- [ ] Drop `8.2` from the matrix when its security support ends on 2026-12-31. The `php82` tag stays, frozen.

## December 2026: PHP 8.6 and Rust tooling

From a survey of PHP tools released between 2026-11-01 and 2026-12-11.

- [x] Build PHP 8.6 (released 2026-11-19) as `php86`. On 2026-12-11, pcov and redis failed to compile against it and Xdebug's PECL release refused PHP above 8.5, so `php86` ships without those three, and without a coverage driver. `latest` and `-cloud` stay on 8.5.
- [ ] Add pcov, redis and Xdebug to `php86` once they build: remove the version check in the Dockerfile's extension step and the `8.6` case in `tests/smoke.sh`. Then move `latest` and `-cloud` to 8.6.
- [x] Add [Mago](https://github.com/carthage-software/mago), the Rust linter, formatter and static analyser: about 28 MB, copied from its official multi-arch image and kept up to date by Renovate.
- [x] Add [Pun](https://github.com/shipfastlabs/pun) (format, lint, analyse and install, built on Mago's crates), at the user's request, on PHP 8.3 and newer: Pun refuses projects that allow PHP below 8.3.
  - It's 90 MB unpacked, close to Rector's 104 MB, and in public beta since 2026-11-24, with missing Rector, PHP-CS-Fixer, PHPStan and Larastan rules.
  - It has no container image, so the Dockerfile downloads its release and checks the release's SHA-256 file.
  - Renovate automerges its patch updates but leaves minor ones for review, because 0.x minor releases can break.
- Watch, not added yet:
  - [Phast](https://github.com/phast-sh/phast) (Composer-compatible installer, 12 MB): beta. Its lock format may change before 1.0, and how it handles Composer plugins isn't documented.
  - [turbocov](https://github.com/shipmonk-rnd/turbocov) (coverage extension, claims 30× less overhead than pcov): 0.1.x, built with PIE, can't load alongside pcov or Xdebug, and needs PHPUnit 13.3+ or a temporary mode where it registers itself as pcov. It supports PHP 8.6, so it could be the coverage driver for `php86` while pcov doesn't build.
- Not planned: riff, phpm, libretto and bougie (Composer rewrites that are too early, or lack an arm64 musl build), and language servers.

## December 2026: Deployer

- [x] Add [Deployer](https://deployer.org) (`dep`), at the user's request: a PHP deployment tool (about 4 MB), installed as its own Composer project under `/opt/tools`, the way Envoy and Vapor are. It isn't pinned, so Composer picks the newest release each tag's PHP version supports — Deployer 8 needs PHP 8.3+, so `php82` falls back to the newest Deployer 7, as it does for other tools (e.g. PHPUnit 11).

## Later: optional variant tags

- `-browsers`: Chromium and chromedriver for Laravel Dusk, about +650 MB. Pest 4 browser tests need Playwright, which supports only Debian and Ubuntu, so that would need a Debian-based variant.
- `-octane`: Swoole, about +25–50 MB.
- Imagick adds about 130 MB, so it belongs in a variant rather than the default image.
- Not planned for the image: Rector (104 MB), Psalm, Infection, Deptrac, Bun. Larastan and Pest need the project's autoloader, so they belong in each project's `require-dev`.
