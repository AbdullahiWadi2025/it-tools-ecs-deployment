# Apache-2.0 Licensing Proposal

> **STATUS: PROPOSAL ONLY — NOT APPROVED.**  
> **No root `LICENSE` file has been created or modified.** This document is an engineering proposal — **not legal advice**.  
> **Commercial Clearance Notice:** **Neither repository (`it-tools-ecs-deployment` nor `aws-ecs-starter-kit`) is commercially cleared for sale, client redistribution, or public release under Apache-2.0 until the Technical Lead and qualified legal counsel approve the final licensing scope, complete the open checklist in §7, and formally add the approved `LICENSE` and `NOTICE` files.**

---

## 1. Executive Summary

- **Proposed License for Original Work Only:** **Apache License, Version 2.0 (`Apache-2.0`)** — chosen for its explicit patent grant/retaliation clause, explicit exclusion of trademark rights, enterprise buyer familiarity, and compatibility with GNU GPLv3 (if ever placed alongside GPLv3 code in a clearly separated directory).
- **Strict Scope Rule:** `Apache-2.0` applies **exclusively** to original author-created infrastructure, CI/CD, container wrapper, test, and documentation files (**Layer 1**). It does **not** re-license upstream `app/` (GNU GPLv3), third-party npm packages, Terraform CLI (`BSL 1.1`), Terraform providers (`MPL-2.0`), GitHub Actions, Docker base images, or Go/distroless runtime layers.
- **Approved Architecture (Option 2 — Dual-Repo Split):** Decoupling commercial starter-kit delivery from the upstream GPLv3 `it-tools` codebase eliminates copyleft ambiguity and removes `160` npm advisories from the commercial product.

---

## 2. Option 2 Dual-Repo Licensing Model

| Repository | Purpose | Proposed License Scope | Upstream / Copyleft Code Present? |
|---|---|---|---|
| **1. `aws-ecs-starter-kit`** *(new clean local repo)* | Commercial / client-ready AWS ECS Fargate starter kit featuring a **Go 1.24 stdlib sample app** (zero npm dependencies, zero third-party Go modules), **distroless runtime image**, hardened Terraform (`infra/`, `bootstrap/`, `examples/static-spa/`, `observability`), GitHub Actions workflows, tests, and docs. | **`Apache-2.0`** on original repo files + **`NOTICE`** acknowledging Go stdlib (`BSD-3-Clause`), distroless runtime image (`Apache-2.0` wrapper + Debian/OS package notices), Terraform CLI (`BSL 1.1`), `hashicorp/aws` (`MPL-2.0`), and GitHub Actions (`MIT` / `MPL-2.0`). | **No.** Zero GPLv3 code, zero npm dependencies. *(Still subject to Go/distroless SBOM check & legal sign-off in §7.)* |
| **2. `it-tools-ecs-deployment`** *(alias: **`it-tools-ecs-demo`**)* | Public portfolio / learning demo showing how the Terraform/ECS/OIDC pattern deploys the real open-source `it-tools` app. | **Dual-boundary (if root `LICENSE` is approved later):** `Apache-2.0` scoped **solely** to Layer 1 original files (§3.1); **`app/` remains GNU GPLv3** (`app/LICENSE`). **Clearly marked non-commercial demo.** | **Yes.** Preserves upstream `CorentinTh/it-tools` (`app/`), `app/LICENSE` (GPLv3), `app/public/humans.txt`, S2 GPLv3 §5(a) modification notices, and flagged npm dependencies. |

---

## 3. Exact Scope Boundaries (`it-tools-ecs-deployment` / `it-tools-ecs-demo`)

### 3.1 INCLUDED — Original Layer 1 Files *(Eligible for `Apache-2.0`)*

Only the following author-created paths would be covered if approved:

