<h3 align="center">b1sted/ci</h3>

<p align="center">
    <strong>
    Shared GitHub Actions workflows and composite actions for C projects.
    </strong>
</p>
<p align="center">
    <a href="https://github.com/b1sted/ci/releases/latest">
        <img src="https://img.shields.io/github/v/release/b1sted/ci?style=flat-square&label=Release" alt="Release Version">
    </a>
    <a href="#license">
        <img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=flat-square" alt="License" />
    </a>
</p>
<p align="center">
    <a href="#features">Features</a> •
    <a href="#workflows">Workflows</a> •
    <a href="#actions">Actions</a> •
    <a href="#repository-contract">Repository contract</a> •
    <a href="#security-and-verification">Security</a> •
    <a href="#license">License</a>
</p>
<hr>

Opinionated, reusable CI/CD pipelines for C projects built around a strict GNU `make` contract. Designed to eliminate workflow duplication across repositories while keeping multi-platform builds, package generation, provenance attestation, and release signing deterministic.

## Features

- **Unified CI (`c-ci.yml`)**: Unit tests across `gcc` and `clang` on Linux and macOS, optional QEMU cross-testing (`aarch64`, `armv7`, `riscv64`), AddressSanitizer/UBSan leak checks, and static analysis (`clang-format`, `clang-tidy`, `cppcheck`).
- **Multi-platform Releases (`c-release.yml`)**: Builds static and dynamic Linux binaries (`amd64`, `arm64`, `armv7`, `riscv64`), Luckfox Pico uClibc binaries, Android/Termux packages, and macOS binaries (Intel legacy 10.7+, Intel modern 10.9+, and Apple Silicon).
- **Containerized glibc Baseline**: Builds Linux release binaries inside an `ubuntu:22.04` container (`glibc 2.35`) on `ubuntu-24.04` runners for broad distribution compatibility.
- **Automated Packaging & Verification**: Generates `.tar.gz` archives, Termux `.deb` packages, and Linux `.deb`, `.rpm`, and `.pkg.tar.zst` packages via `nfpm`, verifying package metadata and running container smoke tests before publishing.
- **Decoupled Infrastructure**: GPG signing, Homebrew tap updates, and package repository rebuild dispatches are configured strictly via caller inputs and optional secrets—no personal keys or repository names are hardcoded in the workflows.

## Workflows

### `c-ci.yml`

Runs build, unit tests, memory sanitizer checks, formatting, and static analysis.

```yaml
name: Tests and Linters

on:
  push:
    branches:
      - main
      - dev
  pull_request:
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: tests-${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  ci:
    uses: b1sted/ci/.github/workflows/c-ci.yml@v1
```

#### Jobs

| Job | Runner | Description |
| --- | --- | --- |
| `unit-tests` | `ubuntu-24.04`, `macos-15` | Builds and runs `make test` with `gcc` and `clang`. |
| `cross-tests` | `ubuntu-24.04` | Optional QEMU user-mode execution for `aarch64`, `armv7`, and `riscv64`. |
| `leaks` | `ubuntu-24.04` | Runs `make leaks` under AddressSanitizer and UndefinedBehaviorSanitizer. |
| `lint` | `ubuntu-24.04` | Runs `make lint` with the configured formatting and static analysis tools. |

#### Inputs

| Input | Required | Default | Description |
| --- | --- | --- | --- |
| `enable_cross_tests` | No | `false` | Enables the QEMU `cross-tests` matrix job. |
| `bin_path` | No | `""` | Path to the built binary (required when `enable_cross_tests` is `true`). |
| `cross_test_args` | No | `"selftest"` | Arguments passed to the binary during QEMU cross-testing. |
| `clang_format_bin` | No | `"clang-format-18"` | `clang-format` executable passed via `CLANG_FORMAT`. |
| `lint_packages` | No | `"clang-format-18 clang-tidy cppcheck"` | Space-separated `apt` packages installed for the `lint` job. |

---

### `c-release.yml`

