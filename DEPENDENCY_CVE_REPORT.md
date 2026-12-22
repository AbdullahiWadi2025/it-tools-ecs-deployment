# Dependency & Container CVE Report (`it-tools-ecs-deployment`)

> **Status:** Read-only assessment of verified Phase 4 S0–S2 scan outputs (branch `feat/phase4-starter-kit-s0-s2`, 2026-12-21).  
> **Zero blind upgrades performed.** No `package.json`, `pnpm-lock.yaml`, or base image digests were bumped without Technical Lead approval and regression validation.

---

## 1. Executive Summary

| Scan | Target | Total Findings | Critical | High | Moderate | Low | Info | Gate Status |
|---|---|---|---|---|---|---|---|---|
| **`pnpm audit --prod --json`** | `app/pnpm-lock.yaml` (`456` prod dep entries) | **`160`** | **`1`** | **`69`** | **`68`** | **`22`** | `0` | **BLOCK** (prod / client deploy) |
| **`trivy image`** | `it-tools-ecs-phase4:s0-s2` (`nginx:1.28-alpine@sha256:a8b39bd9...`, `nginx 1.28.3-r1`) | **`105` OS CVEs** (20 Alpine packages) | **`8`** | **`97`** | — | — | — | **BLOCK** (prod / client deploy) |

**Key Takeaway:** The **infrastructure/Dockerfile hardening baseline** passes (`trivy config Dockerfile` = `0` misconfigurations, non-root `uid=101`, `--read-only`, 6 security headers, stdout logging). The remaining **`BLOCK`** for client/production deployment is concentrated in **(1) stale upstream `it-tools` (`2024.10.22-7ca5933`) npm dependencies** and **(2) outdated Alpine OS packages** inside the pinned `nginx:1.28-alpine` base image digest.

---

## 2. Production npm Vulnerability Breakdown (`pnpm audit --prod --json`)

- **Summary:** `160` vulnerabilities across `456` production dependency entries (`0` info, `22` low, `68` moderate, `69` high, `1` critical).
- *(Note: The table below captures the **highest-impact modules** surfaced in the scan summary; transitive overlap and remaining low/moderate packages account for the full total of `160`.)*

### 2.1 Critical Finding (`1`)

| Package | Locked Version | Advisory | Summary | Patched Version |
|---|---|---|---|---|
| **`crypto-js`** | `4.1.1` | `GHSA-xwcq-pm8m-c4vf` | PBKDF2 default configuration is **1,000× weaker** than standard recommendations (SHA-1 / low iterations) | **`>=4.2.0`** |

### 2.2 Top High & Moderate Findings

