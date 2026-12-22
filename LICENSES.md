# Licenses & Attribution Inventory

> **Status:** Draft inventory prepared by read-only Security & Cost Review (2026-12-21).  
> **Important:** This document is an engineering inventory — **not legal advice**. Do **not** assume that adding a root repository license grants rights over third-party dependencies, upstream GPLv3 code, Docker base image OS packages, or brand assets. **Technical Lead approval and legal review are required before adding, changing, or asserting any license in this repository.**

---

## 1. Summary Matrix

| Component | Path / Source | Version / Ref | License | Copyleft / Key Obligations | Verification Status |
|---|---|---|---|---|---|
| **Root Repository (IaC, CI, Docs, Container Wrapper)** | `infra/`, `Dockerfile`, `nginx.conf`, `.github/`, `docs/`, `README.md` | Current HEAD | **No `LICENSE` file (All Rights Reserved by default)** | Redistribution/reuse rights are unclear until the repository owner adds a root `LICENSE`. | Verified absent (`LICENSE` does not exist at repo root) |
| **Frontend Application (`app/`)** | Upstream `CorentinTh/it-tools` (`app/package.json:4,8-11`, `app/LICENSE`) | `2024.10.22-7ca5933` | **GNU GPLv3** (`GPL-3.0-only` / `GPL-3.0-or-later` — confirm exact wording; `app/LICENSE` is GPL v3 text dated 29 June 2007) | **Strong copyleft.** Copyright Corentin Thomasset. Conveying modified versions requires prominent modification notices (Section 5(a)), full GPLv3 text, and corresponding source availability. | Verified (`app/LICENSE:1-15`, `app/package.json:7-8`) |
| **Terraform CLI** | Installed in CI / local (`infra/provider.tf` uses `use_lockfile = true`, requiring `>= 1.10`) | `>= 1.10` (installed `1.11.4`) | **BSL 1.1** (`BUSL-1.1`, IBM / HashiCorp) | Converts to **MPL-2.0** 4 years after each release. Additional Use Grant permits internal, production, and client infrastructure deployment; restricts offering competing hosted/embedded Terraform products. *(OpenTofu is an MPL-2.0 alternative if ever required.)* | Fact-checked against published HashiCorp/IBM licensing |
| **`hashicorp/aws` Terraform Provider** | `infra/provider.tf:3-6`, `infra/.terraform.lock.hcl:4-6` | `6.55.0` | **MPL-2.0** | Weak file-level copyleft; standard use in Terraform configs incurs no copyleft obligation on your HCL. | Verified provider version in repo; MPL-2.0 standard published license |
| **Node.js Build Base Image** | `Dockerfile` (`node:*-alpine`) | Pinned in Phase 4 S1 | **MIT** (Node.js) + **Alpine Linux packages** (mixed: MIT, BSD, Apache-2.0, GPLv2, LGPL, etc.) | Used in multi-stage **builder stage only** (not copied into runtime image except built `/app/dist`). | Inspect exact image SBOM via Trivy |
| **Nginx Runtime Base Image** | `Dockerfile` (`nginx:*-alpine`) | Pinned in Phase 4 S1 | **BSD-2-Clause** (nginx) + **Alpine Linux packages** (mixed: MIT, BSD, Apache-2.0, GPLv2, LGPL, etc.) | Redistributing container images containing Alpine OS packages (e.g., `busybox`, `musl`, `openssl`) requires honoring their respective notices/source-offer rules if distributed externally. | Inspect exact image SBOM via Trivy |
| **GitHub Action: `actions/checkout`** | `.github/workflows/*.yml` | SHA-pinned (`v5`) | **MIT** | Retain copyright/license notice if vendoring. | Standard published license |
| **GitHub Action: `aws-actions/configure-aws-credentials`** | `.github/workflows/*.yml` | SHA-pinned (`v5`) | **MIT** | Retain copyright/license notice if vendoring. | Standard published license |
| **GitHub Action: `aws-actions/amazon-ecr-login`** | `.github/workflows/build-push.yml` | SHA-pinned (`v2`) | **MIT** | Retain copyright/license notice if vendoring. | Standard published license |
| **GitHub Action: `hashicorp/setup-terraform`** | `.github/workflows/{terraform,terraform-destroy}.yml` | SHA-pinned (`v3`) | **MPL-2.0** *(verify `LICENSE` file on GitHub repo)* | Weak file-level copyleft; invoking via GitHub Actions incurs no obligation on workflows. | **Verify `LICENSE` file on GitHub** |
| **GitHub Action: `pnpm/action-setup` & `actions/setup-node`** | `.github/workflows/ci.yml` (added in S1) | SHA-pinned (`v4`) | **MIT** | Standard published licenses. | Verify `LICENSE` file on GitHub if vendoring |
| **Docs Screenshots & Brand Assets** | `docs/*.png`, `app/index.html`, `app/public/*` (`humans.txt`, favicons, OG banner refs) | Current HEAD | **Mixed / Proprietary** | `docs/*.png` are project author screenshots (check for third-party UI/console marks). `app/public/humans.txt:1-4` credits Corentin Thomasset. `app/index.html:18,27,34,45` references `https://it-tools.tech` branding/images. | Verify ownership/trademark rights before white-labeling |