Runs `c-ci.yml`, builds all release targets, packages archives and Linux/Termux packages, verifies outputs, signs checksums, attests build provenance, publishes the GitHub Release, and optionally updates a Homebrew tap and triggers a package repository dispatch.

```yaml
name: Release

on:
  push:
    tags:
      - 'v*.*'

permissions:
  contents: write
  id-token: write
  attestations: write

concurrency:
  group: release-${{ github.ref }}
  cancel-in-progress: false

jobs:
  release:
    uses: b1sted/ci/.github/workflows/c-release.yml@v1
    with:
      pkg_name: mytool
      bin_path: bin/mytool
      version_flag: "-V"
      homepage: https://github.com/owner/mytool
      description: Short one-line description of the project.
      license: GPL-3.0
      maintainer: Name <mail@example.com>
      gpg_fingerprint: "0123456789ABCDEF0123456789ABCDEF01234567"
      homebrew_tap: owner/homebrew-tap
      packages_dispatch_repo: owner/packages-repo
    secrets:
      GPG_PRIVATE_KEY: ${{ secrets.GPG_PRIVATE_KEY }}
      GPG_PASSPHRASE: ${{ secrets.GPG_PASSPHRASE }}
      HOMEBREW_TAP_TOKEN: ${{ secrets.HOMEBREW_TAP_TOKEN }}
      PACKAGES_DISPATCH_TOKEN: ${{ secrets.PACKAGES_DISPATCH_TOKEN }}
```

#### Inputs

| Input | Required | Default | Description |
| --- | --- | --- | --- |
| `pkg_name` | **Yes** | — | Binary and package name. |
| `bin_path` | **Yes** | — | Path to the compiled binary relative to the repository root. |
| `version_flag` | No | `"-V"` | CLI flag used for smoke testing built binaries. |
| `homepage` | **Yes** | — | Project homepage URL used in package metadata. |
| `description` | **Yes** | — | Short package description. |
| `license` | **Yes** | — | SPDX license identifier (for example `MIT` or `GPL-3.0`). |
| `maintainer` | **Yes** | — | Package maintainer in `"Name <email>"` format. |
| `homebrew_tap` | No | `""` | Target `owner/repo` Homebrew tap. Skips `update-homebrew` when empty. |
| `homebrew_template` | No | `"packaging/homebrew.rb.in"` | Path to the Homebrew formula template in the calling repository. |
| `nfpm_config` | No | `"nfpm.yaml"` | Path to custom `nfpm` config; auto-generated if the file does not exist. |
| `nfpm_binary` | No | `"dynamic"` | Binary variant packaged by `nfpm` (`dynamic` or `static`). |
| `gpg_fingerprint` | No | `""` | Optional GPG key or subkey fingerprint (uses imported key default when empty). |
| `packages_dispatch_repo` | No | `""` | Target `owner/repo` for `repository_dispatch`. Skips `signal-packages` when empty. |
| `packages_dispatch_event` | No | `"new-release"` | Event type sent to `packages_dispatch_repo`. |
| `enable_cross_tests` | No | `false` | Passed through to `c-ci.yml`. |
| `cross_test_args` | No | `"selftest"` | Passed through to `c-ci.yml`. |
| `clang_format_bin` | No | `"clang-format-18"` | Passed through to `c-ci.yml`. |
| `lint_packages` | No | `"clang-format-18 clang-tidy cppcheck"` | Passed through to `c-ci.yml`. |

#### Secrets

All secrets are optional. Features requiring omitted secrets are skipped gracefully.

| Secret | Used by | Description |
| --- | --- | --- |
| `GPG_PRIVATE_KEY` | `release`, `update-homebrew` | ASCII-armored GPG private key for signing `SHA256SUMS.txt` and tap commits. |
| `GPG_PASSPHRASE` | `release`, `update-homebrew` | Passphrase for `GPG_PRIVATE_KEY`. |
| `HOMEBREW_TAP_TOKEN` | `update-homebrew` | GitHub token with write access to `homebrew_tap`. |
| `PACKAGES_DISPATCH_TOKEN` | `signal-packages` | GitHub token with write access to `packages_dispatch_repo`. |