| Package | Version *(if direct)* | C | H | M | L | Patched Range(s) | Notable Advisory IDs *(verified)* |
|---|---|---|---|---|---|---|---|
| **`node-forge`** | `1.3.1` | 0 | **14** | 8 | 7 | `>=1.3.2`, `>=1.4.0` | `GHSA-554w-wpv2-vw27`, `GHSA-5gfm-wpxj-wjgq`, `GHSA-65ch-62r8-g69g` |
| **`brace-expansion`** | *transitive* | 0 | **10** | 4 | 2 | `>=1.1.12`, `>=1.1.13` | — |
| **`minimatch`** | *transitive* | 0 | **6** | 2 | 0 | `>=11.0.1`, `>=11.0.8` | — |
| **`dompurify`** | `3.0.6` | 0 | **3** | 15 | 7 | `>=3.1.3`, `<0.0.0` | `GHSA-gx9m-whjm-85jf`, `GHSA-vhxf-7vqr-mrjg` |
| **`nanoid`** | *transitive* | 0 | **3** | 1 | 0 | `>=3.3.12`, `>=3.3.16` | — |
| **`vue-i18n`** | `9.9.1` | 0 | **2** | 3 | 1 | `>=9.14.2`, `>=11.4.14` | — |
| **`postcss`** | *transitive* | 0 | **2** | 3 | 0 | `>=8.4.31`, `>=8.5.10` | — |
| **`markdown-it`** | `14.1.0` | 0 | **2** | 3 | 1 | `>=14.1.1`, `>=14.2.0` | — |
| **`linkify-it`** | *transitive* | 0 | **2** | 0 | 0 | `>=5.0.1`, `>=5.0.2` | — |
| **`browserslist`** | *transitive* | 0 | **2** | 0 | 0 | `>=4.28.7` | — |
| **`ip-address`** | *transitive* | 0 | **1** | 5 | 0 | `>=10.1.1`, `>=10.3.1` | — |
| **`semver`** | *transitive* | 0 | **1** | 2 | 0 | — | — |
| **`yaml`** | `2.2.1` | 0 | **1** | 1 | 0 | `>=2.2.2`, `>=2.8.3` | — |
| **`picomatch`** | *transitive* | 0 | **1** | 1 | 0 | — | — |
| **`lodash`** | `4.17.21` | 0 | **1** | 1 | 0 | `>=4.17.23` | — |
| **`lodash-es`** | *transitive* | 0 | **1** | 1 | 0 | `>=4.17.23` | — |
| **`braces`** | *transitive* | 0 | **1** | 0 | 0 | — | — |
| **`rollup`** | *transitive* | 0 | **1** | 0 | 0 | `>=2.80.0` | — |
| **`deepmerge-ts`** | *transitive* | 0 | **1** | 0 | 0 | `>=8.0.0` | — |
| **`figlet`** | `1.7.0` | 0 | **1** | 0 | 0 | `>=1.11.3` | — |
| **`source-map-js`** | *transitive* | 0 | **1** | 0 | 0 | `>=1.2.2` | — |
| **`@vue/server-renderer`** | *transitive* | 0 | **1** | 0 | 0 | `>=3.5.42` | — |
| **`prosemirror-view`** | *transitive* | 0 | **1** | 0 | 0 | `>=1.42.3` | — |

---

## 3. Container OS Vulnerability Breakdown (`trivy image`)

- **Image:** `it-tools-ecs-phase4:s0-s2`
- **Base Digest:** `nginx:1.28-alpine@sha256:a8b39bd9cf0f83869a2162827a0caf6137ddf759d50a171451b335cecc87d236` (`nginx 1.28.3-r1`)
- **Total:** **`105` CVEs (`8 CRITICAL`, `97 HIGH`)** across **20 Alpine Linux packages**

| Alpine Package | Installed Version | Fixed Version(s) | Critical | High |
|---|---|---|---:|---:|
| **`nginx`** | `1.28.3-r1` | `1.28.3-r2` / `r3` / `r4` | **5** | **9** |
| **`libcrypto3`** | `3.5.5-r0` | `3.5.6+` / `3.5.10-r0` | **1** | **8** |
| **`libssl3`** | `3.5.5-r0` | `3.5.6+` / `3.5.10-r0` | **1** | **8** |
| **`brotli-libs`** | `1.2.0-r0` | `1.2.1-r0` | **1** | 0 |
| **`curl`** | `8.17.0-r1` | `8.20+` | 0 | **11** |
| **`libcurl`** | `8.17.0-r1` | `8.20+` | 0 | **11** |
| **`libexpat`** | `2.7.5-r0` | `2.8.1+` / `2.10.0-r0` | 0 | **11** |
| **`libxml2`** | `2.13.9-r0` | `2.13.9-r1` / `r2` | 0 | **8** |
| **`libuuid`** | `2.41.2-r0` | `2.41.6-r0` / `r1` | 0 | **6** |
| **`pcre2`** | `10.47-r0` | `10.48-r0` / `10.49-r0` | 0 | **4** |
| **`busybox`** | `1.37.0-r30` | `r31` / `r32` / `r34` | 0 | **3** |
| **`busybox-binsh`** | `1.37.0-r30` | `r31` / `r32` / `r34` | 0 | **3** |
| **`ssl_client`** | `1.37.0-r30` | `r31` / `r32` / `r34` | 0 | **3** |
| **`libxslt`** | `1.1.43-r3` | `1.1.43-r4` | 0 | **3** |
| **`musl`** | `1.2.5-r21` | `1.2.5-r23` / `r24` | 0 | **2** |
| **`musl-utils`** | `1.2.5-r21` | `1.2.5-r23` / `r24` | 0 | **2** |
| **`zlib`** | `1.3.1-r2` | `1.3.2-r0` / `r1` | 0 | **2** |
| **`c-ares`** | `1.34.6-r0` | `1.34.8-r0` | 0 | **1** |
| **`nghttp2-libs`** | `1.68.0-r0` | `1.68.1` | 0 | **1** |
| **`tiff`** | `4.7.1-r0` | `4.7.2-r0` | 0 | **1** |
| **Total (20 packages)** | | | **`8`** | **`97`** |