---

## 2. Detailed Notes on Key Licensing Risks

### 2.1 Application Code (`app/`) — GNU GPLv3 Obligations
- `app/` is derived from [`CorentinTh/it-tools`](https://github.com/CorentinTh/it-tools) (`2024.10.22-7ca5933`), authored by **Corentin Thomasset** (`corentin.thomasset74+it-tools@gmail.com`, `https://corentin.tech`) and licensed under **GNU GPLv3** (`app/LICENSE`).
- **Key compliance considerations:**
  - **Attribution & License Retention:** Preserve `app/LICENSE`, copyright notices, and `app/public/humans.txt` attribution when distributing or deploying builds.
  - **Modification Notices (GPLv3 Section 5(a)):** Any modifications made inside `app/` (including Phase 4 S2 fixes to `app/index.html`, `token-generator.service.ts`, `uuid-generator.vue`, `markdown-to-html.vue`, `downloadBase64.ts`) must carry prominent notices stating that you changed the files and the date of any change before conveying/distributing.
  - **Conveying & Source Code Access:** Deploying unmodified/modified GPLv3 code internally or on a public web server (unlike AGPLv3) generally does *not* trigger network-interaction source disclosure — **however**, because `app/` is a **client-side JavaScript SPA downloaded and executed in every user's browser**, legal counsel should explicitly review whether serving bundled JS constitutes "conveying" under GPLv3 (triggering corresponding source availability obligations, e.g., providing the unminified source + build scripts + installation info).
  - **Commercial / White-Label / SaaS Reuse:** Do not strip upstream attribution or re-license `app/` under MIT/Apache-2.0/proprietary terms.

### 2.2 Root Repository Missing `LICENSE` File
- No `LICENSE` file exists at the repository root (`/LICENSE`). Under copyright law, code without a license is **"all rights reserved"** by default — contributors, employers, or clients have no clear legal permission to reuse, modify, or redistribute `infra/`, `Dockerfile`, `nginx.conf`, or `.github/workflows/`.
- **Recommendation (Requires Technical Lead Approval + Legal Review):**
  - Consider adding a permissive root license such as **MIT** or **Apache-2.0** (Apache-2.0 adds an explicit patent grant, often preferred for enterprise starter kits) **scoped explicitly to the original infrastructure/CI/wrapper files** (`infra/`, `.github/`, `Dockerfile`, `nginx.conf`, `docs/`), while keeping `app/` clearly separated and governed by **GNU GPLv3** (`app/LICENSE`).
  - If the goal is a **permissively licensed commercial starter kit**, consider replacing `app/` with a minimal MIT/Apache-2.0 sample frontend rather than bundling GPLv3 application code.
  - Do **not** add or modify any `LICENSE` file without explicit Technical Lead approval.

### 2.3 Brand Assets & Screenshots
- `app/index.html:18,27,34,45` still links canonical URLs and Open Graph/Twitter preview images to `https://it-tools.tech` (`banner.png?v=2`, `@ittoolsdottech`, `@cthmsst`). Remove or replace these with your own domain/assets (while preserving GPLv3 attribution) if deploying publicly for a client or organization.
- `docs/*.png` screenshots have **not** been visually inspected for embedded third-party trademarks, console details, or non-public account info.

---

## 3. Direct & Transitive npm Dependencies (`app/package.json`) — Audit Required

`app/package.json` declares **67 runtime `dependencies`** and **43 `devDependencies`** (110 direct packages), resolved across `app/pnpm-lock.yaml` (12,508 lines).

> [!IMPORTANT]
> **Verified via `pnpm licenses list --json` (Phase 4 QA Execution):**
> - **All dependencies (`1,040` packages across `17` license keys):** `MIT`: `915` · `ISC`: `51` · `BSD-2-Clause`: `23` · `Apache-2.0`: `22` · `BSD-3-Clause`: `14` · `CC0-1.0`: `3` · `Unknown`: `2` (`emitter-component@1.1.1`, `map-stream@0.1.0`) · `1` each: `(AFL-2.1 OR BSD-3-Clause)`, `(BSD-3-Clause OR GPL-2.0)` (`node-forge@1.3.1`), `(MIT OR CC0-1.0)`, `(MPL-2.0 OR Apache-2.0)`, `0BSD`, `Apache 2.0`, `CC-BY-3.0`, `CC-BY-4.0`, `MPL-2.0`, `Python-2.0`.
> - **Production dependencies only (`392` packages across `15` license keys):** `MIT`: `340` · `ISC`: `28` · `BSD-3-Clause`: `7` · `Apache-2.0`: `5` · `BSD-2-Clause`: `2` · `1` each: `(BSD-3-Clause OR GPL-2.0)` (`node-forge@1.3.1`), `(MIT OR CC0-1.0)`, `(MPL-2.0 OR Apache-2.0)`, `0BSD`, `Apache 2.0`, `CC-BY-4.0` (`caniuse-lite@1.0.30001559`), `CC0-1.0`, `MPL-2.0`, `Python-2.0`, `Unknown` (`emitter-component@1.1.1`).
> - **Action required before commercial redistribution:** Legal review of `Unknown`-licensed `emitter-component@1.1.1` / `map-stream@0.1.0`, dual-licensed `node-forge@1.3.1` (elect BSD-3-Clause), `CC-BY-4.0` attribution (`caniuse-lite`), and `app/` **GNU GPLv3** terms.

**Notable packages in `app/package.json` to prioritize in the transitive license audit:**
- **Crypto / Security / Parsing / Rendering:** `bcryptjs` (`^2.4.3`), `crypto-js` (`^4.1.1`), `node-forge` (`^1.3.1`), `dompurify` (`^3.0.6`), `markdown-it` (`^14.0.0`), `marked` (`^10.0.0`), `pdf-signature-reader` (`^1.4.2`), `xml-js` (`^1.6.11`), `ua-parser-js` (`^1.0.35`, verify exact license for `1.0.35`!), `json5` (`^2.2.3`), `mathjs` (`^11.9.1`).
- **Large / Embedded Assets / Data Sets:** `monaco-editor` (`^0.43.0`), `oui-data` (`^1.0.10`, IEEE OUI database), `unicode-emoji-json` (`^0.4.0`), `emojilib` (`^3.0.10`), `figlet` (`^1.7.0`, bundled ASCII fonts), `@tabler/icons-vue` (`^3.20.0`), `@vicons/material` (`^0.12.0`), `@vicons/tabler` (`^0.12.0`), `@iconify-json/mdi` (`^1.1.50`), `libphonenumber-js` (`^1.10.28`), `country-code-lookup` (`^0.1.0`).
- **Upstream Internal Scoped Packages:** `@it-tools/bip39` (`^0.0.4`), `@it-tools/oggen` (`^1.3.0`).
- **Analytics:** `plausible-tracker` (`^0.3.8`).
- **Tooling / Build (not shipped in runtime bundle, but relevant for CI/build compliance):** `pnpm@9.11.0`, `vite` (`^4.4.9`), `vitest` (`^0.34.0`), `@playwright/test` (`^1.32.3`), `hygen` (`^6.2.11`), `zx` (`^7.2.1`).

---

## 4. Recommended Verification Commands (To Run in CI / Local)

```bash
# 1. Generate full npm runtime & dev license report
cd app && pnpm licenses list --json > ../licenses-npm.json

# 2. Generate container image SBOM (OS Alpine packages + dist)
trivy image --format cyclonedx --output sbom-image.cdx.json <image-uri>

# 3. Verify Terraform CLI & provider licensing versions
terraform version
```
