# ci

Reusable GitHub Actions workflows and templates for personal projects.

## Workflows

| Workflow | What it does | Inputs (default) |
|---|---|---|
| `baseline.yml` | actionlint and zizmor on the caller's workflows; dependency review on pull requests (public repositories only) | none |
| `py-uv.yml` | `ruff check`, `ruff format --check`, `mypy`, `pytest` with uv; optional Postgres, xdist, coverage with diff-cover, Codecov | see [Python](#python) |
| `pnpm.yml` | frozen install, typecheck script, tests, build script; uploads the dist for 1 day | `working-directory` (`.`), `node-version` (`24`), `pnpm-version` (`12.30.1`), `typecheck-script` (`typecheck`, empty skips), `test-script` (`vitest` runs `vitest run`; another value is a package.json script; empty skips), `build-script` (`build`; empty skips the build and the dist), `dist-dir` (`dist`), `artifact-name` (`web-dist`) |
| `playwright.yml` | downloads the dist, runs Chromium headless shell in shards, merges the reports into an HTML artifact and a step summary | `shards` (`"[1]"`), `grep`, `working-directory`, `node-version`, `pnpm-version`, `dist-dir`, `artifact-name` (as for `pnpm.yml`); backend inputs under [Web app with Playwright](#web-app-with-playwright) |
| `go.yml` | `go vet`, `go test -race -json`, golangci-lint; Go version from `go.mod` | `working-directory` (`.`) |
| `android.yml` | `testDebugUnitTest lintDebug assembleDebug`; uploads the debug APK for 3 days | `working-directory` (`.`), `java-version` (`21`) |

`self-test.yml` checks this repository itself, calling `py-uv.yml`, `pnpm.yml` and `playwright.yml` on the apps in `fixtures/`; it is not for calling.

### Python

The project's dev dependencies need `ruff`, `mypy` and `pytest`, plus `pytest-xdist` and `pytest-cov` if you turn those on.

| Input | Default | Meaning |
|---|---|---|
| `working-directory` | `.` | where `pyproject.toml` and `uv.lock` are |
| `python-version` | `3.12` | |
| `mypy-args` | `.` | paths and options for mypy |
| `pytest-args` | empty | passed as `PYTEST_ADDOPTS` |
| `xdist-workers` | `0` | `auto` or a number; uses `--dist loadfile` |
| `postgres`, `postgres-image` | `false`, Postgres 18.7 | sets `DATABASE_URL` and the `database-env` variable |
| `database-env` | `TEST_DATABASE_URL` | name of the test database URL variable; the conftest template reads `TEST_DATABASE_URL` |
| `coverage`, `fail-under` | `false`, `0` | `coverage.xml`, `junit.xml` and diff coverage in the step summary; `0` only reports |
| `codecov` | `false` | needs `coverage`; pass the `CODECOV_TOKEN` secret |
| `artifact-name` | `py-reports` | |

`templates/conftest_xdist_postgres.py` gives each xdist worker its own Postgres database.

### Web app with Playwright

```yaml
jobs:
  web:
    permissions:
      contents: read
    uses: dinh144/ci/.github/workflows/pnpm.yml@v0.2.0
  e2e:
    needs: web
    permissions:
      contents: read
    uses: dinh144/ci/.github/workflows/playwright.yml@v0.2.0
    with:
      shards: "[1,2]"
```

The Playwright config's `webServer` must serve the dist. For a backend, `playwright.yml` also takes:

| Input | Default | Meaning |
|---|---|---|
| `postgres`, `postgres-image`, `database-env` | as for `py-uv.yml` | one Postgres per shard |
| `python-version` | empty | set it to install uv and that Python |
| `start-command` | empty | Bash command run in the background from `working-directory` |
| `ready-url` | empty | waited for (about 5 minutes) before the tests; without it the tests start at once |

[`examples/`](examples) has complete callers. The inputs added after v0.2.0 need the next release.

## Call a workflow

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]
permissions: {}
jobs:
  baseline:
    permissions:
      contents: read
    uses: dinh144/ci/.github/workflows/baseline.yml@v0.2.0
  android:
    permissions:
      contents: read
    uses: dinh144/ci/.github/workflows/android.yml@v0.2.0
    with:
      working-directory: mobile
```

## Bootstrap a repository

From a clone of this repository:

```sh
bash bootstrap.sh --dry-run ../my-project go android
bash bootstrap.sh ../my-project go android
```

Stacks: `py`, `pnpm`, `go`, `android`. It writes `.github/workflows/ci.yml`, `.github/dependabot.yml`, `.github/zizmor.yml` and `AGENTS.md` (appending a section if the file exists). The `pnpm` stack adds an `e2e` job if the target has a `playwright.config.*` at its root. Other existing files are kept as they are. `--ref` picks the tag or SHA to call (default `v0.2.0`).

If a project is not at the repository root, set `working-directory` in `ci.yml` and `directory` in `dependabot.yml`.

`bash bootstrap.sh --self-test` checks the script.

## Pinning

A release tag such as `@v0.2.0` is readable, but a tag can be moved. For an immutable reference use the commit SHA:

```yaml
uses: dinh144/ci/.github/workflows/go.yml@<commit-sha> # v0.2.0
```

Get the SHA with `gh api repos/dinh144/ci/commits/v0.2.0 -q .sha`.

zizmor requires SHA pins by default. `templates/zizmor.yml` allows tags for this kit only; every other action still needs a SHA.

## Licence

MIT