*(Exact totals verified: `5+1+1+1 = 8` CRITICAL; `9+8+8+0+11+11+11+8+6+4+3+3+3+3+2+2+2+1+1+1 = 97` HIGH.)*

---

## 4. Reachability Analysis: Exposed vs. Mitigated / Unreachable

Because IT Tools is a **100% client-side static Vue 3 + Vite SPA** served by Nginx (zero Node.js backend, zero SSR), risk is **not** uniform across all `160` npm findings:

| Category | Packages | Actual Runtime Exposure |
|---|---|---|
| **Directly Exposed — Container / Web Server** | **`nginx`** (`5C/9H`), **`libcrypto3`/`libssl3`** (`2C/16H`), **`brotli-libs`** (`1C`), **`pcre2`** (`4H`), **`musl`**, **`zlib`**, **`nghttp2-libs`** | **HIGH / IMMEDIATE.** Runs directly in front of public internet traffic via ALB; unpatched HTTP/TLS/regex/compression flaws are real attack surface. |
| **Directly Exposed — Client-Side Browser Runtime** | **`crypto-js`** (`1C`), **`node-forge`** (`14H`), **`dompurify`** (`3H`), **`markdown-it`** (`2H`), **`linkify-it`** (`2H`), **`yaml`** (`1H`), **`vue-i18n`** (`2H`), **`lodash`/`lodash-es`**, **`prosemirror-view`**, **`figlet`** | **HIGH / REAL.** Executes in users' browsers on untrusted pasted inputs (keys, JWTs, certs, Markdown, YAML, encrypted payloads). `dompurify` now guards `markdown-to-html.vue` (`w.opener = null`), so keeping it patched directly protects XSS defense. |
| **Low / Indirect Exposure — Auxiliary Image Packages** | `curl`, `libcurl` (`22H`), `libexpat` (`11H`), `libxml2` (`8H`), `libuuid` (`6H`), `libxslt`, `tiff`, `busybox` / `ssl_client` | **LOW–MEDIUM.** Installed in Alpine base image but **not** invoked by static Nginx serving — though they still bloat the attack surface and trigger Trivy/compliance failures. (`curl` is unnecessary once `HEALTHCHECK` uses `wget` or ALB checks `/health`.) |
| **Unreachable / Build-Only (Bundled in `dependencies` mistakenly)** | `@vue/server-renderer` (`1H`), `rollup` (`1H`), `postcss` (`2H`), `browserslist` (`2H`), `minimatch` (`6H`), `brace-expansion` (`10H`), `braces`, `picomatch`, `semver`, `source-map-js` | **NONE at runtime** (no SSR, no runtime Vite/Rollup/PostCSS in container). Listed under `pnpm audit --prod` because upstream `app/package.json` includes build/tooling deps (e.g., `vue-tsc`, `unplugin-auto-import`) inside runtime `dependencies` instead of `devDependencies`. |

---

## 5. Why No Blind Upgrades Were Performed (Compatibility Risk Analysis)

Blindly running `pnpm up --latest` or `pnpm audit --fix` on a 2024 codebase with **57% untested tools** would almost certainly introduce silent breakages:

1. **`crypto-js` (`4.1.1` → `>=4.2.0`):** Changes default PBKDF2 hash/iteration behavior (SHA-1 → SHA-256 and higher iterations) — breaks deterministic compatibility for users expecting legacy tool outputs unless explicitly reviewed and documented.
2. **`dompurify` (`3.0.6` → `>=3.1.3`):** Security-sensitive sanitizer config/hook behavior changes across 3.x minor releases; must verify `markdown-to-html` and any other HTML-preview tools.
3. **`node-forge` (`1.3.1` → `>=1.3.2` / `>=1.4.0`):** Directly imported via Web Worker (`node-forge/dist/prime.worker.min?url`) in `rsa-key-pair-generator` and cert/hash tools; test worker bundling and key generation end-to-end.
4. **`vue-i18n` (`9.9.1` → `9.14.2` vs. `11.4.14`):** Major jump `v9 → v11` contains breaking API/composition changes; **prefer staying on `9.14.2`** if patching in-place.
5. **Build-chain transitives (`rollup >=2.80.0`, `minimatch >=11.x`, `postcss >=8.5.10`, `vite 4.4.9`):** Forced `pnpm.overrides` across major versions (`minimatch` 3/9 → 11, `rollup` 2/3) frequently breaks Vite 4 / UnoCSS / `vite-plugin-pwa` builds.
6. **Nginx base image (`nginx:1.28-alpine`):** Simply running `apk upgrade` inside `Dockerfile` adds layer drift and non-reproducibility unless digest-pinned; prefer **pulling the latest patched `nginx:1.28-alpine` digest**, or migrating to a minimal hardened image (e.g., **distroless/Chainguard nginx**) that strips `curl`, `busybox`, `libxml2`, and `tiff`.

---

## 6. Remediation Options & Commercial Architecture Recommendation

| Option | Approach | Effort & Maintenance | Security / Licensing Outcome |
|---|---|---|---|
| **Option 1: Patch IT-Tools In-Place** | Upgrade `app/` npm deps in staged PRs + bump `nginx:1.28-alpine` digest + add regression tests for affected tools | **High** (multi-day patching + ongoing monthly CVE churn across 110 direct / 456 prod deps) | Clears immediate CVEs, **but remains GPLv3-encumbered** and continues inheriting upstream `CorentinTh/it-tools` maintenance lag. |
| **Option 2: Dual-Repo Split *(RECOMMENDED)*** | 1. Keep `it-tools-ecs-demo` as a **standalone GPLv3 demo/learning repo** (clearly marked non-commercial, patched base image).<br>2. Build a clean **`aws-ecs-starter-kit`** commercial repo with a **minimal permissive (MIT/Apache-2.0) sample app** (zero npm CVE baggage, tiny Alpine/distroless/Chainguard image) + hardened S3 Terraform + CI/CD.<br>3. Ship the optional **`infra/modules/static_spa/`** (S3 + CloudFront + OAC) module for pure static frontends (`<$1–$3/mo`). | **Low–Medium** ongoing maintenance (near-zero app CVEs; routine monthly base-image digest bump only) | **Best security + legal posture** for commercial starter-kit sales, client deployments, and ongoing support SLA. |

---

## 7. Safe Staged Remediation Plan *(Pending Technical Lead Approval — Not Executed)*

1. **Stage A — Container OS Patch (Low Risk, Fast Win):** Pull the latest patched `nginx` Alpine image (or evaluate `cgr.dev/chainguard/nginx` / minimal unprivileged image), update the pinned `@sha256:` digest in `Dockerfile`, rebuild, and re-run `trivy image` + `100/100` smoke test. Target: **`0 CRITICAL` OS CVEs**.
2. **Stage B — Targeted Safe Minor/Patch npm Upgrades (If Keeping `app/`):**
   - Bump `vue-i18n` to `^9.14.2` (stay on v9!), `dompurify` to latest `3.x`, `markdown-it` to latest `14.x`, `node-forge` to `>=1.4.0` (test RSA Web Worker), `yaml` to `>=2.8.3`, `lodash` to `>=4.17.23`, `figlet` to `>=1.11.3`.
   - Evaluate `crypto-js >=4.2.0` explicitly (document PBKDF2 default change + add unit tests).
   - Move build-only tools (`vue-tsc`, `unplugin-auto-import`, `@types/*`) from `dependencies` to `devDependencies`.
   - Do **not** force major `minimatch`/`rollup` overrides without full `pnpm build` + Playwright E2E + unit test pass.
3. **Stage C — Verification Gate:** Re-run `pnpm audit --prod --audit-level=high`, `pnpm test`, `pnpm typecheck`, `pnpm lint`, `VITE_VERCEL_ENV=production pnpm build`, and `trivy image` before approving any client/production deployment.
4. **Stage D — Automated Ongoing Hygiene:** Enable Dependabot/Renovate (weekly Docker digest + npm patch PRs) and fail CI on `CRITICAL` CVEs via Trivy.