- **Terraform Infrastructure (`infra/`):**
  - Root stack: `infra/main.tf`, `infra/provider.tf`, `infra/variables.tf`, `infra/outputs.tf`, `infra/backend.hcl.example`
  - Modules: `infra/modules/acm/`, `infra/modules/alb/`, `infra/modules/ecr/`, `infra/modules/ecs/`, `infra/modules/observability/`, `infra/modules/static_spa/`, `infra/modules/vpc/`
  - Bootstrap & Envs: `infra/bootstrap/`, `infra/envs/`
  - Examples & Tests: `infra/examples/static-spa/`, `infra/tests/`
  - *(Note: `.terraform.lock.hcl` files contain provider checksum metadata only — not provider source code.)*
- **CI/CD Workflows:** `.github/workflows/` (the 5 root workflows only — **not** `app/.github/workflows/`!)
- **Container Wrapper & Repo Config:** Root `Dockerfile`, `nginx.conf`, `.dockerignore`, `.gitignore`
- **Verification Scripts:** `tests/` (e.g., `tests/html-check.mjs`)
- **Documentation & Policy Templates:**
  - `README.md`
  - `AWS_COST_ESTIMATE.md`
  - `CLIENT_STARTER_KIT_READINESS.md`
  - `COMMERCIAL_STARTER_KIT_PLAN.md`
  - `DEPENDENCY_CVE_REPORT.md`
  - `LICENSES.md`
  - `LICENSING_REPORT.md`
  - `APACHE_2_0_LICENSING_PROPOSAL.md`
  - `docs/github-oidc-trust-policy.json`
- **Screenshots (`docs/*.png`):** *Conditionally included **only after** visual inspection confirms no third-party trademarks, console UI restrictions, or non-public account identifiers.*

### 3.2 EXCLUDED — Every File/Directory NOT Covered by Proposed `Apache-2.0`

| Excluded Path / Artifact | Owner / Origin | Governing License | Reason Excluded |
|---|---|---|---|
| **`app/`** *(entire directory)* | Upstream `CorentinTh/it-tools` (`2024.10.22-7ca5933`) + S2 edits | **GNU GPLv3** (`app/LICENSE`) | Strong copyleft; cannot be re-licensed under `Apache-2.0`. |
| `app/LICENSE` | Free Software Foundation / CorentinTh | **GNU GPLv3** | Upstream license text — must remain intact. |
| `app/public/humans.txt` | Corentin Thomasset | Upstream attribution | Preserves author credit (`https://github.com/CorentinTh`). |
| `app/index.html` *(brand refs)* | Upstream `it-tools.tech` | Upstream brand / GPLv3 | Retains `https://it-tools.tech`, `@ittoolsdottech`, `@cthmsst`, banner refs. |
| `app/nginx.conf`, `app/.github/workflows/` | Upstream `CorentinTh/it-tools` | **GNU GPLv3** (unused legacy; `app/Dockerfile` removed in DS-0002 cleanup) | Bundled inside upstream `app/`; not executed by root CI/build. |
| `app/package.json`, `app/pnpm-lock.yaml`, `app/node_modules/` *(if installed)* | 110 direct / 1,040 total npm packages | Mixed (MIT, ISC, BSD, Apache-2.0, `Unknown`, dual, `CC-BY-4.0`, etc.) | Third-party dependencies — see §4 for flagged packages. |
| `app/dist/` *(build artifact, if generated)* | Compiled bundle of `app/` + runtime npm deps | **GNU GPLv3** + bundled third-party licenses | Derived from GPLv3 + npm source. |
| Any generated SBOMs / lockfiles referencing third-party binaries | Third-party tool output / checksums | Metadata / original upstream terms | Not original code licensed for redistribution as source. |
| **`docs/*.png`** *(pending review)* | Project screenshots | **Hold pending visual check (§7)** | May contain AWS Console UI elements, third-party logos, or account metadata. |