## Actions

Reusable composite actions live under `actions/` and can also be referenced independently:

| Action | Description |
| --- | --- |
| `actions/install-nfpm` | Downloads `nfpm` (`2.49.0` by default) and verifies both `checksums.txt` and the archive SHA-256 digest. |
| `actions/setup-luckfox-sdk` | Sparsely fetches and caches the Luckfox Pico uClibc ARM cross-compiler toolchain. |
| `actions/setup-macos-sdk` | Downloads and caches `MacOSX10.11.sdk` for legacy macOS Intel builds (`x86_64-apple-macos10.7`). |
| `actions/termux-package` | Builds, smoke-tests, packages, and installs-verifies a Termux `.deb` inside `termux/termux-docker`. |

## Repository contract

Calling repositories are expected to follow a minimal build and packaging contract:

### `Makefile`

| Target / Variable | Requirement |
| --- | --- |
| `make` | Builds the release binary at `bin_path`. Must honor `CC`, `VERSION`, `CFLAGS`, `LDFLAGS`, and `override CPPFLAGS`. |
| `make STATIC=1` | Builds a statically linked binary on Linux. |
| `make clean` | Removes build artifacts between static/dynamic and legacy/modern passes. |
| `make test` | Builds and executes the unit test suite. |
| `make leaks` | Builds and runs tests/checks under ASan and UBSan with leak detection enabled. |
| `make lint` | Runs formatting and static analysis checks; must honor `CLANG_FORMAT`. |

See [examples/Makefile](./examples/Makefile) for a minimal reference implementation.

### Packaging templates

- **Homebrew** (when `homebrew_tap` is set): provide `packaging/homebrew.rb.in` (see [examples/homebrew.rb.in](./examples/homebrew.rb.in)).
  - Use `@VERSION@` (replaced without a leading `v`, so `url` should reference `v@VERSION@.tar.gz`) and `@SHA256@`.
  - Match the Ruby class name to `pkg_name` in PascalCase (for example `my-tool` → `class MyTool < Formula`).
  - Keep `bin.install` aligned with `bin_path` (such as `build/bin/app` or `bin/app`).
- **nfpm** (optional): if `nfpm.yaml` is absent, `c-release.yml` generates one automatically. If you supply a custom `nfpm.yaml`, point `contents[].src` to `./nfpm_staging/<pkg_name>`.

### GitHub Environments

If your secrets are stored in repository environments instead of repository-level secrets, configure `release`, `homebrew`, and `packages` environments in the calling repository; `c-release.yml` binds the corresponding jobs to those environment names.

> [!NOTE]
> `secrets: inherit` is not supported across repositories under a personal GitHub user account. Even when secrets live in GitHub Environments, callers must explicitly declare them in the `secrets:` block when invoking `c-release.yml` so the reusable workflow is granted access to read them.

## Security and verification

- **Pinned Actions**: Every third-party action inside `b1sted/ci` is pinned to an immutable 40-character commit SHA and kept current via `.github/dependabot.yml`.
- **Minimal Permissions**: Top-level workflow permissions default to `contents: read`; write and OIDC attestation permissions are scoped strictly to the `release` job.
- **Download Integrity**: `install-nfpm` verifies downloaded tarballs against a pinned `checksums.txt` SHA-256 digest before installation.
- **Provenance Attestation**: Release artifacts are attested via `actions/attest` (SLSA Build Provenance) and verifiable with `gh attestation verify`.
- **Token Handling**: Repository dispatch credentials are passed via `curl -K -` on standard input rather than command-line arguments.

## License

Distributed under the **GNU General Public License v3.0**.

You are free to use, modify, and distribute this software under the terms of the GPL-3.0 license. Any derivative works must also be distributed under the same license.

Full text of the license: [LICENSE](./LICENSE).
