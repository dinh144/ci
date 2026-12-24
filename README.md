# ci

Reusable GitHub Actions workflows and templates for personal projects.

## Workflows

| Workflow | What it does | Inputs (default) |
|---|---|---|
| `baseline.yml` | actionlint and zizmor on the caller's workflows; dependency review on pull requests (public repositories only) | none |
| `go.yml` | `go vet`, `go test -race -json`, golangci-lint; Go version from `go.mod` | `working-directory` (`.`) |
| `android.yml` | `testDebugUnitTest lintDebug assembleDebug`; uploads the debug APK for 3 days | `working-directory` (`.`), `java-version` (`21`) |

`self-test.yml` checks this repository itself and is not for calling.

There are no Python, pnpm or Playwright workflows yet.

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
    uses: dinh144/ci/.github/workflows/baseline.yml@v0.1.0
  android:
    permissions:
      contents: read
    uses: dinh144/ci/.github/workflows/android.yml@v0.1.0
    with:
      working-directory: mobile
```

## Bootstrap a repository

From a clone of this repository:

```sh
bash bootstrap.sh --dry-run ../my-project go android
bash bootstrap.sh ../my-project go android
```

Stacks: `py`, `pnpm`, `go`, `android`. It writes `.github/workflows/ci.yml`, `.github/dependabot.yml`, `.github/zizmor.yml` and `AGENTS.md` (appending a section if the file exists). Other existing files are kept as they are. `--ref` picks the tag or SHA to call (default `v0.1.0`).

If a project is not at the repository root, set `working-directory` in `ci.yml` and `directory` in `dependabot.yml`.

`bash bootstrap.sh --self-test` checks the script.

## Pinning

A release tag such as `@v0.1.0` is readable, but a tag can be moved. For an immutable reference use the commit SHA:

```yaml
uses: dinh144/ci/.github/workflows/go.yml@<commit-sha> # v0.1.0
```

Get the SHA with `gh api repos/dinh144/ci/commits/v0.1.0 -q .sha`.

zizmor requires SHA pins by default. `templates/zizmor.yml` allows tags for this kit only; every other action still needs a SHA.

## Licence

MIT