### 3.3 Mandatory GPLv3 §5(a) Preservation List (`it-tools-ecs-demo` Only)
The following files modified during Phase 4 S2 inside `app/` **must** carry prominent modification notices and dates before any conveying/distribution:
- `app/index.html` (removed stray shell command after `</html>`; root-relative icon hrefs)
- `app/src/tools/token-generator/token-generator.service.ts` (CSPRNG + restored `N`/`n`)
- `app/src/tools/markdown-to-html/markdown-to-html.vue` (`DOMPurify.sanitize` + `w.opener = null`)
- `app/src/tools/uuid-generator/uuid-generator.vue` (UUID `v1` CSPRNG)
- `app/src/composable/downloadBase64.ts` (fixed `lookup` MIME resolution)
- `app/package.json`, `app/playwright.config.ts`, `app/vite.config.ts`, `app/.github/workflows/e2e-tests.yml`, `app/components.d.ts` *(auto-generated by Vite build)*
- Plus S2 regression test files (`token-generator.service.test.ts`, `downloadBase64.test.ts`, `markdown-to-html.test.ts`, `uuid-generator.test.ts`) and removal of legacy unused `app/Dockerfile` (`DS-0002`).

---

## 4. Complete Third-Party License Inventory

### 4.1 Shared Infrastructure, CI/CD & Tooling (Both Repositories)
| Component | Version / Ref | License | Key Terms / Notes |
|---|---|---|---|
| **Terraform CLI** | `>= 1.10` (`1.11.4` installed) | **BSL 1.1** (`BUSL-1.1`, IBM/HashiCorp) | Converts to **MPL-2.0** 4 years post-release. Additional Use Grant permits production/internal/client infra deployment; restricts competing hosted/embedded Terraform products. *(OpenTofu is MPL-2.0 alternative.)* |
| **`hashicorp/aws` Provider** | `6.55.0` | **MPL-2.0** | Weak file-level copyleft; invoking via HCL creates no copyleft obligation on your Terraform files. |
| **GitHub Action: `actions/checkout`** | Pinned SHA (v5) | **MIT** | Referenced by SHA; not vendored. |
| **GitHub Action: `aws-actions/configure-aws-credentials`** | Pinned SHA (v5) | **MIT** | Referenced by SHA; not vendored. |
| **GitHub Action: `aws-actions/amazon-ecr-login`** | Pinned SHA (v2) | **MIT** | Referenced by SHA; not vendored. |
| **GitHub Action: `hashicorp/setup-terraform`** | Pinned SHA (v3) | **MPL-2.0** *(verify `LICENSE` file on GitHub)* | Weak file-level copyleft; verify before finalizing `NOTICE`. |
| **GitHub Action: `pnpm/action-setup` & `actions/setup-node`** *(demo repo `ci.yml`)* | Pinned SHA (v4) | **MIT** | Referenced by SHA; not vendored. |

### 4.2 Container Base Images & Runtimes
| Repository | Component | License | Redistribution Note |
|---|---|---|---|
| **`aws-ecs-starter-kit`** | **Go 1.24 toolchain & stdlib** | **`BSD-3-Clause`** | Statically linked Go binary retains Go license notice in `THIRD_PARTY_NOTICES` / `NOTICE` if binary is distributed. |
| **`aws-ecs-starter-kit`** | **Distroless runtime** (`gcr.io/distroless/static-debian12:nonroot@sha256:afa5c872...`) | **`Apache-2.0`** (build/definition) + **Debian OS packages** (`base-files`, `tzdata`, `ca-certificates`, etc. — mixed) | Run `trivy image --format cyclonedx` on exact pinned digest before distributing built image. |
| **`it-tools-ecs-demo`** | **`node:22-alpine`** (build stage only) | **MIT** (Node.js) + **Alpine packages** (mixed) | Not shipped in runtime stage (only compiled `/app/dist`). |
| **`it-tools-ecs-demo`** | **`nginx:1.28-alpine`** (runtime stage) | **BSD-2-Clause** (nginx) + **Alpine packages** (mixed: `musl`, `openssl`, `busybox`, `pcre2`, `zlib`, etc.) | External image redistribution triggers Alpine package notice/source-offer rules. |

