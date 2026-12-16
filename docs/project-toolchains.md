# Development tools for the two workspaces

Both projects pin **Node 24** in `.node-version` and **pnpm 10.33.0** in
`package.json`. The [dev3 workstation](workstation.md) puts Node 24.24.0
and standalone pnpm and Yarn commands on your login PATH. Use them directly.
Leave Corepack shims disabled to preserve those commands. The Pliasas
container builds pin Node 24.23.0. In either checkout, confirm
`node --version` and `pnpm --version` before installing.

Keep Git, Python 3 and `build-essential` available for native dependencies.
A first install needs network access or a prepared cache. Both repositories
lock Turbo 2.11.13, mprocs 0.9.6 and Playwright 1.65.1. Run their local
commands via pnpm. Frameworks, TypeScript, Biome and browser binaries belong
to each checkout. Both support `pnpm typecheck`, `pnpm lint` and `pnpm build`.

## distropub

- Use Docker Engine with Compose v2. The checked-in stack builds PostgreSQL
  17.11 with pgvector 0.8.7 and runs Redis 7 plus MinIO-compatible Silo
  storage and its initialization client. Keep these services in Compose.
- For a new local development environment, follow the repository README
  for configuration, then run `pnpm install --frozen-lockfile` and
  `pnpm infra:up`. Confirm the target is the local development database
  before running `pnpm db:migrate`.
- `pnpm dev` starts the agent, API, worker and dashboard via mprocs. The
  agent runs a development-store cleanup at startup. Launch only the
  services you need. The Strapi 5.66.0 CMS has its own lockfile outside
  the root workspace. Use `pnpm --dir apps/cms install --frozen-lockfile`,
  then `pnpm dev:cms`.
- The API image includes FFmpeg and Playwright's Chromium headless shell.
  For local browser work, install the matching Chromium build with
  `pnpm --dir apps/api exec playwright install chromium`. Check Linux browser
  dependencies before `pnpm e2e`. The dashboard fetches a font during install.
- **Optional Android development** uses React Native 0.88.1, Watchman,
  JDK 17+ (CI uses 21), Android SDK platform 37, build-tools 37.0.0 and
  NDK 27.1.12297006. Set `ANDROID_HOME` and use the Gradle 9.4.1 wrapper.
  Android release automation also uses Ruby 3.3 and Bundler. Native iOS
  builds require macOS and Xcode.

## pliasas-web-2026

- `pnpm install --frozen-lockfile` covers both apps. `pnpm dev` starts the
  Astro 7.4.13 website and Strapi 5.64.0 CMS. Local CMS development uses
  SQLite via `better-sqlite3` 12.11.1. Preserve the existing local database
  and uploads. The normal development path needs no Docker services.
- `pnpm --dir apps/website images` uses Sharp 0.35.5.
  `pnpm --dir apps/website og` uses Playwright with installed Google Chrome
  by default. `OG_BROWSER_CHANNEL` can select a different installed channel.
- Both projects use website port 4321 and CMS port 1337. Stop the overlapping
  processes or configure alternate ports when running both projects.

This inventory comes from checked-in manifests, lockfiles, READMEs,
container definitions and Android build settings. No project installs,
migrations or application launches were performed.