### 4.3 Flagged npm Dependencies (`it-tools-ecs-demo` Only — `1,040` total / `392` prod)
- **`Unknown`:** `emitter-component@1.1.1`, `map-stream@0.1.0` — inspect upstream repo/tarball before shipping.
- **Dual `(BSD-3-Clause OR GPL-2.0)`:** `node-forge@1.3.1` — explicitly elect `BSD-3-Clause` (`GPL-2.0-only` conflicts with `GPLv3`).
- **Dual `(AFL-2.1 OR BSD-3-Clause)`:** elect `BSD-3-Clause` and retain notices.
- **Dual `(MPL-2.0 OR Apache-2.0)`:** elect `Apache-2.0` (compatible with GPLv3).
- **`CC-BY-4.0`:** `caniuse-lite@1.0.30001559` — confirm whether build-only or bundled; preserve attribution if shipped.
- **`CC-BY-3.0` / `Python-2.0`:** present in full `pnpm licenses list --json` output — verify package names and attribution requirements in `THIRD_PARTY_NOTICES`.

---

## 5. Proposed `LICENSE` Scope Statement *(Text Only — Do NOT Create `LICENSE` Yet)*

When approved by the Technical Lead and legal counsel, place the **verbatim Apache License, Version 2.0 text** in the root `LICENSE` file **accompanied by the following scope notice** (recommended in `README.md` + `NOTICE`, leaving the official Apache-2.0 text itself unmodified):

### Option A — For `aws-ecs-starter-kit` (Clean Dual-Repo Starter Kit)
```text
Licensing Scope:
Unless explicitly stated otherwise in a file header or THIRD_PARTY_NOTICES, all
original source code, Terraform configurations, GitHub Actions workflows,
container definitions, tests, and documentation in this repository are licensed
under the Apache License, Version 2.0 (see LICENSE).

Third-party tools, providers, container base images, and runtime libraries
referenced or consumed by this repository (including Go stdlib, distroless
base image packages, Terraform CLI, hashicorp/aws, and GitHub Actions) remain
governed by their own respective licenses; see NOTICE and LICENSES.md.
```

### Option B — For `it-tools-ecs-deployment` / `it-tools-ecs-demo` (If Retaining `app/` in Repo)
```text
Dual-Boundary Licensing Scope:
The Apache License, Version 2.0 (see LICENSE) applies SOLELY to original
infrastructure, CI/CD, container wrapper, test, and documentation files in:
  - infra/
  - .github/workflows/
  - Dockerfile, nginx.conf, .dockerignore, .gitignore
  - tests/
  - docs/github-oidc-trust-policy.json
  - README.md, AWS_COST_ESTIMATE.md, CLIENT_STARTER_KIT_READINESS.md,
    COMMERCIAL_STARTER_KIT_PLAN.md, DEPENDENCY_CVE_REPORT.md, LICENSES.md,
    LICENSING_REPORT.md, APACHE_2_0_LICENSING_PROPOSAL.md

EXPLICIT EXCLUSION:
The entire app/ directory (including app/LICENSE, app/public/humans.txt,
app/index.html, app/nginx.conf, app/.github/workflows/, and all bundled
dependencies and build outputs) is derived from CorentinTh/it-tools and is NOT
licensed under Apache-2.0. It remains exclusively governed by the GNU General
Public License v3.0 (see app/LICENSE) and its respective third-party dependency
licenses.
```

---

## 6. Proposed `NOTICE` File Text *(Draft — Do NOT Create Yet)*

### For `aws-ecs-starter-kit`:
```text
aws-ecs-starter-kit
Copyright [YEAR] [LEGAL OWNER / ORGANIZATION NAME]

This product includes original software and Infrastructure as Code developed by
[LEGAL OWNER / ORGANIZATION NAME], licensed under the Apache License, Version 2.0.

This repository references, invokes, or builds upon the following third-party
software (each governed by its own license — not Apache-2.0 unless noted):

- Go 1.24 standard library (https://go.dev/)
  License: BSD-3-Clause (The Go Authors)
- Distroless container base image (exact digest pinned in Dockerfile)
  License: Apache-2.0 (image definition) + included OS package licenses
  (see generated CycloneDX SBOM for package-level attribution)
- HashiCorp Terraform CLI (>= 1.10)
  License: Business Source License 1.1 (BSL-1.1), converting to MPL-2.0 after 4 years
  Note: Not redistributed in this repository; users run Terraform under HashiCorp's terms.
- HashiCorp AWS Provider (hashicorp/aws 6.55.0)
  License: Mozilla Public License 2.0 (MPL-2.0)
- GitHub Actions (pinned by commit SHA in .github/workflows/)
  - actions/checkout — MIT
  - aws-actions/configure-aws-credentials — MIT
  - aws-actions/amazon-ecr-login — MIT
  - hashicorp/setup-terraform — MPL-2.0 [VERIFY ON GITHUB BEFORE FINALIZING]

No trademark rights are granted under Apache-2.0 (see Section 6 of LICENSE).
```

### Additional Attribution Block (For `it-tools-ecs-demo` `NOTICE` Only):
```text
Excluded Upstream Application (app/):
The app/ directory contains upstream IT Tools (CorentinTh/it-tools, version
2024.10.22-7ca5933), Copyright Corentin Thomasset, licensed under GNU General
Public License v3.0 (see app/LICENSE). Upstream attribution in app/public/humans.txt
is preserved. Modified files in app/ carry Section 5(a) notices.
```

---

## 7. Open Legal & Technical Verification Checklist *(Required Before Commercial Clearance)*

- [ ] **Technical Lead Approval:** Confirm copyright holder name/entity, year, and final selection of `Apache-2.0` vs. `MIT`.
- [ ] **Legal Counsel Review:** Confirm Option 2 dual-repo split satisfies client/commercial license goals; review GPLv3 §5(a) & client-side JS "conveying" obligations for `it-tools-ecs-demo`.
- [x] **Gitleaks / Git-History Secret Scan:** Executed `gitleaks 8.30.1` against all `52` commits of `it-tools-ecs-deployment` — `1` finding verified false positive (`jwt.io` dummy example token in `app/src/tools/jwt-parser/jwt-parser.vue:8`; zero real secrets).
- [ ] **Go & Distroless SBOM Check (`aws-ecs-starter-kit`):** Inspect generated CycloneDX SBOM on the built Go 1.24 + distroless image and attach notices if redistributing the image.
- [ ] **Terraform `BSL 1.1` Additional Use Grant Confirmation:** Confirm with legal counsel that the intended starter-kit distribution/consulting model stays strictly within HashiCorp/IBM's Additional Use Grant (not offering a competing hosted/embedded Terraform product).
- [ ] **`hashicorp/aws` (`MPL-2.0`) Confirmation:** Confirm provider is consumed dynamically via `terraform init` and not modified/vendored in the repo.
- [ ] **`hashicorp/setup-terraform` License Verification:** Directly verify the `LICENSE` file in the upstream `hashicorp/setup-terraform` GitHub repository at the exact pinned commit SHA before finalizing `NOTICE`.
- [ ] **`docs/*.png` Visual Trademark & Ownership Check:** Inspect every PNG screenshot in `docs/` for AWS Console/third-party trademarks, browser bookmarks, emails, IP addresses, or account IDs before public or commercial redistribution.
- [ ] **`it-tools-ecs-demo` npm License Audit Resolution:** Manually resolve `Unknown` packages (`emitter-component@1.1.1`, `map-stream@0.1.0`), record `BSD-3-Clause` election for `node-forge@1.3.1`, and document `CC-BY-4.0`/`CC-BY-3.0`/`Python-2.0` attribution if `it-tools-ecs-demo` is redistributed.
- [ ] **Create Approved Files *(Only After All Gates Above Clear)*:** Commit verbatim `Apache-2.0` `LICENSE` + finalized `NOTICE`.
